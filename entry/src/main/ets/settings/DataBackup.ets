import { Log } from '../common/Log';
import { CLIPS_FILE, ClipboardStorage } from '../keyboard/clip/ClipboardStorage';
import { ClipRestore } from '../keyboard/clip/ClipboardHistory';
import { DEVSTATS_FILE } from '../keyboard/DevStatsFile';
import { EMAIL_FILE, EmailMemory } from '../keyboard/email/EmailMemory';
import { CLIP_SEEN_FILE } from '../keyboard/clip/ClipSeenFile';
import { CRASH_FILE } from '../keyboard/guard/CrashLog';
import { RUN_FILE } from '../keyboard/guard/RunLog';
import { EMOJI_FILE, EmojiRestore, EmojiStorage } from '../keyboard/emoji/EmojiRecent';
import { SettingKey } from '../keyboard/KeyboardSettings';
import { ImportResult, PersonalDictionary, PersonalFileIo } from '../keyboard/predict/PersonalDictionary';
import { PERSONAL_FILE, SandboxFileIo, TOUCH_FILE } from '../keyboard/predict/PersonalStorage';
import { LEGACY_DONE_KEY, SETTINGS_FILE, SettingsStore } from '../keyboard/SettingsStore';
import { PROFILE_KEYS, TouchAdaptation } from '../keyboard/touch/TouchAdaptation';

const TAG: string = 'Daten';
const BUNDLE_FORMAT: string = 'tasta-backup';
const BUNDLE_VERSION: number = 1;
/** Größer als das ist keine Gesamtsicherung dieser Tastatur. */
export const MAX_BACKUP_CHARS: number = 6 * 1024 * 1024;

/** Die Arten gespeicherter Daten. */
export enum DataKind {
  DICTIONARY = 0,
  TOUCH = 1,
  CLIPS = 2,
  EMOJI = 3,
  SETTINGS = 4,
  STATS = 5,
  /** Gemerkte E-Mail-Adressen (Teil 29). */
  EMAILS = 6
}

export const DATA_KINDS: DataKind[] = [DataKind.DICTIONARY, DataKind.TOUCH, DataKind.CLIPS, DataKind.EMAILS, DataKind.EMOJI,
  DataKind.SETTINGS, DataKind.STATS];

/** Name der Datei, in der eine Art Daten liegt. */
export function fileOf(kind: DataKind): string {
  switch (kind) {
    case DataKind.DICTIONARY:
      return PERSONAL_FILE;
    case DataKind.TOUCH:
      return TOUCH_FILE;
    case DataKind.CLIPS:
      return CLIPS_FILE;
    case DataKind.EMOJI:
      return EMOJI_FILE;
    case DataKind.SETTINGS:
      return SETTINGS_FILE;
    case DataKind.EMAILS:
      return EMAIL_FILE;
    default:
      return DEVSTATS_FILE;
  }
}

/** Was von einer Art Daten gespeichert ist: ob es sie gibt, wie groß sie ist und wie viele Einträge sie hat. */
export class DataItem {
  readonly kind: DataKind;
  readonly present: boolean;
  readonly bytes: number;
  /** Eigene Wörter, Berührungen, fixierte Einträge, Adressen, Emoji oder gespeicherte Einstellungen; bei den Messwerten 0. */
  readonly count: number;

  constructor(kind: DataKind, present: boolean, bytes: number, count: number) {
    this.kind = kind;
    this.present = present;
    this.bytes = bytes;
    this.count = count;
  }
}

/** Ergebnis des Einlesens einer Gesamtsicherung. */
export class RestoreReport {
  /** Ist der Text eine Gesamtsicherung? Wenn nicht, wurde nichts verändert. */
  readonly valid: boolean;
  /** Wie viele Teile übernommen wurden. */
  readonly restored: number;
  /** Wie viele Teile in der Sicherung standen, aber ungültig waren und übergangen wurden. */
  readonly skipped: number;
  readonly words: number;
  readonly pairs: number;

  constructor(valid: boolean, restored: number, skipped: number, words: number, pairs: number) {
    this.valid = valid;
    this.restored = restored;
    this.skipped = skipped;
    this.words = words;
    this.pairs = pairs;
  }
}

// Aufbau der Gesamtsicherung: jeder Teil ist der Text der jeweiligen Datei, ein leerer Text heißt „nicht vorhanden“.
class BundleJson {
  format: string = '';
  version: number = 0;
  createdAt: number = 0;
  dictionary: string = '';
  touch: string = '';
  clips: string = '';
  emoji: string = '';
  settings: string = '';
  /** Gemerkte E-Mail-Adressen (ab Teil 29; fehlt in älteren Sicherungen). */
  emails: string = '';
}

