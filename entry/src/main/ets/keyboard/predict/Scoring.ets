import { Dictionary } from './Dictionary';
import { PersonalDictionary } from './PersonalDictionary';
import { ContextKind, SENTENCE_KEY, WordContext } from './WordContext';

/** Gewicht der Folgewort-Wahrscheinlichkeit gegenüber der Häufigkeit des Wortes allein (nur ein Vorgänger bekannt). */
export const BIGRAM_WEIGHT: number = 0.65;
/**
 * Ab dieser Belegmenge (in Zählungen des Wörterbuchs) verlässt man sich zur Hälfte auf die zwei letzten Wörter: Bei
 * vielen Belegen (Summe der Folgewörter des Wortpaares) zählt fast nur das Wortpaar, bei wenigen vor allem das letzte Wort.
 * So verdrängt „habe ich“ (Frage) nicht „ich habe …“, wo das Wortpaar eindeutig ist.
 */
export const TRIGRAM_PRIOR: number = 3000;
/** So viel der Wahrscheinlichkeit gehört höchstens dem Dreiwort-Kontext; der Rest bleibt bei letztem Wort und Häufigkeit. */
export const TRIGRAM_MAX: number = 0.9;
/** Gewicht der persönlichen Häufigkeit eines Wortes. */
const PERSONAL_WEIGHT: number = 0.5;
/** Gewicht der persönlichen Wortpaare. */
const PERSONAL_PAIR_WEIGHT: number = 0.5;

/**
 * Die Folgewörter des Vorgängers (oder des Satzanfangs) und, wenn das Wörterbuch Dreiwort-Kontexte hat, der zwei
 * letzten Wörter. Daraus ergibt sich zu jedem Eintrag die Wahrscheinlichkeit
 * λ · P3(Wort) + (1 − λ) · (0,65 · P(Wort | letztes Wort) + 0,35 · P(Wort)), λ = 0,9 · N / (N + TRIGRAM_PRIOR), N = Belegmenge
 * der zwei letzten Wörter. Ohne Dreiwort-Kontext 0,65 · P(Wort | Vorgänger) + 0,35 · P(Wort); ohne bekannten Vorgänger
 * zählt nur die Häufigkeit des Wortes. Die Dreiwort-Zeilen sind auf die häufigsten Folgewörter gekürzt: Ein Wort, das nicht
 * darin steht, ist höchstens so wahrscheinlich wie das seltenste gespeicherte (und sonst nach dem Rest der Zeile verteilt).
 */
export class ContextRow {
  /** Summe aller Zählungen der Zeile des letzten Wortes, 0 wenn es keine Zeile gibt. */
  readonly total: number;
  /** Gewicht aller Kontext-Zeilen zusammen; der Rest (1 − weight) gehört der Häufigkeit des Wortes. */
  readonly weight: number;
  /** Einträge der Zeilen (zuerst die des Dreiwort-Kontexts, dann die des letzten Wortes), ohne Doppelte. */
  readonly members: number[] = [];

  private readonly counts: Map<number, number> = new Map<number, number>();
  private readonly triCounts: Map<number, number> = new Map<number, number>();
  private triTotal: number = 0;
  private triFloor: number = 0;
  private triResidual: number = 0;
  private lowRest: number = 1;
  private readonly dict: Dictionary;
  private readonly bigramBase: number;
  private readonly weightBi: number;
  private readonly weightTri: number;

