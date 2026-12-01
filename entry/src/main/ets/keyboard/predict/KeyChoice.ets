import { PersonalDictionary, PersonalWord } from './PersonalDictionary';
import { Dictionary } from './Dictionary';
import { NextLetters } from './NextLetters';
import { ContextRow, personalShare } from './Scoring';
import { WordContext } from './WordContext';
import { EVIDENCE_CODES, PositionEvidence } from '../touch/TouchEvidence';

/**
 * Wie stark das Wörterbuch bei der Tastenwahl mitzählt (Teil 72). 0 hieße: nur die Berührung entscheidet, 1: Berührung und
 * Wörterbuch zählen gleich. Gemessen (Simulation durch die ganze Tastatur, 1328 Wörter): bei ungenauem Tippen sinkt der
 * Anteil falscher Wörter von 13,3 % auf 7,5 %, bei normalem von 2,3 % auf 0,8 %, bei sehr genauem bleibt er bei 0,5 %.
 * Werte über 0,8 retten nichts mehr, ändern aber öfter einen richtig getroffenen Buchstaben (Namen, Neuwörter).
 */
export const KEY_CHOICE_WEIGHT: number = 0.6;
/** Ein Buchstabe, den das Wörterbuch an dieser Stelle gar nicht erwartet, behält eine kleine Chance (Eigennamen, Neuwörter). */
const PRIOR_SMOOTHING: number = 0.002;
/** Eine Taste mit weniger Anteil an der Berührung wird nie gewählt, auch wenn das Wörterbuch sie bevorzugt. */
export const KEY_CHOICE_MIN_TOUCH: number = 0.03;
/** Die andere Taste muss um diesen Faktor besser bewertet sein als die getroffene. 1 heißt: jede bessere Bewertung genügt. */
export const KEY_CHOICE_MARGIN: number = 1.0;
/** Erst ab so vielen getippten Buchstaben kommen Wörter der zweiten Sprache dazu (wie bei den Vorschlägen). */
const MIN_MIX_PREFIX: number = 2;

/**
 * Die Wahl der Taste aus Berührung und Wörterbuch (Teil 72). Wer eine Taste nahe der Grenze zur Nachbartaste trifft,
 * meint meist den Buchstaben, mit dem ein Wort weitergeht. Die Tastatur wählt deshalb unter den Tasten, die die Berührung
 * in Frage stellt, die mit dem besten Produkt aus dem Anteil der Berührung und der Erwartung des Wörterbuchs (hoch
 * KEY_CHOICE_WEIGHT). Das Produkt ist dieselbe Rechnung wie die Anzeige der Entwickler (NextLetters.posterior), nur mit Gewicht.
 *
 * Kennt kein Wörterbuch einen solchen Wortanfang, bleibt es bei der getroffenen Taste.
 */
export class KeyChoice {
  /**
   * Die Erwartung für den nächsten Buchstaben nach prefixKey: Anteil je Buchstabe (zusammen 1), aus dem Wörterbuch,
   * den Folgewörtern des Vorgängerworts und den eigenen Wörtern der Person (die nicht im Wörterbuch stehen). Bei
   * zweisprachigen Vorschlägen kommt das zweite Wörterbuch mit seinem Gewicht dazu. undefined, wenn kein Wort so beginnt.
   */
  static prior(dict: Dictionary, row: ContextRow, ctx: WordContext, personal: PersonalDictionary,
    second: Dictionary | undefined, secondRow: ContextRow | undefined, secondWeight: number): Map<number, number> | undefined {
    const prefixKey: string = ctx.prefixKey;
    const mass: Map<number, number> = NextLetters.mass(dict, row, prefixKey);
    KeyChoice.addPersonal(mass, personal, ctx, prefixKey);
    const first: Map<number, number> | undefined = KeyChoice.normalised(mass);
    let other: Map<number, number> | undefined = undefined;
    if (second !== undefined && secondRow !== undefined && secondWeight > 0 && prefixKey.length >= MIN_MIX_PREFIX) {
      other = KeyChoice.normalised(NextLetters.mass(second, secondRow, prefixKey));
    }
    if (first === undefined) {
      return other;
    }
    if (other === undefined) {
      return first;
    }
    const out: Map<number, number> = new Map<number, number>();
    const total: number = 1 + secondWeight;
    first.forEach((value: number, code: number): void => {
      out.set(code, value / total);
    });
    other.forEach((value: number, code: number): void => {
      out.set(code, (out.get(code) ?? 0) + secondWeight * value / total);
    });
    return out;
  }

  /**
   * Der Buchstabe, der getippt werden soll: der Code der getroffenen Taste (position.typed), wenn sie am besten
   * bewertet ist, sonst der einer Nachbartaste. weight, minTouch und margin sind die Werte oben (Tests ändern sie).
   */
  static choose(prior: Map<number, number> | undefined, position: PositionEvidence,
    weight: number = KEY_CHOICE_WEIGHT, minTouch: number = KEY_CHOICE_MIN_TOUCH,
    margin: number = KEY_CHOICE_MARGIN): number {
    const typed: number = position.typed;
    if (prior === undefined || prior.size === 0) {
      return typed;
    }
    const own: number = KeyChoice.score(prior, position, typed, weight);
    let best: number = typed;
    let bestScore: number = own * margin;
    for (let c: number = 0; c < EVIDENCE_CODES; c++) {
      if (c === typed) {
        continue;
      }
      const touch: number = position.shareOf(c);
      if (touch < minTouch) {
        continue;
      }
      const value: number = KeyChoice.score(prior, position, c, weight);
      if (value > bestScore) {
        bestScore = value;
        best = c;
      }
    }
    return best;
  }

  private static score(prior: Map<number, number>, position: PositionEvidence, code: number, weight: number): number {
    const touch: number = position.shareOf(code);
    if (touch <= 0) {
      return 0;
    }
    return touch * Math.pow((prior.get(code) ?? 0) + PRIOR_SMOOTHING, weight);
  }

  /** Eigene Wörter, die mit prefixKey beginnen, tragen ihre Wahrscheinlichkeit zu dem Buchstaben bei, der folgt. */
  private static addPersonal(mass: Map<number, number>, personal: PersonalDictionary, ctx: WordContext,
    prefixKey: string): void {
    const learned: PersonalWord[] = personal.learnedWords();
    for (let i: number = 0; i < learned.length; i++) {
      const key: string = learned[i].key;
      if (key.length > prefixKey.length && key.startsWith(prefixKey)) {
        const code: number = key.charCodeAt(prefixKey.length);
        mass.set(code, (mass.get(code) ?? 0) + personalShare(personal, ctx, key));
      }
    }
  }

  private static normalised(mass: Map<number, number>): Map<number, number> | undefined {
    let total: number = 0;
    mass.forEach((value: number): void => {
      total += value;
    });
    if (total <= 0) {
      return undefined;
    }
    const out: Map<number, number> = new Map<number, number>();
    mass.forEach((value: number, code: number): void => {
      out.set(code, value / total);
    });
    return out;
  }
}
