import { betterIndex, decodeUtf8, Dictionary, TdbHeader, readU32 } from './Dictionary';
import { Safe } from '../guard/Safe';

/** So viele Einträge je Arbeitsschritt, damit die Oberfläche beim Laden nicht stockt. */
const CHUNK: number = 1500;

const PHASE_WORDS: number = 0;
const PHASE_FREQ: number = 1;
const PHASE_TREE: number = 2;

/**
 * Baut ein Dictionary aus den Bytes einer TDB1-Datei in kleinen Schritten auf. Jeder Schritt läuft in einem
 * eigenen Timer-Aufruf, dazwischen kann die Oberfläche Berührungen verarbeiten. Fertig oder gescheitert
 * wird über onDone gemeldet (undefined bei einer beschädigten Datei).
 */
export class DictionaryLoader {
  private readonly bytes: Uint8Array;
  private readonly header: TdbHeader;
  private readonly onDone: (dictionary: Dictionary | undefined) => void;
  private readonly keys: string[] = [];
  private readonly freq: Uint32Array;
  private readonly tree: Int32Array;
  private readonly leaves: number;
  private phase: number = PHASE_WORDS;
  private failed: boolean = false;
  private cursor: number;
  private wordStart: number;

  constructor(bytes: Uint8Array, header: TdbHeader, onDone: (dictionary: Dictionary | undefined) => void) {
    this.bytes = bytes;
    this.header = header;
    this.onDone = onDone;
    this.freq = new Uint32Array(header.count);
    let leaves: number = 1;
    while (leaves < header.count) {
      leaves *= 2;
    }
    this.leaves = leaves;
    this.tree = new Int32Array(2 * leaves).fill(-1);
    this.cursor = header.offWords;
    this.wordStart = header.offWords;
  }

  start(): void {
    this.schedule();
  }

  private schedule(): void {
    Safe.later('Wörterbuch laden', (): void => {
      this.step();
    }, 0);
  }

  private step(): void {
    if (this.failed) {
      return;
    }
    let done: boolean = false;
    if (this.phase === PHASE_WORDS) {
      done = this.stepWords();
    } else if (this.phase === PHASE_FREQ) {
      done = this.stepFreq();
    } else if (this.phase === PHASE_TREE) {
      done = this.stepTree();
    } else {
      this.finish();
      return;
    }
    if (this.failed) {
      return;
    }
    if (done) {
      this.phase++;
      this.cursor = 0;
    }
    this.schedule();
  }

  private fail(): void {
    this.failed = true;
    this.onDone(undefined);
  }

  /** Schlüssel lesen: UTF-8-Wörter, durch Zeilenumbruch getrennt. */
  private stepWords(): boolean {
    const end: number = this.header.offWords + this.header.lenWords;
    const bytes: Uint8Array = this.bytes;
    let produced: number = 0;
    let pos: number = this.cursor;
    while (pos < end && produced < CHUNK) {
      if (bytes[pos] === 10) {
        const word: string | undefined = decodeUtf8(bytes, this.wordStart, pos);
        if (word === undefined) {
          this.fail();
          return false;
        }
        this.keys.push(word);
        produced++;
        this.wordStart = pos + 1;
      }
      pos++;
    }
    this.cursor = pos;
    if (pos < end) {
      return false;
    }
    if (this.wordStart !== end || this.keys.length !== this.header.count) {
      this.fail();
      return false;
    }
    return true;
  }

  private stepFreq(): boolean {
    const n: number = this.header.count;
    const stop: number = Math.min(n, this.cursor + CHUNK);
    for (let i: number = this.cursor; i < stop; i++) {
      this.freq[i] = readU32(this.bytes, this.header.offFreq + 4 * i);
      this.tree[this.leaves + i] = i;
    }
    this.cursor = stop;
    return stop >= n;
  }

  /** Innere Knoten des Segmentbaums von unten nach oben. */
  private stepTree(): boolean {
    if (this.cursor === 0) {
      this.cursor = this.leaves - 1;
    }
    const stop: number = Math.max(0, this.cursor - CHUNK);
    for (let node: number = this.cursor; node > stop; node--) {
      this.tree[node] = betterIndex(this.freq, this.tree[2 * node], this.tree[2 * node + 1]);
    }
    this.cursor = stop;
    return stop <= 0;
  }

  private finish(): void {
    const header: TdbHeader = this.header;
    const kinds: Uint8Array = this.bytes.slice(header.offCase, header.offCase + header.count);
    const mixed: Map<number, string> = new Map<number, string>();
    if (header.lenMixed > 0) {
      const text: string | undefined = decodeUtf8(this.bytes, header.offMixed, header.offMixed + header.lenMixed);
      if (text === undefined) {
        this.fail();
        return;
      }
      const lines: string[] = text.split('\n');
      for (let i: number = 0; i < lines.length; i++) {
        const tab: number = lines[i].indexOf('\t');
        if (tab > 0) {
          mixed.set(Number.parseInt(lines[i].substring(0, tab), 10), lines[i].substring(tab + 1));
        }
      }
    }
    this.onDone(new Dictionary(this.bytes, header, this.keys, kinds, mixed, this.freq, this.tree, this.leaves));
  }
}
