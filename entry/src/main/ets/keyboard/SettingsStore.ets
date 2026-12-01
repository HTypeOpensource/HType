import { Log } from '../common/Log';
import { PersonalFileIo } from './predict/PersonalDictionary';

/** Name der Einstellungsdatei (jede Seite hat ihre eigene im eigenen Ordner, Teil 40). */
export const SETTINGS_FILE: string = 'settings.json';
/** Kennung, dass die frühere Ablage (Preferences der Tastatur bis Teil 19) schon übernommen wurde. */
export const LEGACY_DONE_KEY: string = 'legacy_done';
/** Löschvermerk der App (siehe SettingKey.ERASED_AT). Er gehört zu diesem Gerät und kommt nie in eine Sicherung. */
export const ERASED_AT_KEY: string = 'erased_at';
/** Schlüssel des Stands der Standardwerte (siehe KeyboardSettings.migrateDefaults). */
export const DEFAULTS_REV_KEY: string = 'defaults_rev';

const FORMAT_NAME: string = 'tasta-settings';
const FORMAT_VERSION: number = 1;
const TAG: string = 'Einstellungen';
/** Längere Texte sind keine Einstellung dieser Tastatur (Sprache und Untermodus sind kurz). */
const MAX_TEXT: number = 64;
const MAX_ENTRIES: number = 256;

interface EntryJson {
  key?: string;
  num?: number;
  text?: string;
}

interface FileJson {
  format?: string;
  version?: number;
  entries?: EntryJson[];
}

/** Ein gespeicherter Wert: entweder eine Zahl (Schalter sind 0 und 1) oder ein kurzer Text. */
class StoredValue {
  readonly isText: boolean;
  readonly num: number;
  readonly text: string;

  constructor(isText: boolean, num: number, text: string) {
    this.isText = isText;
    this.num = num;
    this.text = text;
  }
}

/** Ein Wert samt Schlüssel, zum Sortieren beim Schreiben. */
class NamedValue {
  readonly key: string;
  readonly value: StoredValue;

  constructor(key: string, value: StoredValue) {
    this.key = key;
    this.value = value;
  }
}

/**
 * Die Einstellungen als eine kleine JSON-Datei im App-Speicher. Tastatur und Einstellungs-App laufen in
 * verschiedenen Prozessen; Huawei rät für Preferences von mehreren Prozessen aus ab (Datei kann beschädigt werden).
 * Deshalb schreibt jeder Prozess diese Datei selbst: erst in eine Hilfsdatei, dann umbenannt (siehe SandboxFileIo).
 * Vor jedem Schreiben wird eine zwischenzeitlich vom anderen Prozess geänderte Datei neu gelesen und nur der
 * eigene Schlüssel darübergelegt, damit sich beide Seiten nicht gegenseitig überschreiben.
 *
 * Ob die Datei sich geändert hat, erkennt reloadIfChanged am Inhalt, nicht an Größe und Zeit: Ein Schalter von 0 auf 1
 * ändert die Größe nicht, und die Änderungszeit zählt nur Sekunden.
 */
export class SettingsStore {
  private io: PersonalFileIo | undefined = undefined;
  private values: Map<string, StoredValue> = new Map<string, StoredValue>();
  /** Der Text, den die Datei bei der letzten Berührung (Lesen oder eigenes Schreiben) hatte. */
  private lastText: string = '';
  private readonly pending: string[] = [];
  /** Wird nach jedem erfolgreichen Schreiben oder Zurücksetzen gerufen (die Tastatur meldet daran der App ihren Stand, Teil 40). */
  private committedListener: (() => void) | undefined = undefined;

  attach(io: PersonalFileIo): void {
    this.io = io;
  }

  /** Meldet sich bei jedem erfolgreichen Schreiben. Es gibt nur einen Beobachter; ein neuer ersetzt den alten. */
  onCommitted(listener: (() => void) | undefined): void {
    this.committedListener = listener;
  }

  private notifyCommitted(): void {
    const listener: (() => void) | undefined = this.committedListener;
    if (listener === undefined) {
      return;
    }
    try {
      listener();
    } catch (e) {
      Log.warn(TAG, `Beobachter der Einstellungen fehlgeschlagen (${(e as Error).name})`);
    }
  }

