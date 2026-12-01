import { Dictionary } from './Dictionary';

/**
 * Das sortierte Wörterbuch wird wie ein Baum abgelaufen: Einträge, die an Stelle depth dasselbe Zeichen haben,
 * stehen nebeneinander. Gibt den ersten Index nach j zurück, dessen Zeichen an Stelle depth nicht c ist (oder hi).
 * Voraussetzung: Die Einträge in [j, hi) sind länger als depth und haben alle denselben Anfang bis depth.
 */
export function groupEnd(dict: Dictionary, j: number, hi: number, depth: number, c: number): number {
  let lo: number = j + 1;
  let top: number = hi;
  while (lo < top) {
    const mid: number = Math.floor((lo + top) / 2);
    if (dict.keyOf(mid).charCodeAt(depth) === c) {
      lo = mid + 1;
    } else {
      top = mid;
    }
  }
  return lo;
}

/** Überspringt die Einträge ab lo, deren Schlüssel höchstens depth Zeichen hat (das Wort endet vor Stelle depth). */
export function skipEnded(dict: Dictionary, lo: number, hi: number, depth: number): number {
  let j: number = lo;
  while (j < hi && dict.keyOf(j).length <= depth) {
    j++;
  }
  return j;
}
