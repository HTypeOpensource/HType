import { Dictionary } from '../predict/Dictionary';
import { PersonalDictionary, PersonalWord } from '../predict/PersonalDictionary';
import { ContextRow, personalShare } from '../predict/Scoring';
import { WordContext } from '../predict/WordContext';
import { foldInto } from './LetterFold';
import { SwipeLexicon } from './SwipeLexicon';
import { SwipeQuery } from './SwipeQuery';
import { MIN_KEYS } from './SwipeGate';

/** So viele Kandidaten liefert die Suche höchstens, der beste zuerst. */
export const MAX_CANDIDATES: number = 8;
/** So viele Wörter werden höchstens Punkt für Punkt mit dem Pfad verglichen (die übrigen scheiden vorher nach der billigen Bewertung aus). */
export const SHAPE_MAX: number = 400;
/** Kleinste Wahrscheinlichkeit, mit der gerechnet wird. */
export const PROB_FLOOR: number = 1e-9;

/**
 * Wie stark die vier Teile der Bewertung zählen. Die Kosten eines Wortes sind
 * shape · Abstand zwischen Pfad und Idealpfad + cover · mittlerer Abstand der Wortbuchstaben zum Pfad
 * + ends · Abstand von Pfadanfang und -ende zur ersten und letzten Taste + lm · (-ln Wahrscheinlichkeit des
 * Wortes). Die Abstände sind in Tastenabständen angegeben.
 */
export class SwipeWeights {
  readonly shape: number;
  readonly cover: number;
  readonly ends: number;
  readonly lm: number;

  constructor(shape: number, cover: number, ends: number, lm: number) {
    this.shape = shape;
    this.cover = cover;
    this.ends = ends;
    this.lm = lm;
  }
}

export const DEFAULT_WEIGHTS: SwipeWeights = new SwipeWeights(80, 8, 40, 1);

/** Ein Wort, das zum Wischen passt, mit den Anteilen seiner Bewertung. */
export class SwipeCandidate {
  /** Schlüssel in Kleinschreibung. */
  readonly key: string;
  /** Schreibweise, wie sie im Wörterbuch steht („Morgen“, „heute“). */
  readonly form: string;
  /** Gesamtkosten (klein ist gut). */
  readonly cost: number;
  /** Anteil unter den gelieferten Kandidaten (0 bis 1, zusammen 1). */
  share: number;
  /** Abstand zwischen Pfad und Idealpfad in Tastenabständen. */
  readonly shape: number;
  /** Mittlerer Abstand der Wortbuchstaben zum Pfad in Tastenabständen. */
  readonly cover: number;
  /** -ln der Wahrscheinlichkeit des Wortes im Zusammenhang. */
  readonly lm: number;

  constructor(key: string, form: string, cost: number, shape: number, cover: number, lm: number) {
    this.key = key;
    this.form = form;
    this.cost = cost;
    this.share = 0;
    this.shape = shape;
    this.cover = cover;
    this.lm = lm;
  }
}

/** Ergebnis einer Suche: die besten Kandidaten und wie viel dafür geprüft wurde. */
export class SwipeMatches {
  readonly list: SwipeCandidate[];
  /** Wörter, die nach Anfangs- und Endtaste in Frage kamen. */
  readonly examined: number;
  /** Davon bestanden die billige Prüfung. */
  readonly survivors: number;

  constructor(list: SwipeCandidate[], examined: number, survivors: number) {
    this.list = list;
    this.examined = examined;
    this.survivors = survivors;
  }
}

/** Ein Wort in der Auswahl: woher es kommt und die bisherigen Bewertungen. */
class Pending {
  /** Nummer im Index (>= 0) oder -1 - Nummer in der Liste der eigenen Wörter. */
  readonly source: number;
  readonly cover: number;
  readonly ends: number;
  readonly lm: number;
  shape: number = 0;

  constructor(source: number, cover: number, ends: number, lm: number) {
    this.source = source;
    this.cover = cover;
    this.ends = ends;
    this.lm = lm;
  }

  /** Bewertung ohne den Formvergleich (nur billige Teile). */
  provisional(weights: SwipeWeights): number {
    return weights.cover * this.cover + weights.ends * this.ends + weights.lm * this.lm;
  }
}

