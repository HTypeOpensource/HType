import { AutocorrectLevel } from './AutocorrectLevel';
import { capitalizeFirst, Dictionary, IndexRange } from './Dictionary';
import { COST_TRANSPOSE, editCost, editCount, EditCosts, MAX_EDITS } from './EditCosts';
import { PersonalDictionary, PersonalWord } from './PersonalDictionary';
import { ContextRow, personalShare } from './Scoring';
import { TouchCosts } from './TouchCosts';
import { spellingVariants, SpellingVariant } from './Spelling';
import { variantRange } from './Variants';
import { CaseStyle, ContextKind, WordContext } from './WordContext';
import { TouchEvidence } from '../touch/TouchEvidence';

/** Höchstzahl besuchter Knoten je Suche; danach wird mit dem bisher Gefundenen entschieden. */
const NODE_BUDGET: number = 60000;
const MAX_HITS: number = 3000;
const MIN_PROBABILITY: number = 1e-12;
/** Bei Wörtern bis zu dieser Länge sind nur ganz billige Korrekturen erlaubt. */
const SHORT_WORD: number = 2;
const SHORT_WORD_MAX_COST: number = 0.7;
const RANKED: number = 3;
/** So weit unter der Schwelle werden Kandidaten noch als Vorschlag angezeigt (aber nicht automatisch ersetzt). */
const DISPLAY_MARGIN: number = 2.0;
/** Teil 73: Ein bekanntes Wort ersetzt nur ein billiger Tippfehler (eine Nachbartaste, ein Dreher, ein Umlaut). */
const OVERRIDE_MAX_COST: number = 0.6;
const OVERRIDE_MIN_LENGTH: number = 3;
/** Teil 73: So viel kostet eine Ersatzschreibung („ue“ für „ü“) zusätzlich. */
const SPELLING_COST: number = 0.2;

/**
 * Wie streng korrigiert wird. Ein Kandidat wird bewertet mit ln(Wahrscheinlichkeit) − lambda · Kosten
 * („Rauschkanal“: jeder Tippfehler kostet etwa den Faktor e^lambda an Wahrscheinlichkeit). Er ersetzt das
 * Getippte nur, wenn die Bewertung die Schwelle erreicht und die Kosten maxCost nicht übersteigen. Die
 * Schwelle entspricht der Frage: Wie wahrscheinlich ist es, dass jemand ein unbekanntes Wort absichtlich schreibt?
 */
export class CorrectionParams {
  readonly lambda: number;
  readonly threshold: number;
  readonly maxCost: number;
  readonly minLength: number;
  /** Teil 73: So viel (in nats) muss ein Kandidat das bekannte Getippte übertreffen, um es zu ersetzen. */
  readonly overrideDelta: number;
  /** Teil 73: Ab dieser Länge des Getippten wird die Schwelle gelockert (0: nie). */
  readonly relaxFrom: number;
  /** Teil 73: Lockerung je Buchstabe ab relaxFrom, höchstens relaxMax. */
  readonly relaxSlope: number;
  readonly relaxMax: number;

  constructor(lambda: number, threshold: number, maxCost: number, minLength: number, overrideDelta: number = 5.0,
    relaxFrom: number = 0, relaxSlope: number = 0.5, relaxMax: number = 3.0) {
    this.lambda = lambda;
    this.threshold = threshold;
    this.maxCost = maxCost;
    this.minLength = minLength;
    this.overrideDelta = overrideDelta;
    this.relaxFrom = relaxFrom;
    this.relaxSlope = relaxSlope;
    this.relaxMax = relaxMax;
  }
}

export class Correction {
  /** Das Wort in passender Schreibweise (Groß-/Kleinschreibung des Getippten übernommen). */
  readonly text: string;
  readonly key: string;
  readonly cost: number;
  readonly score: number;
  /** Beginnt die Schreibweise im Wörterbuch mit einem Großbuchstaben (Hauptwort, Name)? */
  readonly capital: boolean;

  constructor(text: string, key: string, cost: number, score: number, capital: boolean = false) {
    this.text = text;
    this.key = key;
    this.cost = cost;
    this.score = score;
    this.capital = capital;
  }
}

export class CorrectionResult {
  /** Beste Kandidaten, bester zuerst (höchstens drei). */
  readonly ranked: Correction[];
  /** Der beste Kandidat ersetzt das Getippte beim Leerzeichen oder Satzzeichen. */
  readonly applies: boolean;
  /** Anteil jedes Kandidaten unter den gezeigten (aus den Bewertungen; zusammen 1). */
  readonly shares: number[] = [];