  constructor(dict: Dictionary, ctx: WordContext) {
    this.dict = dict;
    let owner: number = -1;
    if (ctx.kind === ContextKind.SENTENCE_START) {
      owner = dict.startRow();
    } else if (ctx.kind === ContextKind.WORD) {
      owner = dict.findKey(ctx.prev);
    }
    const seen: Set<number> = new Set<number>();
    if (ctx.kind === ContextKind.WORD && owner >= 0 && ctx.prev2.length > 0 && dict.hasTrigrams()) {
      const first: number = ctx.prev2 === SENTENCE_KEY ? dict.startRow() : dict.findKey(ctx.prev2);
      const record: number = first >= 0 ? dict.triFind(first, owner) : -1;
      if (record >= 0) {
        const begin: number = dict.triBegin(record);
        const end: number = dict.triEnd(record);
        if (end > begin) {
          this.triTotal = dict.triTotal(record);
          for (let pos: number = begin; pos < end; pos++) {
            const index: number = dict.triNextAt(pos);
            if (index >= 0) {
              this.triCounts.set(index, dict.triCountAt(pos));
              if (!seen.has(index)) {
                seen.add(index);
                this.members.push(index);
              }
            }
          }
        }
      }
    }
    let total: number = 0;
    if (owner >= 0) {
      const begin: number = dict.rowBegin(owner);
      const end: number = dict.rowEnd(owner);
      if (end > begin) {
        total = dict.rowTotal(owner);
        for (let pos: number = begin; pos < end; pos++) {
          const index: number = dict.nextAt(pos);
          if (index >= 0) {
            if (!seen.has(index)) {
              seen.add(index);
              this.members.push(index);
            }
            this.counts.set(index, dict.countAt(pos));
          }
        }
      }
    }
    this.total = total;
    const bigram: number = total > 0 ? BIGRAM_WEIGHT : 0;
    this.bigramBase = bigram;
    if (this.triTotal > 0) {
      this.weightTri = TRIGRAM_MAX * this.triTotal / (this.triTotal + TRIGRAM_PRIOR);
      this.weightBi = (1 - this.weightTri) * bigram;
      let listed: number = 0;
      let low: number = 0;
      let floor: number = 1;
      const triTotal: number = this.triTotal;
      const counts: Map<number, number> = this.counts;
      this.triCounts.forEach((count: number, index: number): void => {
        const share: number = count / triTotal;
        listed += share;
        floor = Math.min(floor, share);
        low += bigram * (total > 0 ? (counts.get(index) ?? 0) / total : 0) + (1 - bigram) * dict.probability(index);
      });
      this.triFloor = floor;
      this.triResidual = Math.max(0, 1 - listed);
      this.lowRest = Math.max(0.05, 1 - low);
    } else {
      this.weightTri = 0;
      this.weightBi = bigram;
    }
    this.weight = this.weightTri + this.weightBi;
  }

  /** Anteil des Eintrags an den Folgewörtern des Vorgängers (0, wenn es keine Zeile gibt). */
  bigramShare(index: number): number {
    return this.total > 0 ? (this.counts.get(index) ?? 0) / this.total : 0;
  }

  /** Anteil des Eintrags an den Folgewörtern der zwei letzten Wörter (0, wenn es keinen Dreiwort-Kontext gibt). */
  trigramShare(index: number): number {
    return this.triTotal > 0 ? (this.triCounts.get(index) ?? 0) / this.triTotal : 0;
  }

  /** Gibt es einen Dreiwort-Kontext? */
  hasTrigramContext(): boolean {
    return this.triTotal > 0;
  }

  /** Der Teil der Wahrscheinlichkeit, der aus dem Kontext kommt (ohne den Anteil der Häufigkeit des Wortes). */
  mass(index: number): number {
    if (this.triTotal <= 0) {
      return this.weightBi * this.bigramShare(index);
    }
    const listed: number | undefined = this.triCounts.get(index);
    let tri: number;
    if (listed !== undefined) {
      tri = listed / this.triTotal;
    } else {
      const low: number = this.bigramBase * this.bigramShare(index) + (1 - this.bigramBase) * this.dict.probability(index);
      tri = Math.min(this.triFloor, this.triResidual * low / this.lowRest);
    }
    return this.weightTri * tri + this.weightBi * this.bigramShare(index);
  }

  /** Wahrscheinlichkeit eines Eintrags im Wörterbuch (eine Schreibweise). */
  probability(dict: Dictionary, index: number): number {
    return this.mass(index) + (1 - this.weight) * dict.probability(index);
  }
}

/** Beitrag des persönlichen Wörterbuchs zur Bewertung eines Wortes (Schlüssel in Kleinschreibung). */
export function personalShare(personal: PersonalDictionary, ctx: WordContext, key: string): number {
  return PERSONAL_WEIGHT * personal.probability(key) + PERSONAL_PAIR_WEIGHT * personal.pairProbability(ctx.prevKey, key);
}
