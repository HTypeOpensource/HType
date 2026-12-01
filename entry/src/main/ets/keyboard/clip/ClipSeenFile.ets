import { PersonalFileIo } from '../predict/PersonalDictionary';
import { ClipSeenStore } from './ClipOffer';

/** Name der Datei mit dem zuletzt gesehenen Änderungszähler der Zwischenablage (nur eine Zahl, nie ein Inhalt). */
export const CLIP_SEEN_FILE: string = 'clipseen.txt';

/**
 * Merkt den Änderungszähler der Zwischenablage über das Ende des Tastaturprozesses hinaus. Ohne das wüsste ein frisch
 * gestarteter Prozess nicht, ob seit seinem letzten Lauf etwas kopiert wurde, und bot den soeben kopierten Text nie an: Der
 * typische Ablauf ist, in einer App zu kopieren, während die Tastatur gar nicht läuft, und sie danach in einer anderen zu öffnen.
 */
export class ClipSeenFile implements ClipSeenStore {
  private readonly io: PersonalFileIo;

  constructor(io: PersonalFileIo) {
    this.io = io;
  }

  /** Der gemerkte Zähler; -1, wenn es keinen gibt (erster Start, Daten gelöscht) oder die Datei unlesbar ist. */
  load(): number {
    const text: string | undefined = this.io.read();
    if (text === undefined) {
      return -1;
    }
    const value: number = Number.parseInt(text.trim(), 10);
    return Number.isFinite(value) && value >= 0 ? value : -1;
  }

  save(count: number): void {
    if (count >= 0) {
      this.io.write(String(Math.floor(count)));
    }
  }
}
