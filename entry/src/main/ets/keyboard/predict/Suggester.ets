import { capitalizeFirst, Dictionary, IndexRange } from './Dictionary';
import { PersonalDictionary, PersonalWord } from './PersonalDictionary';
import { ContextRow, personalShare } from './Scoring';
import { PrefixHypothesis, TouchDecoder } from './TouchDecoder';
import { variantRange } from './Variants';
import { CaseStyle, WordContext } from './WordContext';
import { TouchEvidence } from '../touch/TouchEvidence';

export enum SuggestionKind {
  /** Das angefangene Wort wird vollendet. */
  COMPLETION = 0,
  /** Ein neues Wort wird angehängt. */
  NEXT_WORD = 1,
  /** Das angefangene Wort wird als Tippfehler durch dieses ersetzt. */
  CORRECTION = 2,
  /** Das Getippte soll so bleiben (wird in Anführungszeichen gezeigt). */
  VERBATIM = 3,
  /** Ein Wort, das zum Wischen passt: das eingefügte oder eine Alternative, die es ersetzt (siehe SwipeInsert). */
  SWIPE = 4
}

export class Suggestion {
  /** Der einzufügende Text, schon in der passenden Groß-/Kleinschreibung (ohne Leerzeichen am Ende). */
  readonly text: string;
  readonly kind: SuggestionKind;
  /** So viele Zeichen vor dem Cursor werden ersetzt (bei COMPLETION, CORRECTION und VERBATIM; bei SWIPE ohne Leerzeichen). */
  readonly replaceLength: number;
  /** Anteil unter den Kandidaten (0 bis 1, für die Entwickleranzeige); 0, wenn unbekannt. */
  readonly share: number;
  /** Bewertung des Wortes im Wörterbuch (Wahrscheinlichkeit, auch aus dem persönlichen Wörterbuch); 0, wenn unbekannt. */
  readonly score: number;

  constructor(text: string, kind: SuggestionKind, replaceLength: number, share: number = 0, score: number = 0) {
    this.text = text;
    this.kind = kind;
    this.replaceLength = replaceLength;
    this.share = share;
    this.score = score;
  }
}

/** Kandidaten aus der Häufigkeitsliste je Anfrage. */
const CANDIDATES: number = 10;
export const SUGGESTION_COUNT: number = 3;

/** Ein Vorschlag mit seiner Bewertung. */
class Scored {
  readonly text: string;
  readonly score: number;

  constructor(text: string, score: number) {
    this.text = text;
    this.score = score;
  }
}

/**
 * Wählt die besten Vorschläge: Wörter, die mit dem angefangenen Wort beginnen (nach Häufigkeit), und – wenn
 * ein Vorgängerwort bekannt ist – Folgewörter, die auf dieses Wort häufig folgen. Beides wird gemischt:
 * Wahrscheinlichkeit = 0,65 · P(Wort | Vorgänger) + 0,35 · P(Wort), dazu der Anteil des persönlichen
 * Wörterbuchs. Wörter mit gleichem Schlüssel („Morgen“, „morgen“) zählen als ein Wort.
 *
 * Kennt der Aufrufer die Berührungspunkte des angefangenen Wortes (evidence), kommen Wörter hinzu, die mit
 * einem anderen, nach den Berührungen ebenfalls möglichen Anfang beginnen („we“ statt „wr“ bei einem Tipper
 * zwischen e und r). Ihre Bewertung wird mit der Wahrscheinlichkeit dieses Anfangs gegenüber dem getippten
 * gewichtet. Das geschieht nur, wenn schon der getippte Anfang Wörter hat; sonst ist die Korrektur zuständig.
 */