  /** Liest die Datei. true, wenn es sie gibt und sie gültig ist. */
  load(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const text: string | undefined = io.read();
    this.pending.length = 0;
    if (text === undefined) {
      this.values = new Map<string, StoredValue>();
      this.lastText = '';
      return false;
    }
    const parsed: Map<string, StoredValue> | undefined = SettingsStore.parse(text);
    this.lastText = text;
    if (parsed === undefined) {
      this.values = new Map<string, StoredValue>();
      return false;
    }
    this.values = parsed;
    return true;
  }

  /** Hat der andere Prozess die Datei geändert? Dann gilt ab jetzt ihr Inhalt. */
  reloadIfChanged(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const text: string | undefined = io.read();
    const current: string = text === undefined ? '' : text;
    if (current === this.lastText) {
      return false;
    }
    this.load();
    return true;
  }

  has(key: string): boolean {
    return this.values.has(key);
  }

  size(): number {
    return this.values.size;
  }

  getNumber(key: string, fallback: number): number {
    const value: StoredValue | undefined = this.values.get(key);
    return value !== undefined && !value.isText ? value.num : fallback;
  }

  getBool(key: string, fallback: boolean): boolean {
    const value: StoredValue | undefined = this.values.get(key);
    return value !== undefined && !value.isText ? value.num !== 0 : fallback;
  }

  getString(key: string, fallback: string): string {
    const value: StoredValue | undefined = this.values.get(key);
    return value !== undefined && value.isText ? value.text : fallback;
  }

  /** Merkt einen Wert vor; geschrieben wird erst mit commit(). */
  setNumber(key: string, value: number): void {
    if (!Number.isFinite(value)) {
      return;
    }
    this.values.set(key, new StoredValue(false, value, ''));
    this.markPending(key);
  }

  setBool(key: string, value: boolean): void {
    this.setNumber(key, value ? 1 : 0);
  }

  setString(key: string, value: string): void {
    this.values.set(key, new StoredValue(true, 0, value.length > MAX_TEXT ? value.substring(0, MAX_TEXT) : value));
    this.markPending(key);
  }

  putNumber(key: string, value: number): boolean {
    this.setNumber(key, value);
    return this.commit();
  }

  putBool(key: string, value: boolean): boolean {
    this.setBool(key, value);
    return this.commit();
  }

  putString(key: string, value: string): boolean {
    this.setString(key, value);
    return this.commit();
  }

  /**
   * Schreibt die vorgemerkten Werte. Hat der andere Prozess die Datei inzwischen geändert, wird sie zuerst gelesen
   * und nur der Inhalt der vorgemerkten Schlüssel darübergelegt.
   */
  commit(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const onDisk: string | undefined = io.read();
    const current: string = onDisk === undefined ? '' : onDisk;
    if (current !== this.lastText) {
      const external: Map<string, StoredValue> | undefined = onDisk === undefined ? undefined : SettingsStore.parse(onDisk);
      const merged: Map<string, StoredValue> = external === undefined ? new Map<string, StoredValue>() : external;
      for (let i: number = 0; i < this.pending.length; i++) {
        const mine: StoredValue | undefined = this.values.get(this.pending[i]);
        if (mine !== undefined) {
          merged.set(this.pending[i], mine);
        }
      }
      this.values = merged;
    }
    this.pending.length = 0;
    const text: string = SettingsStore.serialize(this.values);
    if (!io.write(text)) {
      Log.warn(TAG, 'Einstellungen nicht gespeichert');
      return false;
    }
    this.lastText = text;
    this.notifyCommitted();
    return true;
  }

