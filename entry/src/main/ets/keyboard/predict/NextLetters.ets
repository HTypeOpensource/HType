import { EVIDENCE_CODES, PositionEvidence } from '../touch/TouchEvidence';
import { Dictionary, IndexRange } from './Dictionary';
import { groupEnd, skipEnded } from './KeyGroups';
import { ContextRow } from './Scoring';

/** Glättung: Auch ein Buchstabe, den das Sprachmodell nicht erwartet (Eigenname, Tippfehler), behält eine kleine Chance. */
const PRIOR_SMOOTHING: number = 0.002;

/** Ein Buchstabe mit seinem Anteil an der Wahrscheinlichkeit. */
export class LetterShare {
  readonly code: number;
  readonly share: number;

  constructor(code: number, share: number) {
    this.code = code;
    this.share = share;
  }

  get letter(): string {
    return String.fromCharCode(this.code);
  }
}

/**
 * Vorhersage des nächsten Buchstabens: Welche Buchstaben folgen auf den bisherigen Wortanfang, und wie
 * wahrscheinlich sind sie? Grundlage ist das Wörterbuch (Häufigkeit der Wörter, dazu bei bekanntem Vorgängerwort
 * die Folgewörter), genau so gewichtet wie bei den Vorschlägen. Das persönliche Wörterbuch fließt hier nicht ein.
 */
export class NextLetters {
  /**
   * Anteil jedes Buchstabens als nächstes Zeichen nach prefixKey, größter zuerst, zusammen 1. Das Wortende
   * zählt nicht mit. Leer, wenn kein Wort so beginnt.
   */
  static distribution(dict: Dictionary, row: ContextRow, prefixKey: string): LetterShare[] {
    const mass: Map<number, number> = NextLetters.mass(dict, row, prefixKey);
    const out: LetterShare[] = [];
    let total: number = 0;
    mass.forEach((value: number): void => {
      total += value;
    });
    if (total <= 0) {
      return out;
    }
    mass.forEach((value: number, code: number): void => {
      out.push(new LetterShare(code, value / total));
    });
    out.sort((a: LetterShare, b: LetterShare): number => b.share - a.share);
    return out;
  }

  /**
   * Wahrscheinlichkeitsmasse jedes Buchstabens als nächstes Zeichen nach prefixKey (nicht auf 1 gerechnet, damit
   * sich weitere Quellen wie das persönliche Wörterbuch dazurechnen lassen). Leer, wenn kein Wort so beginnt.
   */
  static mass(dict: Dictionary, row: ContextRow, prefixKey: string): Map<number, number> {
    const depth: number = prefixKey.length;
    const range: IndexRange = depth > 0 ? dict.prefixRange(prefixKey) : new IndexRange(0, dict.size);
    const mass: Map<number, number> = new Map<number, number>();
    if (range.isEmpty()) {
      return mass;
    }
    const unigram: number = 1 - row.weight;
    let j: number = skipEnded(dict, range.lo, range.hi, depth);
    while (j < range.hi) {
      const c: number = dict.keyOf(j).charCodeAt(depth);
      const end: number = groupEnd(dict, j, range.hi, depth, c);
      let sum: number = 0;
      for (let k: number = j; k < end; k++) {
        sum += dict.frequency(k);
      }
      mass.set(c, unigram * sum / dict.total);
      j = end;
    }
    if (row.weight > 0) {
      for (let i: number = 0; i < row.members.length; i++) {
        const index: number = row.members[i];
        if (index >= range.lo && index < range.hi && dict.keyOf(index).length > depth) {
          const c: number = dict.keyOf(index).charCodeAt(depth);
          mass.set(c, (mass.get(c) ?? 0) + row.mass(index));
        }
      }
    }
    return mass;
  }

  /**
   * Welche Taste war gemeint, wenn man Berührung und Wortanfang zusammen betrachtet? Der Anteil jeder Taste
   * laut Berührung wird mit der Wahrscheinlichkeit multipliziert, mit der das Wort an dieser Stelle diesen
   * Buchstaben erwartet (before ist der Anfang vor dem Buchstaben). Kennt das Wörterbuch keinen Wortanfang
   * before, zählt allein die Berührung. Größter Anteil zuerst, zusammen 1.
   */
  static posterior(dict: Dictionary, row: ContextRow, before: string, position: PositionEvidence): LetterShare[] {
    const prior: LetterShare[] = NextLetters.distribution(dict, row, before);
    const expected: Map<number, number> = new Map<number, number>();
    for (let i: number = 0; i < prior.length; i++) {
      expected.set(prior[i].code, prior[i].share);
    }
    const informed: boolean = prior.length > 0;
    const weights: LetterShare[] = [];
    let total: number = 0;
    for (let c: number = 0; c < EVIDENCE_CODES; c++) {
      const touch: number = position.shareOf(c);
      if (touch <= 0) {
        continue;
      }
      const weight: number = touch * (informed ? (expected.get(c) ?? 0) + PRIOR_SMOOTHING : 1);
      weights.push(new LetterShare(c, weight));
      total += weight;
    }
    const out: LetterShare[] = [];
    for (let i: number = 0; i < weights.length; i++) {
      out.push(new LetterShare(weights[i].code, weights[i].share / total));
    }
    out.sort((a: LetterShare, b: LetterShare): number => b.share - a.share);
    return out;
  }
}
