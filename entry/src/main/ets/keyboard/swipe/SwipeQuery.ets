import { LETTER_COUNT, MAX_WORD_LETTERS } from './LetterFold';
import { LetterKeys } from './SwipeKeys';
import { RESAMPLE_COUNT, ResampledPath } from './SwipePath';

/** Ein Anfangs- oder Endbuchstabe kommt in Frage, wenn seine Taste höchstens so weit (in Tastenabständen) vom Pfadende liegt. */
export const END_RADIUS: number = 1.4;
/** Jede Taste des Wortes muss höchstens so nah (in Tastenabständen) am Pfad liegen. */
export const COVER_MAX: number = 1.5;
/** Die Länge des Idealpfads eines Wortes im Verhältnis zur Länge des gewischten Pfads liegt zwischen diesen Werten. */
export const RATIO_MIN: number = 0.55;
export const RATIO_MAX: number = 1.9;
/** Wer eine Taste nicht trifft, liegt nicht auf dem Pfad: ein sehr großer Abstand. */
const FAR: number = 1000000;
/** Bei der verzerrten Abstandsrechnung darf ein Punkt höchstens so viele Abtastpunkte vor oder zurück zugeordnet werden. */
export const WARP_BAND: number = 6;

/**
 * Ein Wischen, vorbereitet für den Vergleich mit Wörtern. Alle Längen sind in Tastenabständen angegeben
 * (waagrecht durch den Abstand der Tastenmitten, senkrecht durch den Abstand der Reihen geteilt), damit ein Fehler
 * von einer halben Taste auf Handy und Tablet, hoch und quer gleich viel zählt.
 *
 * Der Vergleich hat zwei Stufen. Die billige prüft nur, ob jede Taste des Wortes nah am Pfad liegt und die Wege
 * ähnlich lang sind; sie braucht je Wort nur wenige Zahlenabfragen. Erst die Wörter, die sie bestehen, werden
 * mit dem Pfad Punkt für Punkt verglichen.
 */
export class SwipeQuery {
  readonly keys: LetterKeys;
  /** Der abgetastete Pfad in Tastenabständen. */
  readonly px: number[] = [];
  readonly py: number[] = [];
  /** Länge des abgetasteten Pfads in Tastenabständen. */
  readonly length: number;
  /** Je Taste der kleinste Abstand (in Tastenabständen) zu einem Punkt des Pfads. */
  readonly nearest: number[] = new Array<number>(LETTER_COUNT).fill(FAR);
  /** Tasten, von denen der Pfad ausgehen kann, und Tasten, auf denen er enden kann. */
  readonly startKeys: number[] = [];
  readonly endKeys: number[] = [];

  private readonly kx: number[] = new Array<number>(LETTER_COUNT).fill(0);
  private readonly ky: number[] = new Array<number>(LETTER_COUNT).fill(0);
  private readonly pair: number[] = new Array<number>(LETTER_COUNT * LETTER_COUNT).fill(0);
  private readonly tx: number[] = new Array<number>(RESAMPLE_COUNT).fill(0);
  private readonly ty: number[] = new Array<number>(RESAMPLE_COUNT).fill(0);
  private readonly cum: number[] = new Array<number>(MAX_WORD_LETTERS + 1).fill(0);
  private readonly rowA: number[] = new Array<number>(RESAMPLE_COUNT).fill(0);
  private readonly rowB: number[] = new Array<number>(RESAMPLE_COUNT).fill(0);

  constructor(path: ResampledPath, keys: LetterKeys) {
    this.keys = keys;
    const n: number = path.xs.length;
    let length: number = 0;
    for (let i: number = 0; i < n; i++) {
      this.px.push(path.xs[i] / keys.pitchX);
      this.py.push(path.ys[i] / keys.pitchY);
      if (i > 0) {
        length += SwipeQuery.dist(this.px[i], this.py[i], this.px[i - 1], this.py[i - 1]);
      }
    }
    this.length = length;
    for (let c: number = 0; c < LETTER_COUNT; c++) {
      if (!keys.present[c]) {
        continue;
      }
      this.kx[c] = keys.xs[c] / keys.pitchX;
      this.ky[c] = keys.ys[c] / keys.pitchY;
    }
    for (let a: number = 0; a < LETTER_COUNT; a++) {
      for (let b: number = 0; b < LETTER_COUNT; b++) {
        this.pair[a * LETTER_COUNT + b] = keys.present[a] && keys.present[b] ?
          SwipeQuery.dist(this.kx[a], this.ky[a], this.kx[b], this.ky[b]) : FAR;
      }
    }
    for (let c: number = 0; c < LETTER_COUNT; c++) {
      if (!keys.present[c]) {
        continue;
      }
      let best: number = FAR;
      for (let i: number = 0; i < n; i++) {
        const d: number = SwipeQuery.dist(this.px[i], this.py[i], this.kx[c], this.ky[c]);
        if (d < best) {
          best = d;
        }
      }
      this.nearest[c] = best;
      if (n > 0 && SwipeQuery.dist(this.px[0], this.py[0], this.kx[c], this.ky[c]) <= END_RADIUS) {
        this.startKeys.push(c);
      }
      if (n > 0 && SwipeQuery.dist(this.px[n - 1], this.py[n - 1], this.kx[c], this.ky[c]) <= END_RADIUS) {
        this.endKeys.push(c);
      }
    }
  }

