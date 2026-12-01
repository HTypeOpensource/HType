import { TRAIL_LENGTH } from './SwipeTrail';

/** So viele Stufen hat die Verjüngung des Schweifs; jede Stufe wird in einem Zug gezeichnet. */
export const TRAIL_STEPS: number = 12;

/** Ein Stück der Spur, das in einem Zug gezeichnet wird: die Punkte first bis last, alle in derselben Stufe. */
export class TrailRun {
  readonly first: number;
  readonly last: number;
  /** 0 ganz hinten (schmal, durchsichtig) bis TRAIL_STEPS - 1 am Finger (breit, deckend). */
  readonly step: number;

  constructor(first: number, last: number, step: number) {
    this.first = first;
    this.last = last;
    this.step = step;
  }
}

/**
 * Stufe der Strecke zwischen Punkt index und Punkt index + 1. toHead enthält für jeden Punkt den Weg bis zum
 * neuesten Punkt (SwipeTrail.distancesToHead); gemessen wird in der Mitte der Strecke.
 */
export function trailStep(toHead: number[], index: number): number {
  const mid: number = (toHead[index] + toHead[Math.min(index + 1, toHead.length - 1)]) / 2;
  const k: number = 1 - Math.min(1, Math.max(0, mid / TRAIL_LENGTH));
  return Math.min(TRAIL_STEPS - 1, Math.floor(k * TRAIL_STEPS));
}

/**
 * Teilt die Spur in Stücke gleicher Stufe. Die Stücke schließen aneinander an (das Ende des einen ist der Anfang des
 * nächsten), jede Strecke liegt in genau einem Stück, und die Stufe wächst vom Ende der Spur zum Finger hin.
 * Weniger als zwei Punkte ergeben keine Stücke.
 */
export function trailRuns(toHead: number[]): TrailRun[] {
  const runs: TrailRun[] = [];
  const count: number = toHead.length;
  if (count < 2) {
    return runs;
  }
  let first: number = 0;
  let step: number = trailStep(toHead, 0);
  for (let i: number = 1; i < count - 1; i++) {
    const next: number = trailStep(toHead, i);
    if (next !== step) {
      runs.push(new TrailRun(first, i, step));
      first = i;
      step = next;
    }
  }
  runs.push(new TrailRun(first, count - 1, step));
  return runs;
}
