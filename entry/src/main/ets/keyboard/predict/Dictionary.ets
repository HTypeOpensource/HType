/** Kennung am Dateianfang: "TDB1". */
const TDB_MAGIC: number[] = [84, 68, 66, 49];
const TDB_VERSION: number = 1;
/** Version 2 hat hinter den Zählungen einen Block mit Dreiwort-Kontexten (Lage im Kopf bei Byte 68). */
const TDB_VERSION_TRI: number = 2;
export const TDB_HEADER_SIZE: number = 72;
const TRI_MAGIC: number[] = [84, 82, 73, 49];
const TRI_BLOCK_HEADER: number = 28;
const TRI_RECORD: number = 16;
const MAX_ENTRIES: number = 4000000;
/** So viele häufigste Einträge werden als Ausweichliste ohne Kontext bereitgehalten. */
const TOP_WORDS: number = 40;

export function readU32(bytes: Uint8Array, offset: number): number {
  return bytes[offset] + bytes[offset + 1] * 256 + bytes[offset + 2] * 65536 + bytes[offset + 3] * 16777216;
}

function readU16(bytes: Uint8Array, offset: number): number {
  return bytes[offset] + bytes[offset + 1] * 256;
}

export function capitalizeFirst(text: string): string {
  return text.charAt(0).toUpperCase() + text.substring(1);
}

/** UTF-8 in eine Zeichenkette umwandeln; undefined bei ungültigen Bytes. */
export function decodeUtf8(bytes: Uint8Array, start: number, end: number): string | undefined {
  let text: string = '';
  let pos: number = start;
  while (pos < end) {
    const b: number = bytes[pos];
    if (b < 0x80) {
      text += String.fromCharCode(b);
      pos += 1;
    } else if (b >= 0xC2 && b < 0xE0 && pos + 1 < end) {
      text += String.fromCharCode((b - 0xC0) * 64 + (bytes[pos + 1] & 0x3F));
      pos += 2;
    } else if (b >= 0xE0 && b < 0xF0 && pos + 2 < end) {
      text += String.fromCharCode((b - 0xE0) * 4096 + (bytes[pos + 1] & 0x3F) * 64 + (bytes[pos + 2] & 0x3F));
      pos += 3;
    } else if (b >= 0xF0 && b < 0xF5 && pos + 3 < end) {
      const cp: number = (b - 0xF0) * 262144 + (bytes[pos + 1] & 0x3F) * 4096 + (bytes[pos + 2] & 0x3F) * 64 +
        (bytes[pos + 3] & 0x3F) - 0x10000;
      text += String.fromCharCode(0xD800 + Math.floor(cp / 1024), 0xDC00 + (cp % 1024));
      pos += 4;
    } else {
      return undefined;
    }
  }
  return text;
}

/** Kopf einer TDB1-Datei: Größen und Lage der Abschnitte. */
export class TdbHeader {
  readonly language: string;
  readonly count: number;
  readonly total: number;
  readonly bigrams: number;
  readonly offWords: number;
  readonly lenWords: number;
  readonly offCase: number;
  readonly offMixed: number;
  readonly lenMixed: number;
  readonly offFreq: number;
  readonly offRowStart: number;
  readonly offRowTotal: number;
  readonly offNext: number;
  readonly offCount: number;
  /** Dreiwort-Kontexte: Zahl der Kontexte (0 ohne Block), Zahl der Folgewörter und Lage der Abschnitte. */
  readonly triContexts: number;
  readonly triPairs: number;
  readonly offTriRecords: number;
  readonly offTriNext: number;
  readonly offTriCount: number;

