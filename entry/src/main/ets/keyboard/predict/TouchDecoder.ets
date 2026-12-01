import { ALTERNATIVE_SHARE, PositionEvidence, TouchEvidence } from '../touch/TouchEvidence';
import { Dictionary } from './Dictionary';
import { groupEnd, skipEnded } from './KeyGroups';

/**
 * Gewicht der Berührungsangaben gegenüber dem Sprachmodell. 1 ist die reine Wahrscheinlichkeitsrechnung:
 * Ein Wort zählt so viel, wie sein Sprachmodell-Wert mal die Wahrscheinlichkeit der Berührungen zu seinen
 * Buchstaben. Kleinere Werte machen die Berührung unwichtiger. Der Wert wird mit dem Simulationsmodus (Teil 10)
 * geprüft.
 */
export const TOUCH_WEIGHT: number = 1.0;
/** So viele Teilhypothesen bleiben nach jedem Buchstaben im Rennen. */
export const BEAM_WIDTH: number = 8;
/** So viele von der Eingabe abweichende Anfänge liefert die Suche höchstens. */
export const MAX_HYPOTHESES: number = 4;
/** Anfänge, die die Berührungen um mehr als e^6 (rund 400) unwahrscheinlicher machen als das Getippte, entfallen. */
const MAX_COST: number = 6.0;
const MIN_PROBABILITY: number = 1e-12;

/**
 * Ein möglicher Anfang des gemeinten Wortes: die Zeichen, ihr Bereich im Wörterbuch und wie viel
 * unwahrscheinlicher (in nats) die Berührungen dazu sind als zu dem, was getippt wurde.
 */
export class PrefixHypothesis {
  readonly prefix: string;
  readonly lo: number;
  readonly hi: number;
  /** Summe von ln(Anteil getippt / Anteil gemeint) über die Buchstaben; 0 für das Getippte selbst. */
  readonly cost: number;

  constructor(prefix: string, lo: number, hi: number, cost: number) {
    this.prefix = prefix;
    this.lo = lo;
    this.hi = hi;
    this.cost = cost;
  }

  /** Faktor, mit dem die Wörter dieses Anfangs gegenüber denen des getippten Anfangs gewichtet werden. */
  get factor(): number {
    return Math.exp(-TOUCH_WEIGHT * this.cost);
  }
}

/** Eine Hypothese mit ihrem Rang für die Auswahl. */
class Ranked {
  readonly hypothesis: PrefixHypothesis;
  readonly bound: number;

  constructor(hypothesis: PrefixHypothesis, bound: number) {
    this.hypothesis = hypothesis;
    this.bound = bound;
  }
}

/**
 * Strahlsuche (Beam Search) über die Buchstaben eines getippten Wortes. Zu jedem Buchstaben sagen die
 * Berührungspunkte, welche Tasten dafür in Frage kommen (Anteil von mindestens 2 %). Die Suche läuft Buchstabe für
 * Buchstaben durch das Wörterbuch und führt nur Anfänge weiter, die es im Wörterbuch gibt. Zum Beschneiden dient das
 * Sprachmodell als Vorausschau: Jeder Anfang wird mit der Wahrscheinlichkeit des häufigsten Wortes bewertet, das
 * mit ihm beginnt, abzüglich der Kosten der Berührungen. Es bleiben die BEAM_WIDTH besten Anfänge.
 */
export class TouchDecoder {
  /**
   * Mögliche Anfänge des gemeinten Wortes außer dem getippten selbst, beste zuerst. Leer, wenn die Berührungen
   * keine Alternative hergeben oder nicht zum Schlüssel passen.
   */
  static prefixes(dict: Dictionary, typedKey: string, evidence: TouchEvidence): PrefixHypothesis[] {
    const n: number = typedKey.length;
    if (n === 0 || n !== evidence.positions.length || !evidence.informative) {
      return [];
    }
    let states: PrefixHypothesis[] = [new PrefixHypothesis('', 0, dict.size, 0)];
    for (let i: number = 0; i < n; i++) {
      const typed: number = typedKey.charCodeAt(i);
      // Passt der Eintrag nicht zum getippten Zeichen (kann bei einer ungenauen Spur vorkommen), zählt er nicht.
      const found: PositionEvidence | undefined = evidence.positions[i];
      const position: PositionEvidence | undefined = found !== undefined && found.typed === typed ? found : undefined;
      const expanded: PrefixHypothesis[] = [];
      for (let s: number = 0; s < states.length; s++) {
        TouchDecoder.expand(dict, states[s], i, typed, position, expanded);
      }
      states = TouchDecoder.prune(dict, expanded, typedKey.substring(0, i + 1));
      if (states.length === 0) {
        return [];
      }
    }
    const out: PrefixHypothesis[] = [];
    for (let s: number = 0; s < states.length && out.length < MAX_HYPOTHESES; s++) {
      if (states[s].prefix !== typedKey) {
        out.push(states[s]);
      }
    }
    return out;
  }

  /** Verlängert einen Anfang um jeden Buchstaben, den es im Wörterbuch gibt und den die Berührung zulässt. */
  private static expand(dict: Dictionary, state: PrefixHypothesis, depth: number, typed: number,
    position: PositionEvidence | undefined, out: PrefixHypothesis[]): void {
    let j: number = skipEnded(dict, state.lo, state.hi, depth);
    while (j < state.hi) {
      const c: number = dict.keyOf(j).charCodeAt(depth);
      const end: number = groupEnd(dict, j, state.hi, depth, c);
      let allowed: boolean = false;
      let step: number = 0;
      if (c === typed) {
        allowed = true;
      } else if (position !== undefined && position.shareOf(c) >= ALTERNATIVE_SHARE) {
        allowed = true;
        step = position.logRatio(c);
      }
      if (allowed && state.cost + step <= MAX_COST) {
        out.push(new PrefixHypothesis(state.prefix + String.fromCharCode(c), j, end, state.cost + step));
      }
      j = end;
    }
  }

  /** Behält die BEAM_WIDTH besten Anfänge; der getippte Anfang bleibt immer dabei. */
  private static prune(dict: Dictionary, list: PrefixHypothesis[], typedPrefix: string): PrefixHypothesis[] {
    const ranked: Ranked[] = [];
    for (let i: number = 0; i < list.length; i++) {
      const top: number[] = [];
      dict.topInRange(list[i].lo, list[i].hi, 1, top);
      const probability: number = top.length > 0 ? Math.max(MIN_PROBABILITY, dict.probability(top[0])) : MIN_PROBABILITY;
      ranked.push(new Ranked(list[i], Math.log(probability) - TOUCH_WEIGHT * list[i].cost));
    }
    ranked.sort((a: Ranked, b: Ranked): number => b.bound - a.bound);
    const out: PrefixHypothesis[] = [];
    let hasTyped: boolean = false;
    for (let i: number = 0; i < ranked.length; i++) {
      const isTyped: boolean = ranked[i].hypothesis.prefix === typedPrefix;
      if (out.length < BEAM_WIDTH || (isTyped && !hasTyped)) {
        out.push(ranked[i].hypothesis);
        hasTyped = hasTyped || isTyped;
      }
    }
    return out;
  }
}
