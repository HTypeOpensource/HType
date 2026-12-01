import { Dictionary } from './Dictionary';
import { PersonalDictionary } from './PersonalDictionary';
import { Suggester, Suggestion, SUGGESTION_COUNT } from './Suggester';
import { keyOf, WordContext } from './WordContext';
import { TouchEvidence } from '../touch/TouchEvidence';

/**
 * Gewicht der Wörter aus dem zweiten Wörterbuch gegenüber denen aus dem ersten (der Sprache des Satzes), solange die
 * Sprache des Satzes unklar ist. Je eindeutiger der Satz in einer Sprache steht, desto weniger zählt die andere
 * (secondWeightFor).
 */
export const SECOND_WEIGHT: number = 0.5;
/** Erst ab so vielen getippten Buchstaben kommen Wörter der zweiten Sprache dazu (vorher ist es nur Rauschen). */
export const MIN_MIX_PREFIX: number = 2;

/** Gewicht der zweiten Sprache bei diesem Vorsprung der Sprache des Satzes (siehe LanguageGuess.lead). */
export function secondWeightFor(lead: number): number {
  return SECOND_WEIGHT / (1 + Math.max(0, lead) / 2);
}

/** Ein Vorschlag mit seiner Bewertung im gemeinsamen Maß beider Wörterbücher. */
class Weighted {
  readonly suggestion: Suggestion;
  readonly order: number;
  score: number;

  constructor(suggestion: Suggestion, score: number, order: number) {
    this.suggestion = suggestion;
    this.score = score;
    this.order = order;
  }
}

/**
 * Mischt die Vorschläge zweier Wörterbücher: Beim Vollenden eines angefangenen Wortes treten die besten Wörter beider
 * Sprachen gegeneinander an. Die Bewertung ist die Wahrscheinlichkeit des Wortes im eigenen Wörterbuch; die zweite
 * Sprache zählt mit einem Gewicht unter 1 (secondWeightFor), damit die Sprache des Satzes vorn bleibt, ein klar
 * häufigeres Wort der anderen Sprache aber trotzdem in die Leiste kommt. Dasselbe Wort aus beiden Wörterbüchern steht
 * nur einmal da. Für das nächste Wort nach einem Leerzeichen gibt es nur Vorschläge der ersten Sprache, weil
 * Folgewörter an die Sprache gebunden sind.
 */
export class BilingualSuggester {
  static suggest(first: Dictionary, second: Dictionary | undefined, ctx: WordContext, personal: PersonalDictionary,
    evidence: TouchEvidence | undefined = undefined, secondWeight: number = SECOND_WEIGHT): Suggestion[] {
    const own: Suggestion[] = Suggester.suggest(first, ctx, personal, evidence);
    if (second === undefined || !ctx.active || ctx.prefix.length < MIN_MIX_PREFIX) {
      return own;
    }
    const other: Suggestion[] = Suggester.suggest(second, ctx, personal, evidence);
    if (other.length === 0) {
      return own;
    }
    const entries: Weighted[] = [];
    const byKey: Map<string, Weighted> = new Map<string, Weighted>();
    BilingualSuggester.collect(own, 1, entries, byKey);
    BilingualSuggester.collect(other, secondWeight, entries, byKey);
    entries.sort((a: Weighted, b: Weighted): number => {
      if (a.score !== b.score) {
        return b.score - a.score;
      }
      return a.order - b.order;
    });
    let total: number = 0;
    for (let i: number = 0; i < entries.length; i++) {
      total += entries[i].score;
    }
    const result: Suggestion[] = [];
    for (let i: number = 0; i < entries.length && result.length < SUGGESTION_COUNT; i++) {
      const s: Suggestion = entries[i].suggestion;
      result.push(new Suggestion(s.text, s.kind, s.replaceLength, total > 0 ? entries[i].score / total : 0,
        entries[i].score));
    }
    return result;
  }

  private static collect(list: Suggestion[], weight: number, entries: Weighted[], byKey: Map<string, Weighted>): void {
    for (let i: number = 0; i < list.length; i++) {
      const key: string = keyOf(list[i].text);
      const score: number = list[i].score * weight;
      const known: Weighted | undefined = byKey.get(key);
      if (known !== undefined) {
        if (score > known.score) {
          known.score = score;
        }
        continue;
      }
      const entry: Weighted = new Weighted(list[i], score, entries.length);
      entries.push(entry);
      byKey.set(key, entry);
    }
  }
}