  constructor(ranked: Correction[], applies: boolean) {
    this.ranked = ranked;
    this.applies = applies;
    if (ranked.length > 0) {
      let sum: number = 0;
      const weights: number[] = [];
      for (let i: number = 0; i < ranked.length; i++) {
        const weight: number = Math.exp(ranked[i].score - ranked[0].score);
        weights.push(weight);
        sum += weight;
      }
      for (let i: number = 0; i < weights.length; i++) {
        this.shares.push(weights[i] / sum);
      }
    }
  }

  get best(): Correction | undefined {
    return this.ranked.length > 0 ? this.ranked[0] : undefined;
  }
}

class Hit {
  /** Erster Eintrag des Schlüssels im Wörterbuch. */
  readonly lo: number;
  /** Anzahl der Schreibvarianten dieses Schlüssels. */
  readonly count: number;

  constructor(lo: number, count: number) {
    this.lo = lo;
    this.count = count;
  }
}

/**
 * Sucht im sortierten Wörterbuch alle Wörter, die höchstens limit Kosten vom Getippten entfernt sind. Das
 * sortierte Feld wird wie ein Baum abgelaufen (jede Präfixgruppe ist ein Knoten); je Knoten wird eine Zeile
 * der Abstandstabelle fortgeschrieben, und Äste, deren Zeile nirgends mehr unter dem Limit liegt, werden
 * übersprungen.
 */
class TrieSearch {
  readonly hits: Hit[] = [];

  private readonly dict: Dictionary;
  private readonly costs: EditCosts;
  private readonly typed: number[] = [];
  private readonly m: number;
  private readonly limit: number;
  private readonly maxDepth: number;
  private readonly rows: number[][] = [];
  private readonly mins: number[] = [];
  private readonly path: number[] = [];
  private readonly allowed: Set<number>;
  private readonly touch: TouchCosts | undefined;
  private visited: number = 0;

  constructor(dict: Dictionary, costs: EditCosts, typedKey: string, limit: number, touch: TouchCosts | undefined) {
    this.dict = dict;
    this.costs = costs;
    this.touch = touch;
    this.limit = limit;
    this.m = typedKey.length;
    for (let i: number = 0; i < this.m; i++) {
      this.typed.push(typedKey.charCodeAt(i));
    }
    this.maxDepth = this.m + MAX_EDITS;
    for (let d: number = 0; d <= this.maxDepth; d++) {
      this.rows.push(new Array<number>(this.m + 1).fill(0));
      this.mins.push(0);
      this.path.push(0);
    }
    this.allowed = costs.firstLetters(typedKey);
    if (touch !== undefined) {
      touch.extendFirstLetters(this.allowed);
    }
    let sum: number = 0;
    for (let i: number = 1; i <= this.m; i++) {
      sum += costs.deletion(this.typed[i - 1], i >= 2 ? this.typed[i - 2] : -1);
      this.rows[0][i] = sum;
    }
  }

  run(): void {
    this.visit(0, this.dict.size, 0);
  }

  /** Knoten der Tiefe d: alle Einträge in [lo, hi) beginnen mit path[0..d-1]; rows[d] ist berechnet. */
  private visit(lo: number, hi: number, d: number): void {
    this.visited++;
    if (this.visited > NODE_BUDGET) {
      return;
    }
    let j: number = lo;
    while (j < hi && this.dict.keyOf(j).length === d) {
      j++;
    }
    if (j > lo && this.rows[d][this.m] <= this.limit && this.hits.length < MAX_HITS) {
      this.hits.push(new Hit(lo, j - lo));
    }
    if (d >= this.maxDepth) {
      return;
    }
    while (j < hi) {
      const c: number = this.dict.keyOf(j).charCodeAt(d);
      const end: number = this.groupEnd(j, hi, d, c);
      if (d > 0 || this.allowed.has(c)) {
        this.path[d] = c;
        this.computeRow(d, c);
        if (Math.min(this.mins[d + 1], this.mins[d]) <= this.limit) {
          this.visit(j, end, d + 1);
        }
      }
      j = end;
      if (this.visited > NODE_BUDGET) {
        return;
      }
    }
  }

  /** Erster Index nach j, dessen Zeichen an Stelle d nicht c ist (oder hi). */
  private groupEnd(j: number, hi: number, d: number, c: number): number {
    let lo: number = j + 1;
    let top: number = hi;
    while (lo < top) {
      const mid: number = Math.floor((lo + top) / 2);
      if (this.dict.keyOf(mid).charCodeAt(d) === c) {
        lo = mid + 1;
      } else {
        top = mid;
      }
    }
    return lo;
  }

