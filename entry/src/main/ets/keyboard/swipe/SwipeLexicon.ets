import { Dictionary } from '../predict/Dictionary';
import { foldInto, LETTER_COUNT } from './LetterFold';
import { MIN_KEYS } from './SwipeGate';

/** Anzahl der Fächer: ein Fach je Paar aus erstem und letztem Buchstaben. */
export const BUCKET_COUNT: number = LETTER_COUNT * LETTER_COUNT;
/** So viele Einträge des Wörterbuchs verarbeitet ein Arbeitsschritt beim Aufbau, damit die Oberfläche nicht stockt. */
export const LEXICON_CHUNK: number = 3000;
const EMPTY: Int32Array = new Int32Array(0);
const INITIAL_POOL_FACTOR: number = 8;

/**
 * Der Wisch-Index eines Wörterbuchs. Jedes wischbare Wort (mindestens drei verschiedene Tasten nacheinander,
 * nur Buchstaben) bekommt seine Tastenfolge, in der Umlaute auf ihren Grundbuchstaben fallen und doppelte
 * Buchstaben zusammengefasst sind. Die Wörter liegen in Fächern nach erstem und letztem Buchstaben: Wer von „h“
 * nach „e“ wischt, muss nur diese Fächer (und die der Nachbartasten) durchsehen.
 *
 * Der Index wird in kleinen Schritten gebaut (step), damit das Laden die Oberfläche nicht blockiert. Schreibvarianten
 * eines Schlüssels („Morgen“, „morgen“) stehen im Wörterbuch nebeneinander und kommen nur einmal in den Index; der
 * erste Eintrag der Gruppe steht für sie alle.
 */
export class SwipeLexicon {
  readonly dict: Dictionary;
  /** Anzahl der Wörter im Index. */
  count: number = 0;

  private pool: Uint8Array;
  private used: number = 0;
  private readonly entries: Int32Array;
  private readonly starts: Int32Array;
  private lists: number[][] = [];
  private frozen: Int32Array[] = [];
  private cursor: number = 0;
  private done: boolean = false;
  private lastKey: string = '';

  constructor(dict: Dictionary) {
    this.dict = dict;
    this.pool = new Uint8Array(Math.max(1024, dict.size * INITIAL_POOL_FACTOR));
    this.entries = new Int32Array(dict.size);
    this.starts = new Int32Array(dict.size + 1);
    for (let i: number = 0; i < BUCKET_COUNT; i++) {
      this.lists.push([]);
    }
  }

  isReady(): boolean {
    return this.done;
  }

  /** Verarbeitet den nächsten Abschnitt des Wörterbuchs; wahr, wenn der Index fertig ist. */
  step(): boolean {
    if (this.done) {
      return true;
    }
    const size: number = this.dict.size;
    const stop: number = Math.min(size, this.cursor + LEXICON_CHUNK);
    for (let index: number = this.cursor; index < stop; index++) {
      this.add(index);
    }
    this.cursor = stop;
    if (stop >= size) {
      this.finish();
    }
    return this.done;
  }

  /** Baut den ganzen Index auf einmal (für Tests und Werkzeuge; in der Tastatur läuft step in Abschnitten). */
  buildAll(): void {
    while (!this.step()) {
      // weiter bis fertig
    }
  }

  /** Einträge (Nummern im Index) mit dieser ersten und letzten Taste. */
  bucket(first: number, last: number): Int32Array {
    if (!this.done || first < 0 || last < 0 || first >= LETTER_COUNT || last >= LETTER_COUNT) {
      return EMPTY;
    }
    return this.frozen[first * LETTER_COUNT + last];
  }

  /** Nummer des Eintrags im Wörterbuch (der erste der Schreibvarianten) zu einer Nummer im Index. */
  entryOf(id: number): number {
    return this.entries[id];
  }

  /** Stelle in letters(), an der die Tastenfolge des Wortes beginnt. */
  offsetOf(id: number): number {
    return this.starts[id];
  }

  /** Anzahl der Tasten des Wortes. */
  lengthOf(id: number): number {
    return this.starts[id + 1] - this.starts[id];
  }

  /** Alle Tastenfolgen hintereinander (Codes 0 bis 25). */
  letters(): Uint8Array {
    return this.pool;
  }

  private add(index: number): void {
    const key: string = this.dict.keyOf(index);
    if (key === this.lastKey) {
      return;
    }
    this.lastKey = key;
    this.ensurePool(key.length);
    const at: number = this.used;
    const n: number = foldInto(key, this.pool, at);
    if (n < MIN_KEYS) {
      return;
    }
    const id: number = this.count;
    this.entries[id] = index;
    this.starts[id] = at;
    this.used = at + n;
    this.starts[id + 1] = this.used;
    this.count = id + 1;
    this.lists[this.pool[at] * LETTER_COUNT + this.pool[at + n - 1]].push(id);
  }

  private ensurePool(extra: number): void {
    if (this.used + extra <= this.pool.length) {
      return;
    }
    const grown: Uint8Array = new Uint8Array(Math.max(this.pool.length * 2, this.used + extra));
    for (let i: number = 0; i < this.used; i++) {
      grown[i] = this.pool[i];
    }
    this.pool = grown;
  }

  private finish(): void {
    for (let i: number = 0; i < BUCKET_COUNT; i++) {
      const list: number[] = this.lists[i];
      const fixed: Int32Array = new Int32Array(list.length);
      for (let k: number = 0; k < list.length; k++) {
        fixed[k] = list[k];
      }
      this.frozen.push(fixed);
    }
    this.lists = [];
    this.done = true;
  }
}
