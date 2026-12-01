import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';
import { ClipboardHistory, ClipItem, ClipRestore } from './ClipboardHistory';

/** Name der Datei mit den fixierten Einträgen (im App-Speicher der Tastatur, derselbe Ordner wie das Wörterbuch). */
export const CLIPS_FILE: string = 'clips.json';

const TAG: string = 'Zwischenablage';
const FORMAT_NAME: string = 'tasta-clips';
const FORMAT_VERSION: number = 1;

// Aufbau der JSON-Datei
class ClipJson {
  t: string = '';
  s: number = 0;
}

class ClipFileJson {
  format: string = '';
  version: number = 0;
  clips: ClipJson[] = [];
}

/**
 * Sichert die fixierten Einträge des Verlaufs. Nicht fixierte Einträge kommen nie auf den Datenträger: Sie liegen
 * nur im Arbeitsspeicher des Tastaturprozesses und sind weg, wenn das System ihn beendet oder eine Stunde vergeht.
 * Ohne fixierte Einträge gibt es keine Datei. Tastatur und App lesen dieselbe Datei; „reloadIfChanged“ bemerkt,
 * dass die App sie geschrieben oder gelöscht hat. Inhalte werden nicht protokolliert.
 */
export class ClipboardStorage {
  private io: PersonalFileIo | undefined = undefined;
  /** Dateistand, den der Arbeitsspeicher zuletzt gelesen oder geschrieben hat. */
  private loadedStamp: string = '';

  /** Verbindet die Ablage und lädt die fixierten Einträge in den Verlauf. */
  attach(io: PersonalFileIo, history: ClipboardHistory, now: number): void {
    this.io = io;
    this.load(history, now);
  }

  /** Hat jemand anderes die Datei geschrieben oder gelöscht, werden die fixierten Einträge neu gelesen. */
  reloadIfChanged(history: ClipboardHistory, now: number): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || io.stamp() === this.loadedStamp) {
      return false;
    }
    this.load(history, now);
    return true;
  }

  /** Schreibt die fixierten Einträge; gibt es keine, wird die Datei gelöscht. Wahr, wenn es geklappt hat. */
  save(history: ClipboardHistory): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const pinned: ClipItem[] = history.pinnedItems();
    const ok: boolean = pinned.length === 0 ? io.remove() : io.write(ClipboardStorage.serialize(pinned));
    if (ok) {
      this.loadedStamp = io.stamp();
    } else {
      Log.warn(TAG, 'Fixierte Einträge nicht gesichert');
    }
    return ok;
  }

  /** Löscht die Datei (für „alle Daten löschen“); der Verlauf im Arbeitsspeicher bleibt unberührt. */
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

  static serialize(items: ClipItem[]): string {
    const data: ClipFileJson = new ClipFileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    for (let i: number = 0; i < items.length; i++) {
      const clip: ClipJson = new ClipJson();
      clip.t = items[i].text;
      clip.s = items[i].savedAt;
      data.clips.push(clip);
    }
    return JSON.stringify(data);
  }

  /** Die Einträge einer Sicherung; undefined, wenn der Text keine gültige Sicherung ist. Ungültige Einträge fallen weg. */
  static parse(text: string): ClipRestore[] | undefined {
    let data: ClipFileJson | null = null;
    try {
      data = JSON.parse(text) as ClipFileJson | null;
    } catch (e) {
      // Die Meldung des Fehlers kann Teile des Inhalts enthalten, deshalb nur seine Art.
      Log.warn(TAG, `Sicherung nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
    if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME ||
      typeof data.version !== 'number' || data.version < 1 || data.version > FORMAT_VERSION ||
      !Array.isArray(data.clips)) {
      return undefined;
    }
    const out: ClipRestore[] = [];
    for (let i: number = 0; i < data.clips.length; i++) {
      const clip: ClipJson | null = data.clips[i];
      if (clip === null || typeof clip !== 'object' || typeof clip.t !== 'string') {
        continue;
      }
      const saved: number = typeof clip.s === 'number' && Number.isFinite(clip.s) ? clip.s : 0;
      out.push(new ClipRestore(clip.t, saved));
    }
    return out;
  }

  private load(history: ClipboardHistory, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return;
    }
    this.loadedStamp = io.stamp();
    const text: string | undefined = io.read();
    if (text === undefined) {
      history.replacePinned([], now);
      return;
    }
    const saved: ClipRestore[] | undefined = ClipboardStorage.parse(text);
    if (saved === undefined) {
      Log.warn(TAG, 'Datei ist keine gültige Sicherung, sie wird ignoriert');
      history.replacePinned([], now);
      return;
    }
    history.replacePinned(saved, now);
  }
}