  private constructor(bytes: Uint8Array) {
    this.language = String.fromCharCode(bytes[64]) + (bytes[65] > 0 ? String.fromCharCode(bytes[65]) : '') +
      (bytes[66] > 0 ? String.fromCharCode(bytes[66]) : '') + (bytes[67] > 0 ? String.fromCharCode(bytes[67]) : '');
    this.count = readU32(bytes, 8);
    this.total = readU32(bytes, 12);
    this.bigrams = readU32(bytes, 16);
    this.offWords = readU32(bytes, 20);
    this.lenWords = readU32(bytes, 24);
    this.offCase = readU32(bytes, 28);
    this.offMixed = readU32(bytes, 32);
    this.lenMixed = readU32(bytes, 36);
    this.offFreq = readU32(bytes, 40);
    this.offRowStart = readU32(bytes, 44);
    this.offRowTotal = readU32(bytes, 48);
    this.offNext = readU32(bytes, 52);
    this.offCount = readU32(bytes, 56);
    const offTri: number = readU16(bytes, 4) === TDB_VERSION_TRI ? readU32(bytes, 68) : 0;
    const hasTri: boolean = offTri > 0 && offTri + TRI_BLOCK_HEADER <= bytes.length &&
      bytes[offTri] === TRI_MAGIC[0] && bytes[offTri + 1] === TRI_MAGIC[1] && bytes[offTri + 2] === TRI_MAGIC[2] &&
      bytes[offTri + 3] === TRI_MAGIC[3];
    this.triContexts = hasTri ? readU32(bytes, offTri + 4) : 0;
    this.triPairs = hasTri ? readU32(bytes, offTri + 8) : 0;
    this.offTriRecords = hasTri ? readU32(bytes, offTri + 12) : 0;
    this.offTriNext = hasTri ? readU32(bytes, offTri + 16) : 0;
    this.offTriCount = hasTri ? readU32(bytes, offTri + 20) : 0;
  }

  /** Liest und prüft den Kopf. undefined heißt: keine brauchbare TDB1-Datei. */
  static read(bytes: Uint8Array): TdbHeader | undefined {
    if (bytes.length < TDB_HEADER_SIZE) {
      return undefined;
    }
    for (let i: number = 0; i < TDB_MAGIC.length; i++) {
      if (bytes[i] !== TDB_MAGIC[i]) {
        return undefined;
      }
    }
    const version: number = readU16(bytes, 4);
    if ((version !== TDB_VERSION && version !== TDB_VERSION_TRI) || readU32(bytes, 60) !== bytes.length) {
      return undefined;
    }
    const header: TdbHeader = new TdbHeader(bytes);
    const length: number = bytes.length;
    const n: number = header.count;
    const m: number = header.bigrams;
    if (n < 1 || n > MAX_ENTRIES || header.total < 1) {
      return undefined;
    }
    const fits: boolean = header.offWords + header.lenWords <= length && header.offCase + n <= length &&
      header.offMixed + header.lenMixed <= length && header.offFreq + 4 * n <= length &&
      header.offRowStart + 4 * (n + 2) <= length && header.offRowTotal + 4 * (n + 1) <= length &&
      header.offNext + 4 * m <= length && header.offCount + 4 * m <= length;
    if (!fits) {
      return undefined;
    }
    // Ein Dreiwort-Block, der nicht in die Datei passt, macht die ganze Datei unbrauchbar (statt falsch zu lesen).
    if (version === TDB_VERSION_TRI && readU32(bytes, 68) > 0) {
      const c: number = header.triContexts;
      const p: number = header.triPairs;
      const triFits: boolean = c > 0 && header.offTriRecords + TRI_RECORD * c <= length &&
        header.offTriNext + 4 * p <= length && header.offTriCount + 4 * p <= length;
      if (!triFits) {
        return undefined;
      }
    }
    return header;
  }
}

/** Halboffener Bereich [lo, hi) von Eintragsnummern. */
export class IndexRange {
  readonly lo: number;
  readonly hi: number;

  constructor(lo: number, hi: number) {
    this.lo = lo;
    this.hi = hi;
  }

  isEmpty(): boolean {
    return this.hi <= this.lo;
  }
}

/** Index des häufigeren Eintrags; -1 steht für „keiner“, bei Gleichstand gewinnt der kleinere Index. */
export function betterIndex(freq: Uint32Array, a: number, b: number): number {
  if (a < 0) {
    return b;
  }
  if (b < 0) {
    return a;
  }
  if (freq[a] > freq[b]) {
    return a;
  }
  if (freq[b] > freq[a]) {
    return b;
  }
  return a < b ? a : b;
}