export class Suggester {
  static suggest(dict: Dictionary, ctx: WordContext, personal: PersonalDictionary,
    evidence: TouchEvidence | undefined = undefined): Suggestion[] {
    if (!ctx.active) {
      return [];
    }
    const prefixKey: string = ctx.prefixKey;
    const row: ContextRow = new ContextRow(dict, ctx);
    const range: IndexRange = prefixKey.length > 0 ? dict.prefixRange(prefixKey) : new IndexRange(0, dict.size);

    // Kandidaten sammeln (als Schlüssel, damit Schreibvarianten zusammenfallen)
    const keys: string[] = [];
    const seen: Set<string> = new Set<string>();
    // Gewicht der Kandidaten, die zu einem anderen als dem getippten Anfang gehören (sonst 1)
    const factors: Map<string, number> = new Map<string, number>();
    const add = (key: string, factor: number): void => {
      if (!seen.has(key) && !personal.isHidden(key)) {
        seen.add(key);
        keys.push(key);
        if (factor !== 1) {
          factors.set(key, factor);
        }
      }
    };
    for (let i: number = 0; i < row.members.length; i++) {
      if (row.members[i] >= range.lo && row.members[i] < range.hi) {
        add(dict.keyOf(row.members[i]), 1);
      }
    }
    if (prefixKey.length > 0) {
      const top: number[] = [];
      dict.topInRange(range.lo, range.hi, CANDIDATES, top);
      for (let i: number = 0; i < top.length; i++) {
        add(dict.keyOf(top[i]), 1);
      }
      const own: PersonalWord[] = personal.completions(prefixKey, CANDIDATES);
      for (let i: number = 0; i < own.length; i++) {
        add(own[i].key, 1);
      }
      if (evidence !== undefined && keys.length > 0) {
        const others: PrefixHypothesis[] = TouchDecoder.prefixes(dict, prefixKey, evidence);
        for (let h: number = 0; h < others.length; h++) {
          Suggester.addAlternative(dict, personal, row, others[h], add);
        }
      }
    } else {
      if (keys.length < SUGGESTION_COUNT * 2) {
        for (let i: number = 0; i < dict.top.length && keys.length < CANDIDATES; i++) {
          add(dict.keyOf(dict.top[i]), 1);
        }
      }
      const next: string[] = personal.nextWords(ctx.prevKey, CANDIDATES);
      for (let i: number = 0; i < next.length; i++) {
        add(next[i], 1);
      }
    }

    // Bewerten
    const scored: Scored[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const key: string = keys[i];
      const variants: IndexRange = variantRange(dict, key);
      let form: string = '';
      let bestValue: number = -1;
      let score: number = 0;
      for (let v: number = variants.lo; v < variants.hi; v++) {
        const value: number = row.probability(dict, v);
        score += value;
        if (value > bestValue) {
          bestValue = value;
          form = dict.form(v);
        }
      }
      if (form.length === 0) {
        form = personal.formOf(key);
      }
      if (form.length === 0) {
        continue;
      }
      score += personalShare(personal, ctx, key);
      scored.push(new Scored(Suggester.style(form, ctx), score * (factors.get(key) ?? 1)));
    }
    scored.sort((a: Scored, b: Scored): number => b.score - a.score);
    let total: number = 0;
    for (let i: number = 0; i < scored.length; i++) {
      total += scored[i].score;
    }
    const kind: SuggestionKind = ctx.prefix.length > 0 ? SuggestionKind.COMPLETION : SuggestionKind.NEXT_WORD;
    const result: Suggestion[] = [];
    for (let i: number = 0; i < scored.length && result.length < SUGGESTION_COUNT; i++) {
      result.push(new Suggestion(scored[i].text, kind, ctx.prefix.length, total > 0 ? scored[i].score / total : 0,
        scored[i].score));
    }
    return result;
  }

  /** Fügt die Kandidaten eines anderen möglichen Wortanfangs hinzu, gewichtet mit dessen Wahrscheinlichkeit. */
  private static addAlternative(dict: Dictionary, personal: PersonalDictionary, row: ContextRow,
    hypothesis: PrefixHypothesis, add: (key: string, factor: number) => void): void {
    const factor: number = hypothesis.factor;
    for (let i: number = 0; i < row.members.length; i++) {
      if (row.members[i] >= hypothesis.lo && row.members[i] < hypothesis.hi) {
        add(dict.keyOf(row.members[i]), factor);
      }
    }
    const top: number[] = [];
    dict.topInRange(hypothesis.lo, hypothesis.hi, CANDIDATES, top);
    for (let i: number = 0; i < top.length; i++) {
      add(dict.keyOf(top[i]), factor);
    }
    const own: PersonalWord[] = personal.completions(hypothesis.prefix, CANDIDATES);
    for (let i: number = 0; i < own.length; i++) {
      add(own[i].key, factor);
    }
  }

  /** Groß-/Kleinschreibung an das angefangene Wort bzw. den Satzanfang anpassen. */
  private static style(form: string, ctx: WordContext): string {
    if (ctx.style === CaseStyle.ALL_CAPS) {
      return form.toUpperCase();
    }
    return ctx.capitalize ? capitalizeFirst(form) : form;
  }
}