/** Länge eines Textes in UTF-8-Bytes. */
export function utf8Length(text: string): number {
  let bytes: number = 0;
  for (let i: number = 0; i < text.length; i++) {
    const c: number = text.charCodeAt(i);
    if (c < 0x80) {
      bytes += 1;
    } else if (c < 0x800) {
      bytes += 2;
    } else if (c >= 0xD800 && c <= 0xDBFF && i + 1 < text.length) {
      bytes += 4;
      i++;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}

/**
 * Alles, was die Tastatur auf dem Gerät speichert, als Ganzes: aufzählen, sichern, wieder einlesen, löschen. Es gibt
 * keine Daten außerhalb dieser Dateien (nichts im Netz, nichts in anderen Ordnern). Die Tastatur bemerkt Änderungen
 * an den Dateien beim nächsten Eingabefeld; nach dem Löschen sorgt der Löschvermerk in den Einstellungen dafür, dass
 * eine laufende Tastatur auch ihren Arbeitsspeicher leert (siehe KeyActions.purgeData).
 */
export class DataBackup {
  private readonly dir: string;

  constructor(dir: string) {
    this.dir = dir;
  }

  private io(kind: DataKind): PersonalFileIo {
    return new SandboxFileIo(this.dir, fileOf(kind), TAG);
  }

  /** Eine Zeile je Art Daten. */
  inventory(): DataItem[] {
    const out: DataItem[] = [];
    for (let i: number = 0; i < DATA_KINDS.length; i++) {
      out.push(this.inspect(DATA_KINDS[i]));
    }
    return out;
  }

  private inspect(kind: DataKind): DataItem {
    const io: PersonalFileIo = this.io(kind);
    const text: string | undefined = io.read();
    if (text === undefined) {
      return new DataItem(kind, false, 0, 0);
    }
    return new DataItem(kind, true, utf8Length(text), this.countOf(kind, io, text));
  }

  private countOf(kind: DataKind, io: PersonalFileIo, text: string): number {
    if (kind === DataKind.DICTIONARY) {
      const personal: PersonalDictionary = new PersonalDictionary();
      personal.attach(io);
      return personal.learnedWords().length;
    }
    if (kind === DataKind.TOUCH) {
      const touch: TouchAdaptation = new TouchAdaptation();
      touch.attach(io);
      let samples: number = 0;
      for (let i: number = 0; i < PROFILE_KEYS.length; i++) {
        samples += touch.summary(PROFILE_KEYS[i]).samples;
      }
      return Math.round(samples);
    }
    if (kind === DataKind.CLIPS) {
      const clips: ClipRestore[] | undefined = ClipboardStorage.parse(text);
      return clips === undefined ? 0 : clips.length;
    }
    if (kind === DataKind.EMOJI) {
      const emoji: EmojiRestore | undefined = EmojiStorage.parse(text);
      return emoji === undefined ? 0 : emoji.recent.length;
    }
    if (kind === DataKind.EMAILS) {
      const emails: EmailMemory = new EmailMemory();
      emails.attach(io);
      return emails.size();
    }
    if (kind === DataKind.SETTINGS) {
      const store: SettingsStore = new SettingsStore();
      store.attach(io);
      store.load();
      return Math.max(0, store.size() - (store.has(LEGACY_DONE_KEY) ? 1 : 0));
    }
    return 0;
  }

  /** Die Gesamtsicherung als Text (JSON). Jeder Teil steht so darin, wie er in seiner Datei liegt. */
  exportAll(now: number): string {
    const bundle: BundleJson = new BundleJson();
    bundle.format = BUNDLE_FORMAT;
    bundle.version = BUNDLE_VERSION;
    bundle.createdAt = now;
    bundle.dictionary = this.partText(DataKind.DICTIONARY);
    bundle.touch = this.partText(DataKind.TOUCH);
    bundle.clips = this.partText(DataKind.CLIPS);
    bundle.emoji = this.partText(DataKind.EMOJI);
    bundle.emails = this.partText(DataKind.EMAILS);
    const store: SettingsStore = new SettingsStore();
    store.attach(this.io(DataKind.SETTINGS));
    store.load();
    bundle.settings = store.size() > 0 ? store.exportText() : '';
    return JSON.stringify(bundle);
  }

  private partText(kind: DataKind): string {
    const text: string | undefined = this.io(kind).read();
    return text === undefined ? '' : text;
  }

  /**
   * Liest eine Gesamtsicherung ein. Das Wörterbuch wird zum vorhandenen hinzugefügt (bei Überschneidungen gilt der größere
   * Wert, wie beim Einlesen auf der Wörterbuch-Seite); Tippanpassung, Zwischenablage, Emoji und Einstellungen ersetzen den
   * bisherigen Stand. Ungültige Teile werden übergangen, gültige übernommen.
   */
  restore(text: string): RestoreReport {
    if (text.length > MAX_BACKUP_CHARS) {
      return new RestoreReport(false, 0, 0, 0, 0);
    }
    const bundle: BundleJson | undefined = DataBackup.parseBundle(text);
    if (bundle === undefined) {
      return new RestoreReport(false, 0, 0, 0, 0);
    }
    let restored: number = 0;
    let skipped: number = 0;
    let words: number = 0;
    let pairs: number = 0;

    if (bundle.dictionary.length > 0) {
      const personal: PersonalDictionary = new PersonalDictionary();
      personal.attach(this.io(DataKind.DICTIONARY));
      const result: ImportResult | undefined = personal.importJson(bundle.dictionary);
      if (result === undefined) {
        skipped++;
      } else {
        personal.flush();
        restored++;
        words = result.words;
        pairs = result.pairs;
      }
    }
    if (bundle.touch.length > 0) {
      if (TouchAdaptation.isValidExport(bundle.touch) && this.io(DataKind.TOUCH).write(bundle.touch)) {
        restored++;
      } else {
        skipped++;
      }
    }
    if (bundle.clips.length > 0) {
      if (ClipboardStorage.parse(bundle.clips) !== undefined && this.io(DataKind.CLIPS).write(bundle.clips)) {
        restored++;
      } else {
        skipped++;
      }
    }
    if (bundle.emoji.length > 0) {
      if (EmojiStorage.parse(bundle.emoji) !== undefined && this.io(DataKind.EMOJI).write(bundle.emoji)) {
        restored++;
      } else {
        skipped++;
      }
    }
    if (bundle.emails.length > 0) {
      const emails: EmailMemory = new EmailMemory();
      emails.attach(this.io(DataKind.EMAILS));
      if (emails.importText(bundle.emails)) {
        restored++;
      } else {
        skipped++;
      }
    }
    if (bundle.settings.length > 0) {
      const store: SettingsStore = new SettingsStore();
      store.attach(this.io(DataKind.SETTINGS));
      store.load();
      if (store.importText(bundle.settings)) {
        restored++;
      } else {
        skipped++;
      }
    }
    Log.info(TAG, `Sicherung eingelesen: ${restored} Teile übernommen, ${skipped} übergangen`);
    return new RestoreReport(true, restored, skipped, words, pairs);
  }

  /**
   * Löscht alles Gespeicherte: Wörterbuch samt Wortpaaren und ausgeblendeten Wörtern, Tippanpassung, fixierte Einträge,
   * gemerkte E-Mail-Adressen, zuletzt benutzte Emoji, Messwerte und den Fehlervermerk, und stellt die Einstellungen auf die Standardwerte. Danach wird der Löschvermerk
   * gesetzt, damit eine laufende Tastatur ihren Arbeitsspeicher ebenfalls leert. Wahr, wenn alle Dateien weg sind.
   */
  eraseAll(now: number): boolean {
    let ok: boolean = true;
    const kinds: DataKind[] = [DataKind.DICTIONARY, DataKind.TOUCH, DataKind.CLIPS, DataKind.EMAILS, DataKind.EMOJI,
      DataKind.STATS];
    for (let i: number = 0; i < kinds.length; i++) {
      if (!this.io(kinds[i]).remove()) {
        ok = false;
      }
    }
    const notes: boolean = this.eraseCrashNote();
    const seen: boolean = new SandboxFileIo(this.dir, CLIP_SEEN_FILE, TAG).remove();
    if (!notes || !seen) {
      ok = false;
    }
    const store: SettingsStore = new SettingsStore();
    store.attach(this.io(DataKind.SETTINGS));
    store.load();
    if (!store.reset() || !store.putNumber(SettingKey.ERASED_AT, now)) {
      ok = false;
    }
    Log.info(TAG, ok ? 'Alle Daten gelöscht' : 'Beim Löschen blieb etwas übrig');
    return ok;
  }

  /** Löscht nur die Messwerte (Entwickler-Seite). */
  eraseStats(): boolean {
    return this.io(DataKind.STATS).remove();
  }

  /**
   * Löscht nur die gemerkten E-Mail-Adressen. Eine laufende Tastatur übernimmt das beim nächsten Eingabefeld (sie sieht, dass
   * die Datei fehlt).
   */
  eraseEmails(): boolean {
    return this.io(DataKind.EMAILS).remove();
  }

  /** Löscht den Vermerk über den letzten abgefangenen Fehler und den Lebenslauf der Tastatur (Entwickler-Seite). */
  eraseCrashNote(): boolean {
    const crash: boolean = new SandboxFileIo(this.dir, CRASH_FILE, TAG).remove();
    const run: boolean = new SandboxFileIo(this.dir, RUN_FILE, TAG).remove();
    return crash && run;
  }

  private static parseBundle(text: string): BundleJson | undefined {
    try {
      const data: BundleJson | null = JSON.parse(text) as BundleJson | null;
      if (data === null || typeof data !== 'object' || data.format !== BUNDLE_FORMAT || typeof data.version !== 'number' ||
        data.version < 1 || data.version > BUNDLE_VERSION) {
        return undefined;
      }
      const out: BundleJson = new BundleJson();
      out.format = data.format;
      out.version = data.version;
      out.dictionary = typeof data.dictionary === 'string' ? data.dictionary : '';
      out.touch = typeof data.touch === 'string' ? data.touch : '';
      out.clips = typeof data.clips === 'string' ? data.clips : '';
      out.emoji = typeof data.emoji === 'string' ? data.emoji : '';
      out.settings = typeof data.settings === 'string' ? data.settings : '';
      out.emails = typeof data.emails === 'string' ? data.emails : '';
      return out;
    } catch (e) {
      Log.warn(TAG, `Sicherung nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }
}