  /** Berechnet rows[d + 1] aus rows[d] für das nächste Wortzeichen c. */
  private computeRow(d: number, c: number): void {
    const prev: number[] = this.rows[d];
    const next: number[] = this.rows[d + 1];
    const before: number = d >= 1 ? this.path[d - 1] : -1;
    const insert: number = this.costs.insertion(c, before);
    next[0] = prev[0] + insert;
    let rowMin: number = next[0];
    for (let i: number = 1; i <= this.m; i++) {
      const a: number = this.typed[i - 1];
      const aBefore: number = i >= 2 ? this.typed[i - 2] : -1;
      const swap: number = this.touch !== undefined ? this.touch.substitution(i - 1, a, c) : this.costs.substitution(a, c);
      let value: number = prev[i - 1] + swap;
      value = Math.min(value, prev[i] + insert);
      value = Math.min(value, next[i - 1] + this.costs.deletion(a, aBefore));
      if (i >= 2 && d >= 1 && a === before && aBefore === c) {
        value = Math.min(value, this.rows[d - 1][i - 2] + COST_TRANSPOSE);
      }
      next[i] = value;
      if (value < rowMin) {
        rowMin = value;
      }
    }
    this.mins[d + 1] = rowMin;
  }
}

/** Endungen, in denen sich gebeugte Formen eines Wortes unterscheiden („Luises“ – „Luise“, „Glauber“ – „Glaube“). */
const INFLECTION_LETTERS: string = 'enrstmd';
const INFLECTION_MAX_TAIL: number = 3;
const INFLECTION_MIN_STEM: number = 4;

/**
 * Unterscheiden sich das Getippte und das Wort nur in der Endung (nur Buchstaben aus „enrstmd“, höchstens drei, Stamm
 * mindestens vier Buchstaben)? Dann ist das Getippte wahrscheinlich eine gebeugte Form, die das Wörterbuch nicht hat.
 */
function sameStemOtherEnding(typed: string, word: string): boolean {
  let p: number = 0;
  const limit: number = Math.min(typed.length, word.length);
  while (p < limit && typed.charCodeAt(p) === word.charCodeAt(p)) {
    p++;
  }
  if (p < INFLECTION_MIN_STEM || typed.length - p > INFLECTION_MAX_TAIL || word.length - p > INFLECTION_MAX_TAIL) {
    return false;
  }
  for (let i: number = p; i < typed.length; i++) {
    if (!INFLECTION_LETTERS.includes(typed.charAt(i))) {
      return false;
    }
  }
  for (let i: number = p; i < word.length; i++) {
    if (!INFLECTION_LETTERS.includes(word.charAt(i))) {
      return false;
    }
  }
  return true;
}

/**
 * Autokorrektur: findet für ein unbekanntes Wort das wahrscheinlichste gemeinte Wort. Berücksichtigt
 * Nachbartasten, Buchstabendreher, doppelte und fehlende Buchstaben, vergessene Umlaute, Ersatzschreibungen („fuer“
 * für „für“), den Kontext des Vorgängerworts und das persönliche Wörterbuch. Kennt sie die Berührungspunkte des
 * Wortes (evidence), ersetzen diese die festen Kosten für den Tausch von Nachbartasten: Eine Berührung nahe der
 * Tastengrenze lässt die Nachbartaste fast kostenlos, eine Berührung in der Tastenmitte macht sie teuer.
 */
export class Corrector {
  static params(level: AutocorrectLevel): CorrectionParams {
    switch (level) {
      case AutocorrectLevel.MILD:
        return new CorrectionParams(5.0, -11.0, 0.7, 3, 7.0);
      case AutocorrectLevel.STRONG:
        return new CorrectionParams(3.0, -16.0, 2.0, 2, 4.0, 6, 1.0, 6.0);
      default:
        return new CorrectionParams(4.0, -13.5, 1.4, 2, 5.0, 7, 1.0, 6.0);
    }
  }

  /** Schreibweise an das Getippte anpassen: großer Anfangsbuchstabe bleibt groß. */
  static styled(form: string, ctx: WordContext): string {
    return ctx.capitalize ? capitalizeFirst(form) : form;
  }

  /** Wie weit (in nats) die Schwelle für dieses Paar gelockert wird: bei langen Wörtern, außer bei bloß anderer Endung. */
  static relaxation(params: CorrectionParams, typedKey: string, word: string): number {
    if (params.relaxFrom <= 0 || typedKey.length < params.relaxFrom || sameStemOtherEnding(typedKey, word)) {
      return 0;
    }
    return Math.min(params.relaxMax, (typedKey.length - params.relaxFrom + 1) * params.relaxSlope);
  }