/**
 * Das Wörterbuch einer Sprache. Die Einträge sind nach kleingeschriebenem Schlüssel sortiert (gleiche
 * Schlüssel stehen nebeneinander: „morgen“ und „Morgen“ sind zwei Einträge). Zu jedem Eintrag gibt es die
 * Häufigkeit; ein Segmentbaum liefert die häufigsten Einträge eines Präfix-Bereichs ohne den ganzen Bereich
 * zu durchlaufen. Folgewörter liegen als Zeilen (CSR) in der Datei und werden bei Bedarf gelesen.
 */
export class Dictionary {
  readonly language: string;
  readonly size: number;
  readonly total: number;
  /** Die häufigsten Einträge insgesamt, häufigster zuerst. */
  readonly top: number[];

  private readonly bytes: Uint8Array;
  private readonly header: TdbHeader;
  private readonly keys: string[];
  private readonly kinds: Uint8Array;
  private readonly mixed: Map<number, string>;
  private readonly freq: Uint32Array;
  private readonly tree: Int32Array;
  private readonly leaves: number;

  constructor(bytes: Uint8Array, header: TdbHeader, keys: string[], kinds: Uint8Array, mixed: Map<number, string>,
    freq: Uint32Array, tree: Int32Array, leaves: number) {
    this.bytes = bytes;
    this.header = header;
    this.language = header.language;
    this.size = header.count;
    this.total = header.total;
    this.keys = keys;
    this.kinds = kinds;
    this.mixed = mixed;
    this.freq = freq;
    this.tree = tree;
    this.leaves = leaves;
    const top: number[] = [];
    this.topInRange(0, this.size, TOP_WORDS, top);
    this.top = top;
  }

  /** Schreibweise des Eintrags, wie sie im Wörterbuch steht. */
  form(index: number): string {
    const key: string = this.keys[index];
    const kind: number = this.kinds[index];
    if (kind === 0) {
      return key;
    }
    if (kind === 1) {
      return capitalizeFirst(key);
    }
    if (kind === 2) {
      return key.toUpperCase();
    }
    return this.mixed.get(index) ?? key;
  }

  keyOf(index: number): string {
    return this.keys[index];
  }

  frequency(index: number): number {
    return this.freq[index];
  }

  /** Wahrscheinlichkeit des Eintrags ohne Kontext. */
  probability(index: number): number {
    return this.freq[index] / this.total;
  }