  /** Setzt alles zurück auf die Standardwerte, behält aber die Kennung der übernommenen früheren Ablage. */
  reset(): boolean {
    const keepLegacy: boolean = this.values.has(LEGACY_DONE_KEY);
    const revision: StoredValue | undefined = this.values.get(DEFAULTS_REV_KEY);
    this.values = new Map<string, StoredValue>();
    this.pending.length = 0;
    if (keepLegacy) {
      this.values.set(LEGACY_DONE_KEY, new StoredValue(false, 1, ''));
    }
    if (revision !== undefined) {
      // Die Standardwerte gelten nach dem Zurücksetzen ohnehin; der Stand verhindert, dass die Tastatur sie noch einmal überlegt.
      this.values.set(DEFAULTS_REV_KEY, revision);
    }
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const text: string = SettingsStore.serialize(this.values);
    if (!io.write(text)) {
      return false;
    }
    this.lastText = text;
    this.notifyCommitted();
    return true;
  }

  /** Der Inhalt als Text (für die Gesamtsicherung); ohne die Kennung der früheren Ablage, den Löschvermerk und den Stand der Standardwerte. */
  exportText(): string {
    const copy: Map<string, StoredValue> = new Map<string, StoredValue>(this.values);
    copy.delete(LEGACY_DONE_KEY);
    copy.delete(ERASED_AT_KEY);
    copy.delete(DEFAULTS_REV_KEY);
    return SettingsStore.serialize(copy);
  }

  /**
   * Übernimmt eine Sicherung: ihre Werte ersetzen die gleichnamigen. false, wenn der Text keine Einstellungsdatei ist.
   * Geschrieben wird sofort. Die Kennung der früheren Ablage und der Löschvermerk werden nie übernommen: Ein Vermerk aus
   * einer Sicherung würde die laufende Tastatur dazu bringen, das gerade eingelesene Wörterbuch wieder zu löschen.
   */
  importText(text: string): boolean {
    const parsed: Map<string, StoredValue> | undefined = SettingsStore.parse(text);
    if (parsed === undefined) {
      return false;
    }
    parsed.forEach((value: StoredValue, key: string): void => {
      if (key !== LEGACY_DONE_KEY && key !== ERASED_AT_KEY && key !== DEFAULTS_REV_KEY) {
        this.values.set(key, value);
        this.markPending(key);
      }
    });
    return this.commit();
  }

  private markPending(key: string): void {
    if (!this.pending.includes(key)) {
      this.pending.push(key);
    }
  }

  private static serialize(values: Map<string, StoredValue>): string {
    const items: NamedValue[] = [];
    values.forEach((value: StoredValue, key: string): void => {
      items.push(new NamedValue(key, value));
    });
    items.sort((a: NamedValue, b: NamedValue): number => (a.key < b.key ? -1 : (a.key > b.key ? 1 : 0)));
    const entries: EntryJson[] = [];
    for (let i: number = 0; i < items.length; i++) {
      const value: StoredValue = items[i].value;
      if (value.isText) {
        entries.push({ key: items[i].key, text: value.text });
      } else {
        entries.push({ key: items[i].key, num: value.num });
      }
    }
    const data: FileJson = { format: FORMAT_NAME, version: FORMAT_VERSION, entries: entries };
    return JSON.stringify(data);
  }

  private static parse(text: string): Map<string, StoredValue> | undefined {
    try {
      const data: FileJson | null = JSON.parse(text) as FileJson | null;
      if (data === null || data.format !== FORMAT_NAME || typeof data.version !== 'number' ||
        data.version < 1 || data.version > FORMAT_VERSION || !Array.isArray(data.entries)) {
        return undefined;
      }
      const result: Map<string, StoredValue> = new Map<string, StoredValue>();
      const count: number = Math.min(data.entries.length, MAX_ENTRIES);
      for (let i: number = 0; i < count; i++) {
        const entry: EntryJson = data.entries[i];
        if (typeof entry.key !== 'string' || entry.key.length === 0 || entry.key.length > MAX_TEXT) {
          continue;
        }
        if (typeof entry.text === 'string') {
          result.set(entry.key, new StoredValue(true, 0, entry.text.length > MAX_TEXT ?
          entry.text.substring(0, MAX_TEXT) : entry.text));
        } else if (typeof entry.num === 'number' && Number.isFinite(entry.num)) {
          result.set(entry.key, new StoredValue(false, entry.num, ''));
        }
      }
      return result;
    } catch (e) {
      Log.warn(TAG, `Datei nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }
}
