import { Board, PlacedKey } from '../layout/Board';

/** So viele Zeichen merkt sich die Spur höchstens (ein Wort ist kürzer; ältere Einträge fallen heraus). */
export const MAX_TRAIL: number = 48;

/** Ein Berührungspunkt in Koordinaten der Tastenfläche (vp) mit der Taste, die er ausgelöst hat. */
export class TouchPoint {
  readonly x: number;
  readonly y: number;
  readonly key: PlacedKey;
  /** Die Tastenfläche, auf der getippt wurde; nach einem neuen Layout sind die Punkte nicht mehr vergleichbar. */
  readonly board: Board;

  constructor(x: number, y: number, key: PlacedKey, board: Board) {
    this.x = x;
    this.y = y;
    this.key = key;
    this.board = board;
  }
}

/** Ein Zeichen des angefangenen Wortes. Ohne Punkt, wenn es nicht über eine Taste kam (Alternativenleiste). */
export class TouchSample {
  readonly text: string;
  readonly point: TouchPoint | undefined;

  constructor(text: string, point: TouchPoint | undefined) {
    this.text = text;
    this.point = point;
  }
}

/**
 * Die rohen Berührungspunkte der zuletzt getippten Zeichen eines Wortes. Die Spur wird an jeder Wortgrenze
 * geleert (Leerzeichen, Satzzeichen, Enter, Ebenenwechsel, neues Feld). Sie muss nicht mit dem Text im Feld
 * Schritt halten: Wer sie benutzt, prüft mit forWord, ob sie zum Wort passt.
 */
export class TouchTrail {
  private samples: TouchSample[] = [];

  size(): number {
    return this.samples.length;
  }

  push(sample: TouchSample): void {
    this.samples.push(sample);
    if (this.samples.length > MAX_TRAIL) {
      this.samples.shift();
    }
  }

  removeLast(): void {
    if (this.samples.length > 0) {
      this.samples.pop();
    }
  }

  clear(): void {
    if (this.samples.length > 0) {
      this.samples = [];
    }
  }

  /**
   * Die Einträge der letzten word.length Zeichen, wenn sie zu word passen (ohne Rücksicht auf Groß- und
   * Kleinschreibung) und alle Punkte auf der Tastenfläche board entstanden sind. Sonst undefined: Dann ist
   * unbekannt, wohin getippt wurde, und das Wort wird ohne Tippmodell behandelt.
   */
  forWord(word: string, board: Board): TouchSample[] | undefined {
    const length: number = word.length;
    if (length === 0 || length > this.samples.length) {
      return undefined;
    }
    const start: number = this.samples.length - length;
    const out: TouchSample[] = [];
    for (let i: number = 0; i < length; i++) {
      const sample: TouchSample = this.samples[start + i];
      if (sample.text.toLowerCase() !== word.charAt(i).toLowerCase()) {
        return undefined;
      }
      if (sample.point !== undefined && sample.point.board !== board) {
        return undefined;
      }
      out.push(sample);
    }
    return out;
  }

  /** Alle Berührungspunkte der Spur auf der Tastenfläche board (für die Anzeige), ältester zuerst. */
  points(board: Board): TouchPoint[] {
    const out: TouchPoint[] = [];
    for (let i: number = 0; i < this.samples.length; i++) {
      const point: TouchPoint | undefined = this.samples[i].point;
      if (point !== undefined && point.board === board) {
        out.push(point);
      }
    }
    return out;
  }
}
