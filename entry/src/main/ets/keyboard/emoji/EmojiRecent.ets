import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';
import { EMOJI_TONE_MAX } from './EmojiCatalog';

/** So viele zuletzt benutzte Emoji merkt sich die Tastatur. */
export const EMOJI_RECENT_MAX: number = 32;
/** Name der Datei (im App-Speicher der Tastatur, derselbe Ordner wie Wörterbuch und Verlauf). */
export const EMOJI_FILE: string = 'emoji.json';

const TAG: string = 'Emoji';
const FORMAT_NAME: string = 'tasta-emoji-recent';
const FORMAT_VERSION: number = 1;
/** Ein Eintrag ist ein Emoji, höchstens eine lange Joiner-Folge (Familie mit Hautton: 14 Einheiten). */
const ENTRY_MAX_UNITS: number = 32;

// Aufbau der JSON-Datei
class EmojiFileJson {
  format: string = '';
  version: number = 0;
  tone: number = 0;
  recent: string[] = [];
}

/** Was aus der Datei gelesen wurde: der gewählte Hautton und die zuletzt benutzten Emoji. */
export class EmojiRestore {
  readonly tone: number;
  readonly recent: string[];

  constructor(tone: number, recent: string[]) {
    this.tone = tone;
    this.recent = recent;
  }
}

/** Die zuletzt benutzten Emoji (das jüngste zuerst) und der eingestellte Hautton. */
export class EmojiRecent {
  tone: number = 0;
  private list: string[] = [];

  items(): string[] {
    return this.list.slice();
  }

  size(): number {
    return this.list.length;
  }

  /** Merkt ein benutztes Emoji ganz vorn. Wahr, wenn sich die Liste geändert hat. */
  use(text: string): boolean {
    if (text.length === 0 || text.length > ENTRY_MAX_UNITS) {
      return false;
    }
    if (this.list.length > 0 && this.list[0] === text) {
      return false;
    }
    const at: number = this.list.indexOf(text);
    if (at >= 0) {
      this.list.splice(at, 1);
    }
    this.list.unshift(text);
    if (this.list.length > EMOJI_RECENT_MAX) {
      this.list = this.list.slice(0, EMOJI_RECENT_MAX);
    }
    return true;
  }

  /** Leert die Liste (der Hautton bleibt). Wahr, wenn etwas weg ist. */
  clear(): boolean {
    const had: boolean = this.list.length > 0;
    this.list = [];
    return had;
  }

  /** Setzt den Stand zurück: leere Liste, gelber Hautton. */
  reset(): void {
    this.list = [];
    this.tone = 0;
  }

  restore(data: EmojiRestore): void {
    this.tone = data.tone;
    this.list = data.recent.slice(0, EMOJI_RECENT_MAX);
  }
}

/**
 * Sichert den Hautton und die zuletzt benutzten Emoji. Beides liegt nur im App-Speicher der Tastatur. Es gibt keine
 * Datei, solange die Liste leer ist und der Hautton nicht gewählt wurde. Tastatur und App lesen dieselbe Datei;
 * „reloadIfChanged“ bemerkt, dass die App sie geändert oder gelöscht hat.
 */
export class EmojiStorage {
  private io: PersonalFileIo | undefined = undefined;
  /** Dateistand, den der Arbeitsspeicher zuletzt gelesen oder geschrieben hat. */
  private loadedStamp: string = '';

  attach(io: PersonalFileIo, recent: EmojiRecent): void {
    this.io = io;
    this.load(recent);
  }

  /** Hat jemand anderes die Datei geschrieben oder gelöscht, wird neu gelesen. Wahr, wenn gelesen wurde. */
  reloadIfChanged(recent: EmojiRecent): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || io.stamp() === this.loadedStamp) {
      return false;
    }
    this.load(recent);
    return true;
  }

  /** Schreibt den Stand; ist er leer, wird die Datei gelöscht. Wahr, wenn es geklappt hat. */
  save(recent: EmojiRecent): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const empty: boolean = recent.size() === 0 && recent.tone === 0;
    const ok: boolean = empty ? io.remove() : io.write(EmojiStorage.serialize(recent));
    if (ok) {
      this.loadedStamp = io.stamp();
    } else {
      Log.warn(TAG, 'Zuletzt benutzte Emoji nicht gesichert');
    }
    return ok;
  }

  /** Löscht die Datei (für „alle Daten löschen“). */
  removeFile(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const ok: boolean = io.remove();
    if (ok) {
      this.loadedStamp = io.stamp();
    }
    return ok;
  }

  static serialize(recent: EmojiRecent): string {
    const data: EmojiFileJson = new EmojiFileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    data.tone = recent.tone;
    data.recent = recent.items();
    return JSON.stringify(data);
  }

  /** Der Stand einer Sicherung; undefined, wenn der Text keine gültige Sicherung ist. Ungültige Einträge fallen weg. */
  static parse(text: string): EmojiRestore | undefined {
    let data: EmojiFileJson | null = null;
    try {
      data = JSON.parse(text) as EmojiFileJson | null;
    } catch (e) {
      // Die Meldung des Fehlers kann Teile des Inhalts enthalten, deshalb nur seine Art.
      Log.warn(TAG, `Sicherung nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
    if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME ||
      typeof data.version !== 'number' || data.version < 1 || data.version > FORMAT_VERSION) {
      return undefined;
    }
    const tone: number = typeof data.tone === 'number' && Math.floor(data.tone) === data.tone && data.tone >= 0 &&
      data.tone <= EMOJI_TONE_MAX ? data.tone : 0;
    const out: string[] = [];
    if (Array.isArray(data.recent)) {
      for (let i: number = 0; i < data.recent.length; i++) {
        const entry: string | null = data.recent[i];
        if (typeof entry === 'string' && entry.length > 0 && entry.length <= ENTRY_MAX_UNITS &&
          out.indexOf(entry) < 0) {
          out.push(entry);
        }
      }
    }
    return new EmojiRestore(tone, out);
  }

  private load(recent: EmojiRecent): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return;
    }
    this.loadedStamp = io.stamp();
    const text: string | undefined = io.read();
    if (text === undefined) {
      recent.reset();
      return;
    }
    const restored: EmojiRestore | undefined = EmojiStorage.parse(text);
    if (restored === undefined) {
      Log.warn(TAG, 'Datei ist keine gültige Sicherung, sie wird ignoriert');
      recent.reset();
      return;
    }
    recent.restore(restored);
  }
}