/** Eigene Wörter aus dem persönlichen Wörterbuch, die nicht im Wörterbuch stehen, als Tastenfolgen. */
class OwnWords {
  readonly words: PersonalWord[] = [];
  readonly offsets: number[] = [];
  readonly lengths: number[] = [];
  readonly pool: Uint8Array;
  private used: number = 0;

  constructor(dict: Dictionary, personal: PersonalDictionary) {
    const learned: PersonalWord[] = personal.learnedWords();
    let capacity: number = 0;
    for (let i: number = 0; i < learned.length; i++) {
      capacity += learned[i].key.length;
    }
    this.pool = new Uint8Array(capacity + 1);
    for (let i: number = 0; i < learned.length; i++) {
      const word: PersonalWord = learned[i];
      if (personal.isHidden(word.key) || dict.findKey(word.key) >= 0) {
        continue;
      }
      const n: number = foldInto(word.key, this.pool, this.used);
      if (n < MIN_KEYS) {
        continue;
      }
      this.words.push(word);
      this.offsets.push(this.used);
      this.lengths.push(n);
      this.used += n;
    }
  }
}

function contains(list: number[], code: number): boolean {
  for (let i: number = 0; i < list.length; i++) {
    if (list[i] === code) {
      return true;
    }
  }
  return false;
}

function costOf(pending: Pending, weights: SwipeWeights): number {
  return weights.shape * pending.shape + pending.provisional(weights);
}

/**
 * Sucht zu einem Wischen die passenden Wörter. Ablauf:
 *  1. Anfangs- und Endtaste: Nur Wörter, die mit einer Taste nahe dem Pfadanfang beginnen und mit einer Taste
 *     nahe dem Pfadende aufhören, kommen in Frage (die Fächer des Index).
 *  2. Billige Prüfung: Alle Tasten des Wortes liegen nah am Pfad, und der Weg durch die Tastenmitten ist ähnlich lang.
 *  3. Sprachmodell: Wahrscheinlichkeit des Wortes nach dem Vorwort (wie bei den Vorschlägen), dazu das persönliche
 *     Wörterbuch. Wörter mit gleichem Schlüssel zählen als eines.
 *  4. Formvergleich der besten SHAPE_MAX Wörter mit dem Pfad.
 * Die Gesamtkosten sind die gewichtete Summe aus Form, Abstand der Tasten und Sprachmodell; die Anteile der
 * Kandidaten ergeben sich daraus (Softmax über die Kosten).
 */