  /**
   * Kandidaten für das angefangene Wort. Bei der Stufe „aus“ wird mit den Werten von „normal“ gesucht und
   * nur nichts ersetzt (die Kandidaten erscheinen als Vorschläge). custom: eigene Werte (Messungen und Tests).
   */
  static find(dict: Dictionary, ctx: WordContext, personal: PersonalDictionary, level: AutocorrectLevel,
    evidence: TouchEvidence | undefined = undefined, translit: boolean = false,
    custom: CorrectionParams | undefined = undefined): CorrectionResult {
    const typedKey: string = ctx.prefixKey;
    const m: number = typedKey.length;
    const params: CorrectionParams = custom !== undefined ? custom : Corrector.params(level);
    if (!ctx.active || m < params.minLength) {
      return new CorrectionResult([], false);
    }
    const costs: EditCosts = EditCosts.forProfile(dict.language, translit);
    const touch: TouchCosts | undefined = evidence !== undefined ? TouchCosts.create(costs, evidence, typedKey) : undefined;
    const row: ContextRow = new ContextRow(dict, ctx);
    const found: Map<string, Correction> = new Map<string, Correction>();
    Corrector.collect(dict, ctx, personal, params, costs, row, typedKey, typedKey, 0, params.maxCost, touch, found);
    if (dict.language === 'de' && !translit) {
      const variants: SpellingVariant[] = spellingVariants(typedKey);
      for (let v: number = 0; v < variants.length; v++) {
        Corrector.collect(dict, ctx, personal, params, costs, row, typedKey, variants[v].text,
          SPELLING_COST * variants[v].count, params.maxCost, undefined, found);
      }
    }

    // Eigene Wörter stehen nicht im Wörterbuch und werden einzeln verglichen.
    const learned: PersonalWord[] = personal.learnedWords();
    const allowed: Set<number> = costs.firstLetters(typedKey);
    if (touch !== undefined) {
      touch.extendFirstLetters(allowed);
    }
    for (let i: number = 0; i < learned.length; i++) {
      const word: PersonalWord = learned[i];
      const range: IndexRange = variantRange(dict, word.key);
      if (word.key === typedKey || personal.isHidden(word.key) || Math.abs(word.key.length - m) > MAX_EDITS ||
        !allowed.has(word.key.charCodeAt(0)) || !range.isEmpty() || editCount(typedKey, word.key) > MAX_EDITS) {
        continue;
      }
      const cost: number = editCost(costs, typedKey, word.key, params.maxCost, touch);
      if (cost > params.maxCost) {
        continue;
      }
      const probability: number = personalShare(personal, ctx, word.key);
      const score: number = Math.log(Math.max(probability, MIN_PROBABILITY)) - params.lambda * cost;
      found.set(word.key, new Correction(Corrector.styled(word.form, ctx), word.key, cost, score));
    }

    const list: Correction[] = [];
    found.forEach((candidate: Correction): void => {
      list.push(candidate);
    });
    list.sort((a: Correction, b: Correction): number => {
      if (a.score !== b.score) {
        return b.score - a.score;
      }
      return a.cost - b.cost;
    });
    const ranked: Correction[] = [];
    for (let i: number = 0; i < list.length && ranked.length < RANKED; i++) {
      if (list[i].score >= params.threshold - Corrector.relaxation(params, typedKey, list[i].key) - DISPLAY_MARGIN) {
        ranked.push(list[i]);
      }
    }
    if (ranked.length === 0) {
      return new CorrectionResult([], false);
    }
    const top: Correction = ranked[0];
    let applies: boolean = level !== AutocorrectLevel.OFF &&
      top.score >= params.threshold - Corrector.relaxation(params, typedKey, top.key);
    if (applies && m <= SHORT_WORD && top.cost > SHORT_WORD_MAX_COST) {
      applies = false;
    }
    return new CorrectionResult(ranked, applies);
  }

