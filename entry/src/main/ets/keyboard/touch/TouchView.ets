import { Board, PlacedKey } from '../layout/Board';
import { KeyProbability, TouchModel } from './TouchModel';
import { TouchPoint, TouchTrail } from './TouchTrail';

/** So viele der wahrscheinlichsten Tasten zeigt das Overlay. */
const TAG_COUNT: number = 3;
/** Tasten unter 0,1 % bleiben weg, damit nicht drei Marken mit „0,0 %“ erscheinen. */
const MIN_SHARE: number = 0.001;

/** Ein Berührungspunkt der Anzeige (Koordinaten der Tastenfläche in vp). */
export class TouchDot {
  readonly x: number;
  readonly y: number;
  /** Der zuletzt getippte Punkt. */
  readonly newest: boolean;

  constructor(x: number, y: number, newest: boolean) {
    this.x = x;
    this.y = y;
    this.newest = newest;
  }
}

/** Markierung einer der wahrscheinlichsten Tasten mit ihrem Prozentwert. */
export class KeyTag {
  readonly id: string;
  readonly x: number;
  readonly y: number;
  readonly w: number;
  readonly h: number;
  readonly percent: string;
  /** 0 für die wahrscheinlichste Taste. */
  readonly rank: number;

  constructor(id: string, key: PlacedKey, percent: string, rank: number) {
    this.id = id;
    this.x = key.x;
    this.y = key.y;
    this.w = key.w;
    this.h = key.h;
    this.percent = percent;
    this.rank = rank;
  }
}

/** Was das Entwickler-Overlay zeigt: die Punkte des Wortes und die wahrscheinlichsten Tasten des letzten Tippens. */
export class TouchView {
  readonly dots: TouchDot[];
  readonly tags: KeyTag[];

  constructor(dots: TouchDot[], tags: KeyTag[]) {
    this.dots = dots;
    this.tags = tags;
  }
}

/**
 * Die Zeilen unter dem Tippmodell-Overlay: die wahrscheinlichsten Wörter mit ihrem Anteil unter den Kandidaten,
 * und die wahrscheinlichsten Tasten für die zuletzt getippte Berührung unter Einbezug des Sprachmodells.
 */
export class TouchReport {
  readonly words: string;
  readonly letters: string;

  constructor(words: string, letters: string) {
    this.words = words;
    this.letters = letters;
  }
}

/** Anteil (0 bis 1) als Prozent im deutschen Format: ab 10 % ganz, darunter mit einer Nachkommastelle. */
export function formatPercent(share: number): string {
  const percent: number = share * 100;
  if (percent >= 9.95) {
    return `${Math.round(percent)} %`;
  }
  return `${percent.toFixed(1).replace('.', ',')} %`;
}

/** Baut die Anzeige für den Berührungspunkt point, der gerade getippt wurde. */
export function buildTouchView(model: TouchModel, trail: TouchTrail, board: Board, point: TouchPoint): TouchView {
  const dots: TouchDot[] = [];
  const earlier: TouchPoint[] = trail.points(board);
  let included: boolean = false;
  for (let i: number = 0; i < earlier.length; i++) {
    const same: boolean = earlier[i] === point;
    included = included || same;
    dots.push(new TouchDot(earlier[i].x, earlier[i].y, same));
  }
  if (!included) {
    // Tasten ohne Zeichen (Leertaste, Umschalter) stehen nicht in der Spur und zeigen nur ihren eigenen Punkt.
    dots.push(new TouchDot(point.x, point.y, true));
  }
  const tags: KeyTag[] = [];
  const best: KeyProbability[] = model.top(point.x, point.y, TAG_COUNT);
  for (let i: number = 0; i < best.length; i++) {
    if (best[i].probability < MIN_SHARE) {
      continue;
    }
    tags.push(new KeyTag(`${i}:${best[i].key.model.id}`, best[i].key, formatPercent(best[i].probability), i));
  }
  return new TouchView(dots, tags);
}