export class SwipeMatcher {
  static find(lex: SwipeLexicon, query: SwipeQuery, ctx: WordContext, personal: PersonalDictionary,
    weights: SwipeWeights = DEFAULT_WEIGHTS): SwipeMatches {
    const dict: Dictionary = lex.dict;
    const row: ContextRow = new ContextRow(dict, ctx);
    const pool: Uint8Array = lex.letters();
    const pending: Pending[] = [];
    let examined: number = 0;

    for (let s: number = 0; s < query.startKeys.length; s++) {
      for (let e: number = 0; e < query.endKeys.length; e++) {
        const bucket: Int32Array = lex.bucket(query.startKeys[s], query.endKeys[e]);
        for (let i: number = 0; i < bucket.length; i++) {
          const id: number = bucket[i];
          examined++;
          const cover: number = query.prefilter(pool, lex.offsetOf(id), lex.lengthOf(id));
          if (cover < 0) {
            continue;
          }
          const key: string = dict.keyOf(lex.entryOf(id));
          if (personal.isHidden(key)) {
            continue;
          }
          pending.push(new Pending(id, cover, query.ends(pool, lex.offsetOf(id), lex.lengthOf(id)),
            SwipeMatcher.cost(SwipeMatcher.probability(dict, row, personal, ctx, lex.entryOf(id), key))));
        }
      }
    }

    const own: OwnWords = new OwnWords(dict, personal);
    for (let w: number = 0; w < own.words.length; w++) {
      const first: number = own.pool[own.offsets[w]];
      const last: number = own.pool[own.offsets[w] + own.lengths[w] - 1];
      if (!contains(query.startKeys, first) || !contains(query.endKeys, last)) {
        continue;
      }
      examined++;
      const cover: number = query.prefilter(own.pool, own.offsets[w], own.lengths[w]);
      if (cover < 0) {
        continue;
      }
      pending.push(new Pending(-1 - w, cover, query.ends(own.pool, own.offsets[w], own.lengths[w]),
        SwipeMatcher.cost(personalShare(personal, ctx, own.words[w].key))));
    }

    const survivors: number = pending.length;
    let chosen: Pending[] = pending;
    if (survivors > SHAPE_MAX) {
      chosen = pending.slice();
      chosen.sort((a: Pending, b: Pending): number => a.provisional(weights) - b.provisional(weights));
      chosen = chosen.slice(0, SHAPE_MAX);
    }
    for (let i: number = 0; i < chosen.length; i++) {
      const item: Pending = chosen[i];
      if (item.source >= 0) {
        item.shape = query.shape(pool, lex.offsetOf(item.source), lex.lengthOf(item.source));
      } else {
        const w: number = -1 - item.source;
        item.shape = query.shape(own.pool, own.offsets[w], own.lengths[w]);
      }
    }
    chosen.sort((a: Pending, b: Pending): number => costOf(a, weights) - costOf(b, weights));

    const list: SwipeCandidate[] = [];
    for (let i: number = 0; i < chosen.length && list.length < MAX_CANDIDATES; i++) {
      const item: Pending = chosen[i];
      let key: string;
      let form: string;
      if (item.source >= 0) {
        const entry: number = lex.entryOf(item.source);
        key = dict.keyOf(entry);
        form = SwipeMatcher.bestForm(dict, row, entry, key);
      } else {
        const word: PersonalWord = own.words[-1 - item.source];
        key = word.key;
        form = word.form;
      }
      list.push(new SwipeCandidate(key, form, costOf(item, weights), item.shape, item.cover, item.lm));
    }
    SwipeMatcher.assignShares(list);
    return new SwipeMatches(list, examined, survivors);
  }

  /** Wahrscheinlichkeit eines Wortes im Zusammenhang, über alle Schreibvarianten des Schlüssels. */
  private static probability(dict: Dictionary, row: ContextRow, personal: PersonalDictionary, ctx: WordContext,
    entry: number, key: string): number {
    let p: number = 0;
    for (let v: number = entry; v < dict.size && dict.keyOf(v) === key; v++) {
      p += row.probability(dict, v);
    }
    return p + personalShare(personal, ctx, key);
  }

  private static cost(probability: number): number {
    return -Math.log(Math.max(PROB_FLOOR, probability));
  }

  /** Die Schreibweise mit der größten Wahrscheinlichkeit unter den Varianten eines Schlüssels. */
  private static bestForm(dict: Dictionary, row: ContextRow, entry: number, key: string): string {
    let best: number = entry;
    let bestValue: number = -1;
    for (let v: number = entry; v < dict.size && dict.keyOf(v) === key; v++) {
      const value: number = row.probability(dict, v);
      if (value > bestValue) {
        bestValue = value;
        best = v;
      }
    }
    return dict.form(best);
  }

  /** Anteile der Kandidaten: exp(-Kosten) im Verhältnis zur Summe (der beste Kandidat hat den größten Anteil). */
  private static assignShares(list: SwipeCandidate[]): void {
    if (list.length === 0) {
      return;
    }
    const base: number = list[0].cost;
    let sum: number = 0;
    const weights: number[] = [];
    for (let i: number = 0; i < list.length; i++) {
      const w: number = Math.exp(base - list[i].cost);
      weights.push(w);
      sum += w;
    }
    for (let i: number = 0; i < list.length; i++) {
      list[i].share = weights[i] / sum;
    }
  }
}

/** Zum Anzeigen: die besten Kandidaten mit Prozent, etwa „heute 62 % · heut 20 %“. */
export function describeMatches(matches: SwipeMatches, count: number): string {
  const parts: string[] = [];
  for (let i: number = 0; i < matches.list.length && i < count; i++) {
    parts.push(`${matches.list[i].form} ${Math.round(matches.list[i].share * 100)} %`);
  }
  return parts.length > 0 ? parts.join('  ·  ') : '–';
}
