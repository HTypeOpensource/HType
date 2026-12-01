import { Board, PlacedKey } from '../layout/Board';
import { letterCode } from '../touch/TouchEvidence';
import { RESAMPLE_COUNT, ResampledPath, SwipePath } from './SwipePath';

/** Eine Taste zählt zur Folge der Tasten entlang des Pfads, wenn mindestens so viele Abtastpunkte hintereinander in ihr liegen. */
export const MIN_RUN: number = 2;
/** So viele Abtastpunkte vor und nach einem Punkt bestimmen, wie stark der Pfad dort abbiegt. */
export const CORNER_SPAN: number = 2;
/** Ein Punkt, an dem der Pfad stärker abbiegt (Kosinus des Winkels darunter, hier über 60 Grad), ist eine Ecke. */
export const CORNER_COS: number = 0.5;
/** Die Folge der Tasten entlang des Pfads zeigt höchstens so viele Zeichen (Entwickleranzeige). */
export const MAX_KEYS_SHOWN: number = 24;

/** Was von einem fertigen Wischen übrig bleibt: der abgetastete Pfad und die Tasten, über die er läuft. */
export class SwipeResult {
  readonly board: Board;
  readonly path: ResampledPath;
  /** Buchstabentasten entlang des Pfads in der Reihenfolge, in der der Finger sie berührt hat (ohne Wiederholungen hintereinander). */
  readonly keys: PlacedKey[];
  /** Länge des rohen Pfads in vp. */
  readonly lengthVp: number;
  readonly durationMs: number;
  readonly rawPoints: number;

  constructor(board: Board, path: ResampledPath, keys: PlacedKey[], lengthVp: number, durationMs: number,
    rawPoints: number) {
    this.board = board;
    this.path = path;
    this.keys = keys;
    this.lengthVp = lengthVp;
    this.durationMs = durationMs;
    this.rawPoints = rawPoints;
  }

  /** Erste und letzte Buchstabentaste des Pfads (die Filter der Kandidatensuche); undefined ohne Buchstabentasten. */
  startKey(): PlacedKey | undefined {
    return this.keys.length > 0 ? this.keys[0] : undefined;
  }

  endKey(): PlacedKey | undefined {
    return this.keys.length > 0 ? this.keys[this.keys.length - 1] : undefined;
  }

  /** Die Buchstaben der Tasten entlang des Pfads, klein geschrieben, durch Leerzeichen getrennt. */
  keysText(): string {
    const letters: string[] = [];
    for (let i: number = 0; i < this.keys.length && i < MAX_KEYS_SHOWN; i++) {
      letters.push(this.keys[i].model.output.toLowerCase());
    }
    const more: string = this.keys.length > MAX_KEYS_SHOWN ? ' …' : '';
    return letters.join(' ') + more;
  }
}

/**
 * Was die Entwickleranzeige zum letzten Wischen zeigt: Start- und Endtaste, Länge, Dauer, Tasten entlang des Pfads,
 * die besten Wörter mit ihren Anteilen, die Zeiten für Auswertung, Wortsuche und das Ganze bis zum gesendeten Wort
 * und, falls nichts eingefügt wurde, der Grund dafür.
 */
export class SwipeInfo {
  readonly start: string;
  readonly end: string;
  readonly lengthVp: number;
  readonly durationMs: number;
  readonly keys: string;
  /** Zeit der Auswertung nach dem Loslassen in Millisekunden. */
  readonly finishMs: number;
  /** Die besten Wörter, etwa „heute 62 % · heut 20 %“, oder der Grund, warum es keine gibt. */
  readonly words: string;
  /** Zeit der Wortsuche in Millisekunden. */
  readonly searchMs: number;
  /**
   * Zeit vom Loslassen bis das Wort an das Eingabefeld übergeben ist (Auswertung, Suche, Einfügen), in Millisekunden.
   * Wann das Feld den Text zeigt, hängt von der App ab und ist darin nicht enthalten.
   */
  readonly totalMs: number;
  /** Grund, warum nichts eingefügt wurde („keine Treffer“, „Auswahl im Feld“); leer, wenn ein Wort eingefügt wurde. */
  readonly note: string;

  constructor(start: string, end: string, lengthVp: number, durationMs: number, keys: string, finishMs: number,
    words: string, searchMs: number, totalMs: number, note: string) {
    this.start = start;
    this.end = end;
    this.lengthVp = lengthVp;
    this.durationMs = durationMs;
    this.keys = keys;
    this.finishMs = finishMs;
    this.words = words;
    this.searchMs = searchMs;
    this.totalMs = totalMs;
    this.note = note;
  }
}

/** Buchstabe einer Taste für die Anzeige; „–“, wenn es keine gibt. */
export function keyLetter(key: PlacedKey | undefined): string {
  return key === undefined ? '\u2013' : key.model.output.toLowerCase();
}

/**
 * Biegt der Pfad am Abtastpunkt index (oder an einem Nachbarpunkt) stark ab? Dort hat der Finger gedreht, und
 * Buchstaben liegen beim Wischen oft an solchen Ecken, auch wenn der Pfad die Taste nur streift.
 */
function isCorner(sampled: ResampledPath, index: number): boolean {
  const count: number = sampled.xs.length;
  for (let i: number = index - 1; i <= index + 1; i++) {
    if (i - CORNER_SPAN < 0 || i + CORNER_SPAN > count - 1) {
      continue;
    }
    const ax: number = sampled.xs[i] - sampled.xs[i - CORNER_SPAN];
    const ay: number = sampled.ys[i] - sampled.ys[i - CORNER_SPAN];
    const bx: number = sampled.xs[i + CORNER_SPAN] - sampled.xs[i];
    const by: number = sampled.ys[i + CORNER_SPAN] - sampled.ys[i];
    const la: number = Math.sqrt(ax * ax + ay * ay);
    const lb: number = Math.sqrt(bx * bx + by * by);
    if (la > 0 && lb > 0 && (ax * bx + ay * by) / (la * lb) < CORNER_COS) {
      return true;
    }
  }
  return false;
}

/**
 * Wertet einen Pfad aus: glätten, in RESAMPLE_COUNT gleichen Abständen abtasten und feststellen, über welche
 * Buchstabentasten er läuft. Tasten, die nur ein Punkt streift, zählen nicht, außer der Pfad biegt dort ab
 * (eine Ecke); erste und letzte Taste des Pfads zählen immer.
 */
export function analyzeSwipe(path: SwipePath, board: Board): SwipeResult {
  const sampled: ResampledPath = path.resample(RESAMPLE_COUNT);
  const keys: PlacedKey[] = [];
  const count: number = sampled.xs.length;
  let current: PlacedKey | undefined = undefined;
  let run: number = 0;
  for (let i: number = 0; i < count; i++) {
    const hit: PlacedKey | undefined = board.hit(sampled.xs[i], sampled.ys[i]);
    const key: PlacedKey | undefined = hit !== undefined && letterCode(hit) >= 0 ? hit : undefined;
    if (key !== undefined && key === current) {
      run++;
    } else {
      current = key;
      run = 1;
    }
    if (key === undefined) {
      continue;
    }
    const isFirst: boolean = keys.length === 0;
    const isLast: boolean = i === count - 1;
    const repeats: boolean = !isFirst && keys[keys.length - 1] === key;
    if (repeats) {
      continue;
    }
    if (isFirst || isLast || run >= MIN_RUN || (run === 1 && isCorner(sampled, i))) {
      keys.push(key);
    }
  }
  return new SwipeResult(board, sampled, keys, path.length(), path.durationMs(), path.size());
}