  /** Erster Eintrag mit Schlüssel >= key (Anzahl der Einträge, wenn es keinen gibt). */
  lowerBound(key: string): number {
    let lo: number = 0;
    let hi: number = this.size;
    while (lo < hi) {
      const mid: number = Math.floor((lo + hi) / 2);
      if (this.keys[mid] < key) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /** Erster Eintrag mit genau diesem Schlüssel, sonst -1. */
  findKey(key: string): number {
    const i: number = this.lowerBound(key);
    return i < this.size && this.keys[i] === key ? i : -1;
  }

  /** Alle Einträge, deren Schlüssel mit prefix beginnt. */
  prefixRange(prefix: string): IndexRange {
    return new IndexRange(this.lowerBound(prefix), this.lowerBound(prefix + '\uFFFF'));
  }

  /** Die k häufigsten Einträge im Bereich [lo, hi), häufigster zuerst, werden an out angehängt. */
  topInRange(lo: number, hi: number, k: number, out: number[]): void {
    if (hi <= lo || k <= 0) {
      return;
    }
    const los: number[] = [lo];
    const his: number[] = [hi];
    const bests: number[] = [this.argmax(lo, hi)];
    let taken: number = 0;
    while (taken < k && los.length > 0) {
      let pick: number = 0;
      for (let i: number = 1; i < los.length; i++) {
        if (betterIndex(this.freq, bests[pick], bests[i]) === bests[i] && bests[i] !== bests[pick]) {
          pick = i;
        }
      }
      const best: number = bests[pick];
      const rangeLo: number = los[pick];
      const rangeHi: number = his[pick];
      los.splice(pick, 1);
      his.splice(pick, 1);
      bests.splice(pick, 1);
      out.push(best);
      taken++;
      if (best > rangeLo) {
        los.push(rangeLo);
        his.push(best);
        bests.push(this.argmax(rangeLo, best));
      }
      if (best + 1 < rangeHi) {
        los.push(best + 1);
        his.push(rangeHi);
        bests.push(this.argmax(best + 1, rangeHi));
      }
    }
  }

  // --- Folgewörter -------------------------------------------------------------------------

  /** Nummer der Zeile für den Satzanfang. */
  startRow(): number {
    return this.size;
  }

  rowBegin(owner: number): number {
    return Math.min(this.header.bigrams, readU32(this.bytes, this.header.offRowStart + 4 * owner));
  }

  rowEnd(owner: number): number {
    return Math.min(this.header.bigrams, readU32(this.bytes, this.header.offRowStart + 4 * (owner + 1)));
  }

  /** Wie oft der Vorgänger insgesamt von einem Wort gefolgt wurde. */
  rowTotal(owner: number): number {
    return Math.max(1, readU32(this.bytes, this.header.offRowTotal + 4 * owner));
  }

  /** Eintrag des Folgeworts an Position pos, -1 bei einer beschädigten Datei. */
  nextAt(pos: number): number {
    const value: number = readU32(this.bytes, this.header.offNext + 4 * pos);
    return value < this.size ? value : -1;
  }

  countAt(pos: number): number {
    return readU32(this.bytes, this.header.offCount + 4 * pos);
  }

  // --- Dreiwort-Kontexte -------------------------------------------------------------------

  /** Gibt es Dreiwort-Kontexte in dieser Datei? */
  hasTrigrams(): boolean {
    return this.header.triContexts > 0;
  }

  /**
   * Nummer des Kontexts (vorletztes Wort a, letztes Wort b), -1 wenn es ihn nicht gibt. a und b sind Eintragsnummern
   * des ersten Eintrags ihres Schlüssels; für den Satzanfang als vorletztes Wort steht startRow().
   */
  triFind(a: number, b: number): number {
    let lo: number = 0;
    let hi: number = this.header.triContexts;
    const base: number = this.header.offTriRecords;
    while (lo < hi) {
      const mid: number = Math.floor((lo + hi) / 2);
      const at: number = base + TRI_RECORD * mid;
      const ma: number = readU32(this.bytes, at);
      if (ma < a || (ma === a && readU32(this.bytes, at + 4) < b)) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo >= this.header.triContexts) {
      return -1;
    }
    const at: number = base + TRI_RECORD * lo;
    return readU32(this.bytes, at) === a && readU32(this.bytes, at + 4) === b ? lo : -1;
  }

  triBegin(context: number): number {
    return Math.min(this.header.triPairs, readU32(this.bytes, this.header.offTriRecords + TRI_RECORD * context + 8));
  }

  triEnd(context: number): number {
    if (context + 1 >= this.header.triContexts) {
      return this.header.triPairs;
    }
    return Math.min(this.header.triPairs,
      readU32(this.bytes, this.header.offTriRecords + TRI_RECORD * (context + 1) + 8));
  }

  /** Wie oft der Kontext insgesamt von einem Wort gefolgt wurde. */
  triTotal(context: number): number {
    return Math.max(1, readU32(this.bytes, this.header.offTriRecords + TRI_RECORD * context + 12));
  }

  triNextAt(pos: number): number {
    const value: number = readU32(this.bytes, this.header.offTriNext + 4 * pos);
    return value < this.size ? value : -1;
  }

  triCountAt(pos: number): number {
    return readU32(this.bytes, this.header.offTriCount + 4 * pos);
  }

  private argmax(lo: number, hi: number): number {
    let l: number = lo + this.leaves;
    let r: number = hi + this.leaves;
    let best: number = -1;
    while (l < r) {
      if (l % 2 === 1) {
        best = betterIndex(this.freq, best, this.tree[l]);
        l++;
      }
      if (r % 2 === 1) {
        r--;
        best = betterIndex(this.freq, best, this.tree[r]);
      }
      l = Math.floor(l / 2);
      r = Math.floor(r / 2);
    }
    return best;
  }
}