  /**
   * Billige Prüfung eines Wortes (Tasten ab Stelle at, m Stück): Jede Taste muss nah am Pfad liegen, und der Weg
   * durch die Tastenmitten darf nicht viel länger oder kürzer als der gewischte sein. Gibt den mittleren Abstand
   * der Tasten zum Pfad zurück (in Tastenabständen, klein ist gut) oder -1, wenn das Wort ausscheidet.
   */
  prefilter(letters: Uint8Array, at: number, m: number): number {
    let sum: number = 0;
    let route: number = 0;
    let previous: number = -1;
    for (let j: number = 0; j < m; j++) {
      const code: number = letters[at + j];
      const d: number = this.nearest[code];
      if (d > COVER_MAX) {
        return -1;
      }
      sum += d;
      if (previous >= 0) {
        route += this.pair[previous * LETTER_COUNT + code];
      }
      previous = code;
    }
    if (this.length <= 0) {
      return -1;
    }
    const ratio: number = route / this.length;
    if (ratio < RATIO_MIN || ratio > RATIO_MAX) {
      return -1;
    }
    return sum / m;
  }

  /**
   * Abstand zwischen dem gewischten Pfad und dem Idealpfad des Wortes (Linienzug durch die Tastenmitten): Der
   * Idealpfad wird wie der gewischte in RESAMPLE_COUNT gleichen Abständen abgetastet; die Punkte dürfen sich um
   * bis zu WARP_BAND Stellen verschieben (verzerrter Vergleich), weil niemand an jeder Taste gleich lang
   * verweilt. Das Ergebnis ist der mittlere Abstand je Punkt in Tastenabständen.
   */
  shape(letters: Uint8Array, at: number, m: number): number {
    this.template(letters, at, m);
    return this.warp();
  }

  /**
   * Wie genau Anfang und Ende des Pfads auf der ersten und letzten Taste des Wortes liegen: der mittlere Abstand
   * (in Tastenabständen). Der Finger wird bewusst auf die erste Taste gesetzt und auf der letzten gehoben; beide
   * Punkte sagen deshalb mehr als irgendein Punkt dazwischen.
   */
  ends(letters: Uint8Array, at: number, m: number): number {
    const first: number = letters[at];
    const last: number = letters[at + m - 1];
    const n: number = this.px.length;
    return (SwipeQuery.dist(this.px[0], this.py[0], this.kx[first], this.ky[first]) +
      SwipeQuery.dist(this.px[n - 1], this.py[n - 1], this.kx[last], this.ky[last])) / 2;
  }

  private template(letters: Uint8Array, at: number, m: number): void {
    const cum: number[] = this.cum;
    cum[0] = 0;
    for (let j: number = 1; j < m; j++) {
      cum[j] = cum[j - 1] + this.pair[letters[at + j - 1] * LETTER_COUNT + letters[at + j]];
    }
    const total: number = cum[m - 1];
    let seg: number = 1;
    for (let k: number = 0; k < RESAMPLE_COUNT; k++) {
      const target: number = total * k / (RESAMPLE_COUNT - 1);
      while (seg < m - 1 && cum[seg] < target) {
        seg++;
      }
      const from: number = letters[at + seg - 1];
      const to: number = letters[at + seg];
      const span: number = cum[seg] - cum[seg - 1];
      const f: number = span > 0 ? Math.min(1, Math.max(0, (target - cum[seg - 1]) / span)) : 0;
      this.tx[k] = this.kx[from] + f * (this.kx[to] - this.kx[from]);
      this.ty[k] = this.ky[from] + f * (this.ky[to] - this.ky[from]);
    }
  }

  /**
   * Verzerrter Abstand (Dynamic Time Warping mit Band) zwischen Pfad und Idealpfad. Ein Schritt in der Diagonalen
   * zählt doppelt, die Summe wird durch die Länge beider Folgen geteilt: Das Ergebnis ist der mittlere Abstand je
   * Punkt in Tastenabständen.
   */
  private warp(): number {
    const n: number = RESAMPLE_COUNT;
    let previous: number[] = this.rowA;
    let current: number[] = this.rowB;
    for (let j: number = 0; j < n; j++) {
      previous[j] = FAR;
      current[j] = FAR;
    }
    for (let i: number = 0; i < n; i++) {
      const lo: number = Math.max(0, i - WARP_BAND);
      const hi: number = Math.min(n - 1, i + WARP_BAND);
      if (lo > 0) {
        current[lo - 1] = FAR;
      }
      if (hi + 1 < n) {
        current[hi + 1] = FAR;
      }
      for (let j: number = lo; j <= hi; j++) {
        const d: number = SwipeQuery.dist(this.px[i], this.py[i], this.tx[j], this.ty[j]);
        let best: number = FAR;
        if (i === 0 && j === 0) {
          best = 2 * d;
        } else {
          if (i > 0) {
            best = Math.min(best, previous[j] + d);
          }
          if (j > 0) {
            best = Math.min(best, current[j - 1] + d);
          }
          if (i > 0 && j > 0) {
            best = Math.min(best, previous[j - 1] + 2 * d);
          }
        }
        current[j] = best;
      }
      const swap: number[] = previous;
      previous = current;
      current = swap;
    }
    return previous[n - 1] / (2 * n);
  }

  private static dist(ax: number, ay: number, bx: number, by: number): number {
    const dx: number = ax - bx;
    const dy: number = ay - by;
    return Math.sqrt(dx * dx + dy * dy);
  }
}
