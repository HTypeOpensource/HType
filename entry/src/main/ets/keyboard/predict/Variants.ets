import { Dictionary, IndexRange } from './Dictionary';

/**
 * Alle Einträge mit genau diesem Schlüssel. „Haus“ und „haus“ sind zwei Einträge mit demselben Schlüssel
 * „haus“ und stehen im Wörterbuch nebeneinander.
 */
export function variantRange(dict: Dictionary, key: string): IndexRange {
  const lo: number = dict.lowerBound(key);
  let hi: number = lo;
  while (hi < dict.size && dict.keyOf(hi) === key) {
    hi++;
  }
  return new IndexRange(lo, hi);
}