  /**
   * Teil 73: Das Getippte steht im Wörterbuch, ist im Zusammenhang aber sehr unwahrscheinlich, und ein billiger
   * Tippfehler (Kosten höchstens 0,6: eine Nachbartaste, ein Dreher, ein doppelter Buchstabe, ein Umlaut, eine
   * Ersatzschreibung) macht daraus ein viel wahrscheinlicheres Wort („Dre“ → „Der“, „Tab“ → „Tag“ hinter „guten“). Ersetzt
   * wird nur, wenn die Bewertung des Kandidaten (ln Wahrscheinlichkeit − lambda · Kosten) die ln-Wahrscheinlichkeit des
   * Getippten um overrideDelta übertrifft. Ohne Treffer ist das Ergebnis leer.
   */
  static override(dict: Dictionary, ctx: WordContext, personal: PersonalDictionary, level: AutocorrectLevel,
    evidence: TouchEvidence | undefined = undefined, custom: CorrectionParams | undefined = undefined): CorrectionResult {
    const typedKey: string = ctx.prefixKey;
    const params: CorrectionParams = custom !== undefined ? custom : Corrector.params(level);
    if (level === AutocorrectLevel.OFF || !ctx.active || typedKey.length < OVERRIDE_MIN_LENGTH) {
      return new CorrectionResult([], false);
    }
    const typedRange: IndexRange = variantRange(dict, typedKey);
    if (typedRange.isEmpty()) {
      return new CorrectionResult([], false);
    }
    const costs: EditCosts = EditCosts.forProfile(dict.language, false);
    const touch: TouchCosts | undefined = evidence !== undefined ? TouchCosts.create(costs, evidence, typedKey) : undefined;
    const row: ContextRow = new ContextRow(dict, ctx);
    let typedProbability: number = personalShare(personal, ctx, typedKey);
    for (let v: number = typedRange.lo; v < typedRange.hi; v++) {
      typedProbability += row.probability(dict, v);
    }
    const typedScore: number = Math.log(Math.max(typedProbability, MIN_PROBABILITY));
    const found: Map<string, Correction> = new Map<string, Correction>();
    Corrector.collect(dict, ctx, personal, params, costs, row, typedKey, typedKey, 0, OVERRIDE_MAX_COST, touch, found);
    if (dict.language === 'de') {
      const variants: SpellingVariant[] = spellingVariants(typedKey);
      for (let v: number = 0; v < variants.length; v++) {
        Corrector.collect(dict, ctx, personal, params, costs, row, typedKey, variants[v].text,
          SPELLING_COST * variants[v].count, OVERRIDE_MAX_COST, undefined, found);
      }
    }
    // Ein mitten im Satz groß geschriebenes Wort (Hauptwort, Name) wird nicht durch ein klein geschriebenes ersetzt.
    const keepsCapital: boolean = ctx.style === CaseStyle.INITIAL && ctx.kind !== ContextKind.SENTENCE_START;
    const list: Correction[] = [];
    found.forEach((candidate: Correction): void => {
      if (candidate.score - typedScore >= params.overrideDelta && (!keepsCapital || candidate.capital)) {
        list.push(candidate);
      }
    });
    list.sort((a: Correction, b: Correction): number => b.score - a.score);
    const ranked: Correction[] = list.slice(0, RANKED);
    return new CorrectionResult(ranked, ranked.length > 0);
  }

  /**
   * Sucht mit searchKey (das Getippte oder eine Ersatzschreibung davon; extra ist der Aufschlag für die Ersatzschreibung)
   * alle Wörter bis zu den Kosten limit und trägt die Kandidaten mit ihrer Bewertung in found ein (der bessere gewinnt).
   */
  private static collect(dict: Dictionary, ctx: WordContext, personal: PersonalDictionary, params: CorrectionParams,
    costs: EditCosts, row: ContextRow, typedKey: string, searchKey: string, extra: number, limit: number,
    touch: TouchCosts | undefined, found: Map<string, Correction>): void {
    if (extra > limit) {
      return;
    }
    const search: TrieSearch = new TrieSearch(dict, costs, searchKey, limit - extra, touch);
    search.run();
    for (let h: number = 0; h < search.hits.length; h++) {
      const hit: Hit = search.hits[h];
      const key: string = dict.keyOf(hit.lo);
      if (key === typedKey || personal.isHidden(key) || editCount(searchKey, key) > MAX_EDITS) {
        continue;
      }
      const cost: number = editCost(costs, searchKey, key, limit - extra, touch) + extra;
      if (cost > limit) {
        continue;
      }
      let best: number = hit.lo;
      let probability: number = 0;
      for (let v: number = hit.lo; v < hit.lo + hit.count; v++) {
        probability += row.probability(dict, v);
        if (dict.frequency(v) > dict.frequency(best)) {
          best = v;
        }
      }
      probability += personalShare(personal, ctx, key);
      const score: number = Math.log(Math.max(probability, MIN_PROBABILITY)) - params.lambda * cost;
      const known: Correction | undefined = found.get(key);
      if (known === undefined || score > known.score) {
        const form: string = dict.form(best);
        found.set(key, new Correction(Corrector.styled(form, ctx), key, cost, score,
          form.charAt(0) !== form.charAt(0).toLowerCase()));
      }
    }
  }
}
