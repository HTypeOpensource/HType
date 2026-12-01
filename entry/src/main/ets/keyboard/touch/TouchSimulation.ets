import { Clock } from '../../common/Clock';
import { Board, PlacedKey, PlacedRow } from '../layout/Board';
import { AutocorrectLevel } from '../predict/AutocorrectLevel';
import { Compounds } from '../predict/Compounds';
import { Correction, CorrectionResult, Corrector } from '../predict/Corrector';
import { Dictionary } from '../predict/Dictionary';
import { PersonalDictionary } from '../predict/PersonalDictionary';
import { Suggester, Suggestion, SuggestionKind } from '../predict/Suggester';
import { keyOf, WordContext } from '../predict/WordContext';
import {
  AdaptSample, CALIBRATION_WEIGHT, keyIdOf, PROFILE_PHONE_PORTRAIT, sampleAt, TouchAdaptation
} from './TouchAdaptation';
import { buildEvidence, TouchEvidence } from './TouchEvidence';
import { KeyProbability, SIGMA_MAX, SIGMA_MIN, TouchModel } from './TouchModel';
import { TouchPoint, TouchSample } from './TouchTrail';

/** Wörter je Tipper. */
export const SIM_WORDS: number = 1000;
/** Anfangswert der Zufallsfolgen: Jeder Lauf erzeugt dieselben Berührungen. */
export const SIM_SEED: number = 20260601;
/** Wie oft die Übung in der Simulation jede Taste abfragt (wie ROUNDS der Übung in der App). */
export const CALIBRATION_ROUNDS: number = 2;
const MIN_WORD_LENGTH: number = 2;
const MAX_WORD_LENGTH: number = 12;
/** Mit weniger Wörtern im Pool ist eine Simulation sinnlos. */
const MIN_POOL: number = 20;
/** Die Vorschlagsleiste hat drei Felder. */
const BAR_SLOTS: number = 3;
const WARM_UP: number = 16;
/** Für die Prüfung mitten im Wort: kürzestes Wort und kürzester Anfang, der geprüft wird. */
const PREFIX_MIN_WORD: number = 5;
const PREFIX_MIN_LENGTH: number = 3;

export const SCENARIO_CAREFUL: string = 'careful';
export const SCENARIO_NORMAL: string = 'normal';
export const SCENARIO_SLOPPY: string = 'sloppy';
export const SCENARIO_THUMB: string = 'thumb';

/**
 * Ein simulierter Tipper: Die Berührung liegt um die Mitte der gemeinten Taste (plus Versatz) normalverteilt, mit
 * der Streuung sigmaFactor mal Tastenmaß (nach oben und unten begrenzt wie beim Tippmodell). Der Versatz in vp
 * besteht aus einem festen Teil (biasX, biasY) und einem Teil, der von der Tastenlage abhängt: Mit slopeX landen
 * Berührungen auf der linken Seite um slopeX/2 weiter rechts und auf der rechten Seite um slopeX/2 weiter links
 * (ein Daumen erreicht die ferne Seite nicht ganz).
 */
export class SimScenario {
  readonly id: string;
  readonly sigmaFactor: number;
  readonly biasX: number;
  readonly biasY: number;
  readonly slopeX: number;

  constructor(id: string, sigmaFactor: number, biasX: number, biasY: number, slopeX: number = 0) {
    this.id = id;
    this.sigmaFactor = sigmaFactor;
    this.biasX = biasX;
    this.biasY = biasY;
    this.slopeX = slopeX;
  }
}

/** Die vier Tipper der Simulation: sorgfältig, normal, ungenau und normal mit einem Daumen-Versatz samt Gefälle. */
export function defaultScenarios(): SimScenario[] {
  return [
    new SimScenario(SCENARIO_CAREFUL, 0.2, 0, 0),
    new SimScenario(SCENARIO_NORMAL, 0.3, 0, 0),
    new SimScenario(SCENARIO_SLOPPY, 0.4, 0, 0),
    new SimScenario(SCENARIO_THUMB, 0.3, 3, 7, 12)
  ];
}

/** Zufallszahlen mit festem Anfangswert (xorshift32); dieselbe Folge bei jedem Lauf. */
export class SimRandom {
  private state: number;
  private spare: number = 0;
  private hasSpare: boolean = false;

  constructor(seed: number) {
    const start: number = Math.floor(seed) >>> 0;
    this.state = start === 0 ? 1 : start;
    for (let i: number = 0; i < WARM_UP; i++) {
      this.next();
    }
  }

  /** Gleichverteilt in [0, 1). */
  next(): number {
    let x: number = this.state;
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    this.state = x >>> 0;
    return this.state / 4294967296;
  }

  /** Normalverteilt mit Mittelwert 0 und Streuung 1 (Box-Muller). */
  gauss(): number {
    if (this.hasSpare) {
      this.hasSpare = false;
      return this.spare;
    }
    let u: number = 0;
    while (u <= 0) {
      u = this.next();
    }
    const v: number = this.next();
    const radius: number = Math.sqrt(-2 * Math.log(u));
    const angle: number = 2 * Math.PI * v;
    this.spare = radius * Math.sin(angle);
    this.hasSpare = true;
    return radius * Math.cos(angle);
  }
}

/** Zählwerke für eine Bedingung (ohne Tippmodell, mit Tippmodell, mit Anpassung). */
class SimOutcome {
  /** Wörter, die am Ende anders dastehen als gemeint (nach der Autokorrektur). */
  errors: number = 0;
  /** Tippfehler, die die Autokorrektur auf das gemeinte Wort gebracht hat. */
  fixed: number = 0;
  /** Tippfehler, die die Autokorrektur auf ein anderes als das gemeinte Wort gebracht hat. */
  harmed: number = 0;
  /** Tippfehler, deren gemeintes Wort in der Vorschlagsleiste steht. */
  inBar: number = 0;
  /** Buchstaben, die der Bedingung nach der gemeinten Taste zugeordnet werden. */
  lettersRight: number = 0;
  /** Wörter, die mitten im Wort (Anfang mit Tippfehler) schon in der Vorschlagsleiste stehen. */
  prefixHits: number = 0;
  /** Wörter, die mitten im Wort (Anfang richtig getippt) in der Vorschlagsleiste stehen. */
  keptHits: number = 0;
}

/** Ein Wert je Bedingung, in Prozent. */
export class SimMetric {
  readonly plain: number;
  readonly touch: number;
  readonly adapted: number;

  constructor(plain: number, touch: number, adapted: number) {
    this.plain = plain;
    this.touch = touch;
    this.adapted = adapted;
  }
}

/** Das Ergebnis eines Tippers, fertig umgerechnet (unveränderlich, damit die Anzeige es vergleichen kann). */
export class SimRowView {
  readonly scenario: SimScenario;
  readonly words: number;
  /** Wörter, bei denen ein Buchstabe auf der falschen Taste landete. */
  readonly typos: number;
  /** Wortfehlerrate: Anteil der Wörter, die nach der Autokorrektur nicht das gemeinte Wort sind. */
  readonly wer: SimMetric;
  /** Anteil der Tippfehler, die die Autokorrektur auf das gemeinte Wort brachte. */
  readonly fixed: SimMetric;
  /** Anteil aller Wörter, die die Autokorrektur auf ein falsches Wort brachte. */
  readonly harmed: SimMetric;
  /** Anteil der Tippfehler, deren gemeintes Wort in der Vorschlagsleiste steht. */
  readonly bar: SimMetric;
  /** Anteil der Buchstaben, die der gemeinten Taste zugeordnet werden. */
  readonly letters: SimMetric;
  /** Anteil der Wörter, die schon nach dem halben Wort (mit Tippfehler im Anfang) in der Leiste stehen. */
  readonly prefix: SimMetric;
  /** Anteil der Wörter mit richtigem Anfang, die nach dem halben Wort in der Leiste stehen (Gegenprobe). */
  readonly kept: SimMetric;
  /** Wörter, die mit Tippmodell richtig sind und ohne falsch, und umgekehrt. */
  readonly touchBetter: number;
  readonly touchWorse: number;
  readonly adaptedBetter: number;
  readonly adaptedWorse: number;

  constructor(scenario: SimScenario, words: number, typos: number, wer: SimMetric, fixed: SimMetric,
    harmed: SimMetric, bar: SimMetric, letters: SimMetric, prefix: SimMetric, kept: SimMetric,
    touchBetter: number, touchWorse: number, adaptedBetter: number, adaptedWorse: number) {
    this.scenario = scenario;
    this.words = words;
    this.typos = typos;
    this.wer = wer;
    this.fixed = fixed;
    this.harmed = harmed;
    this.bar = bar;
    this.letters = letters;
    this.prefix = prefix;
    this.kept = kept;
    this.touchBetter = touchBetter;
    this.touchWorse = touchWorse;
    this.adaptedBetter = adaptedBetter;
    this.adaptedWorse = adaptedWorse;
  }
}

export class SimReport {
  readonly rows: SimRowView[];
  readonly level: AutocorrectLevel;
  readonly dictionarySize: number;
  readonly wordsPerScenario: number;
  readonly complete: boolean;

  constructor(rows: SimRowView[], level: AutocorrectLevel, dictionarySize: number, wordsPerScenario: number,
    complete: boolean) {
    this.rows = rows;
    this.level = level;
    this.dictionarySize = dictionarySize;
    this.wordsPerScenario = wordsPerScenario;
    this.complete = complete;
  }
}

function percentOf(part: number, whole: number): number {
  return whole > 0 ? 100 * part / whole : 0;
}

/** Zählwerke eines Tippers, solange seine Wörter laufen. */
class SimRow {
  readonly scenario: SimScenario;
  words: number = 0;
  typos: number = 0;
  letters: number = 0;
  prefixTrials: number = 0;
  keptTrials: number = 0;
  readonly plain: SimOutcome = new SimOutcome();
  readonly touch: SimOutcome = new SimOutcome();
  readonly adapted: SimOutcome = new SimOutcome();
  touchBetter: number = 0;
  touchWorse: number = 0;
  adaptedBetter: number = 0;
  adaptedWorse: number = 0;

  constructor(scenario: SimScenario) {
    this.scenario = scenario;
  }

  view(): SimRowView {
    const w: number = this.words;
    const t: number = this.typos;
    const l: number = this.letters;
    const p: number = this.prefixTrials;
    const k: number = this.keptTrials;
    return new SimRowView(
      this.scenario, w, t,
      new SimMetric(percentOf(this.plain.errors, w), percentOf(this.touch.errors, w),
        percentOf(this.adapted.errors, w)),
      new SimMetric(percentOf(this.plain.fixed, t), percentOf(this.touch.fixed, t),
        percentOf(this.adapted.fixed, t)),
      new SimMetric(percentOf(this.plain.harmed, w), percentOf(this.touch.harmed, w),
        percentOf(this.adapted.harmed, w)),
      new SimMetric(percentOf(this.plain.inBar, t), percentOf(this.touch.inBar, t),
        percentOf(this.adapted.inBar, t)),
      new SimMetric(percentOf(this.plain.lettersRight, l), percentOf(this.touch.lettersRight, l),
        percentOf(this.adapted.lettersRight, l)),
      new SimMetric(percentOf(this.plain.prefixHits, p), percentOf(this.touch.prefixHits, p),
        percentOf(this.adapted.prefixHits, p)),
      new SimMetric(percentOf(this.plain.keptHits, k), percentOf(this.touch.keptHits, k),
        percentOf(this.adapted.keptHits, k)),
      this.touchBetter, this.touchWorse, this.adaptedBetter, this.adaptedWorse
    );
  }
}

/** Ein Punkt der Tastenfläche in vp. */
class SimPoint {
  readonly x: number;
  readonly y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

function spread(factor: number, size: number): number {
  return Math.min(SIGMA_MAX, Math.max(SIGMA_MIN, factor * size));
}

/**
 * Kombiniert die Bausteine der Tastatur zu einem Prüfstand: Simulierte Tipper (Berührungen mit Rauschen und
 * Versatz) schreiben Wörter aus dem Wörterbuch, nach Häufigkeit gewählt. Dieselben Berührungen laufen durch drei
 * Bedingungen, die Autokorrektur und Vorschlagsleiste wie in KeyActions befragen:
 * - ohne Tippmodell: feste Kosten für Tippfehler (Stand vor Phase 3),
 * - mit Tippmodell: die Berührungspunkte bestimmen die Kosten (Tippmodell ohne Versatz),
 * - mit Anpassung: dazu der Versatz, den eine simulierte Kalibrierübung des Tippers ergeben hat.
 * Gezählt wird, wie oft das Wort am Ende nicht das gemeinte ist (Wortfehlerrate), und anderes mehr.
 *
 * Die Simulation verändert nichts an der Tastatur: Sie nutzt ein eigenes Tippmodell, ein leeres persönliches
 * Wörterbuch und keine Messreihen. Sie läuft in kleinen Schritten (step), damit die Tastatur bedienbar bleibt.
 */
export class TouchSimulation {
  private readonly dict: Dictionary;
  private readonly other: Dictionary | undefined;
  private readonly board: Board;
  private readonly level: AutocorrectLevel;
  private readonly scenarios: SimScenario[];
  private readonly perScenario: number;
  private readonly seed: number;
  private readonly personal: PersonalDictionary = new PersonalDictionary();
  private readonly letterKeys: Map<string, PlacedKey> = new Map<string, PlacedKey>();
  private readonly letterList: PlacedKey[] = [];
  private readonly pool: string[] = [];
  private readonly cumulative: number[] = [];
  private poolTotal: number = 0;
  private readonly rows: SimRow[] = [];
  private scenarioIndex: number = 0;
  private wordIndex: number = 0;
  private current: SimRow | undefined = undefined;
  private rng: SimRandom = new SimRandom(1);
  private touchModel: TouchModel;
  private adaptedModel: TouchModel;

  /** Wörter, die insgesamt zu schreiben sind, und davon bereits geschriebene. */
  readonly total: number;
  done: number = 0;

  constructor(dict: Dictionary, other: Dictionary | undefined, board: Board, level: AutocorrectLevel,
    scenarios: SimScenario[] = defaultScenarios(), perScenario: number = SIM_WORDS, seed: number = SIM_SEED) {
    this.dict = dict;
    this.other = other;
    this.board = board;
    this.level = level;
    this.scenarios = scenarios;
    this.perScenario = perScenario;
    this.seed = seed;
    this.total = scenarios.length * perScenario;
    this.touchModel = TouchModel.build(board);
    this.adaptedModel = TouchModel.build(board);
    const rowList: PlacedRow[] = board.rows;
    for (let r: number = 0; r < rowList.length; r++) {
      for (let k: number = 0; k < rowList[r].keys.length; k++) {
        const key: PlacedKey = rowList[r].keys[k];
        const id: string | undefined = keyIdOf(key);
        if (id !== undefined && !this.letterKeys.has(id)) {
          this.letterKeys.set(id, key);
          this.letterList.push(key);
        }
      }
    }
    this.buildPool();
  }

  /** Genug Wörter für eine Simulation? */
  ready(): boolean {
    return this.pool.length >= MIN_POOL && this.scenarios.length > 0 && this.perScenario > 0;
  }

  finished(): boolean {
    return this.done >= this.total;
  }

  /**
   * Arbeitet Wörter ab, bis die Zeit budgetMs (Millisekunden) verbraucht ist, mindestens eines. Ergebnis: wahr,
   * wenn die Simulation fertig ist.
   */
  step(budgetMs: number): boolean {
    const started: number = Clock.nowMs();
    while (!this.finished()) {
      this.advance();
      if (Clock.nowMs() - started >= budgetMs) {
        break;
      }
    }
    return this.finished();
  }

  /** Der Stand bisher; nur die Tipper, die schon Wörter geschrieben haben. */
  report(): SimReport {
    const views: SimRowView[] = [];
    for (let i: number = 0; i < this.rows.length; i++) {
      views.push(this.rows[i].view());
    }
    return new SimReport(views, this.level, this.dict.size, this.perScenario, this.finished());
  }

  // --- Ablauf -----------------------------------------------------------------------------------

  private advance(): void {
    let row: SimRow | undefined = this.current;
    if (row === undefined) {
      row = this.begin();
    }
    this.writeWord(row, this.scenarios[this.scenarioIndex]);
    this.wordIndex++;
    this.done++;
    if (this.wordIndex >= this.perScenario) {
      this.scenarioIndex++;
      this.wordIndex = 0;
      this.current = undefined;
    }
  }

  /** Beginnt den nächsten Tipper: eigene Zufallsfolge, Kalibrierübung, Modelle. */
  private begin(): SimRow {
    const scenario: SimScenario = this.scenarios[this.scenarioIndex];
    const row: SimRow = new SimRow(scenario);
    this.rows.push(row);
    this.current = row;
    this.touchModel = TouchModel.build(this.board);
    this.adaptedModel = this.calibrated(scenario, new SimRandom(this.seed + 104729 * (this.scenarioIndex + 1)));
    this.rng = new SimRandom(this.seed + 7919 * (this.scenarioIndex + 1));
    return row;
  }

  /** Das Tippmodell nach einer simulierten Übung: jede Buchstabentaste CALIBRATION_ROUNDS-mal, wie in der App. */
  private calibrated(scenario: SimScenario, rng: SimRandom): TouchModel {
    const adaptation: TouchAdaptation = new TouchAdaptation();
    const samples: AdaptSample[] = [];
    for (let round: number = 0; round < CALIBRATION_ROUNDS; round++) {
      for (let i: number = 0; i < this.letterList.length; i++) {
        const key: PlacedKey = this.letterList[i];
        const point: SimPoint = this.draw(key, scenario, rng);
        const sample: AdaptSample | undefined = sampleAt(point.x, point.y, key, CALIBRATION_WEIGHT);
        if (sample !== undefined) {
          samples.push(sample);
        }
      }
    }
    adaptation.replaceProfile(PROFILE_PHONE_PORTRAIT, samples);
    const model: TouchModel = TouchModel.build(this.board);
    adaptation.apply(model, PROFILE_PHONE_PORTRAIT);
    return model;
  }

  private draw(key: PlacedKey, scenario: SimScenario, rng: SimRandom): SimPoint {
    const centerX: number = key.x + key.w / 2;
    const shiftX: number = scenario.biasX + scenario.slopeX * (0.5 - centerX / this.board.width);
    const x: number = centerX + shiftX + rng.gauss() * spread(scenario.sigmaFactor, key.w);
    const y: number = key.y + key.h / 2 + scenario.biasY + rng.gauss() * spread(scenario.sigmaFactor, key.h);
    const edge: number = 0.01;
    return new SimPoint(Math.min(this.board.width - edge, Math.max(edge, x)),
      Math.min(this.board.height - edge, Math.max(edge, y)));
  }

  /** Schreibt ein Wort und zählt, was die drei Bedingungen daraus machen. */
  private writeWord(row: SimRow, scenario: SimScenario): void {
    const word: string = this.pick(this.rng);
    const samples: TouchSample[] = [];
    const wanted: PlacedKey[] = [];
    let typed: string = '';
    let valid: boolean = true;
    for (let i: number = 0; i < word.length && valid; i++) {
      const target: PlacedKey | undefined = this.letterKeys.get(word.charAt(i));
      if (target === undefined) {
        valid = false;
        break;
      }
      const point: SimPoint = this.draw(target, scenario, this.rng);
      const hit: PlacedKey | undefined = this.board.hit(point.x, point.y);
      const id: string | undefined = hit === undefined ? undefined : keyIdOf(hit);
      if (hit === undefined || id === undefined) {
        // Der Finger lag auf Umschalter, Löschtaste oder Ähnlichem: Das wäre eine andere Eingabe, nicht dieses Wort.
        valid = false;
        break;
      }
      samples.push(new TouchSample(id, new TouchPoint(point.x, point.y, hit, this.board)));
      wanted.push(target);
      typed += id;
    }
    if (!valid) {
      return;
    }
    row.words++;
    row.letters += word.length;
    this.countLetters(row, samples, wanted);
    this.prefixTrial(row, word, typed, samples);
    if (typed === word) {
      return;
    }
    row.typos++;
    const known: boolean = this.isKnown(typed);
    const plainWrong: boolean = this.judge(typed, word, known, undefined, row.plain);
    const touchWrong: boolean = this.judge(typed, word, known, buildEvidence(this.touchModel, samples), row.touch);
    const adaptedWrong: boolean = this.judge(typed, word, known, buildEvidence(this.adaptedModel, samples),
      row.adapted);
    if (plainWrong && !touchWrong) {
      row.touchBetter++;
    } else if (!plainWrong && touchWrong) {
      row.touchWorse++;
    }
    if (plainWrong && !adaptedWrong) {
      row.adaptedBetter++;
    } else if (!plainWrong && adaptedWrong) {
      row.adaptedWorse++;
    }
  }

  /**
   * Mitten im Wort: Steht das gemeinte Wort schon in der Leiste, wenn nur die erste Hälfte getippt ist? Zwei Fälle:
   * Steckt in der ersten Hälfte ein Tippfehler, soll das Tippmodell die richtige Fortsetzung vorschlagen (prefix);
   * ist sie richtig, darf das Tippmodell die richtigen Vorschläge nicht verdrängen (kept, die Gegenprobe).
   */
  private prefixTrial(row: SimRow, word: string, typed: string, samples: TouchSample[]): void {
    if (word.length < PREFIX_MIN_WORD) {
      return;
    }
    const cut: number = Math.max(PREFIX_MIN_LENGTH, Math.ceil(word.length / 2));
    const prefix: string = typed.substring(0, cut);
    const head: TouchSample[] = samples.slice(0, cut);
    const wrong: boolean = prefix !== word.substring(0, cut);
    if (wrong) {
      row.prefixTrials++;
    } else {
      row.keptTrials++;
    }
    const plainHit: boolean = this.prefixHit(prefix, word, undefined);
    const touchHit: boolean = this.prefixHit(prefix, word, buildEvidence(this.touchModel, head));
    const adaptedHit: boolean = this.prefixHit(prefix, word, buildEvidence(this.adaptedModel, head));
    if (wrong) {
      row.plain.prefixHits += plainHit ? 1 : 0;
      row.touch.prefixHits += touchHit ? 1 : 0;
      row.adapted.prefixHits += adaptedHit ? 1 : 0;
    } else {
      row.plain.keptHits += plainHit ? 1 : 0;
      row.touch.keptHits += touchHit ? 1 : 0;
      row.adapted.keptHits += adaptedHit ? 1 : 0;
    }
  }

  private prefixHit(prefix: string, intended: string, evidence: TouchEvidence | undefined): boolean {
    const context: WordContext = WordContext.parse(prefix, false);
    let list: Suggestion[] = Suggester.suggest(this.dict, context, this.personal, evidence);
    if (list.length === 0 && !this.isKnown(prefix)) {
      list = this.correctionList(Corrector.find(this.dict, context, this.personal, this.level, evidence), prefix);
    }
    return this.barShows(list, intended);
  }

  /** Ordnet jede Berührung der Tastenfläche und den beiden Tippmodellen zu und zählt die richtigen Treffer. */
  private countLetters(row: SimRow, samples: TouchSample[], wanted: PlacedKey[]): void {
    for (let i: number = 0; i < samples.length; i++) {
      const point: TouchPoint | undefined = samples[i].point;
      if (point === undefined) {
        continue;
      }
      if (point.key === wanted[i]) {
        row.plain.lettersRight++;
      }
      if (this.bestKey(this.touchModel, point) === wanted[i]) {
        row.touch.lettersRight++;
      }
      if (this.bestKey(this.adaptedModel, point) === wanted[i]) {
        row.adapted.lettersRight++;
      }
    }
  }

  private bestKey(model: TouchModel, point: TouchPoint): PlacedKey | undefined {
    const top: KeyProbability[] = model.top(point.x, point.y, 1);
    return top.length > 0 ? top[0].key : undefined;
  }

  /**
   * Was Autokorrektur und Vorschlagsleiste aus dem Getippten machen (wie KeyActions.finishWord und
   * updateSuggestions). Ergebnis: wahr, wenn das Wort am Ende nicht das gemeinte ist.
   */
  private judge(typed: string, intended: string, known: boolean, evidence: TouchEvidence | undefined,
    out: SimOutcome): boolean {
    const context: WordContext = WordContext.parse(typed, false);
    let list: Suggestion[] = Suggester.suggest(this.dict, context, this.personal, evidence);
    let result: string = typed;
    if (!known) {
      const found: CorrectionResult = Corrector.find(this.dict, context, this.personal, this.level, evidence);
      const best: Correction | undefined = found.best;
      if (found.applies && best !== undefined) {
        result = best.key;
        if (result === intended) {
          out.fixed++;
        } else {
          out.harmed++;
        }
      }
      if (list.length === 0) {
        list = this.correctionList(found, typed);
      }
    }
    if (this.barShows(list, intended)) {
      out.inBar++;
    }
    const wrong: boolean = result !== intended;
    if (wrong) {
      out.errors++;
    }
    return wrong;
  }

  /** Vorschläge für ein unbekanntes Wort ohne Ergänzungen: erst die Korrektur, dann das Getippte, dann die übrigen. */
  private correctionList(found: CorrectionResult, typed: string): Suggestion[] {
    const out: Suggestion[] = [];
    if (found.ranked.length === 0) {
      return out;
    }
    out.push(new Suggestion(found.ranked[0].text, SuggestionKind.CORRECTION, typed.length, found.shares[0]));
    if (found.applies) {
      out.push(new Suggestion(typed, SuggestionKind.VERBATIM, typed.length));
    }
    for (let i: number = 1; i < found.ranked.length; i++) {
      out.push(new Suggestion(found.ranked[i].text, SuggestionKind.CORRECTION, typed.length, found.shares[i]));
    }
    return out;
  }

  private barShows(list: Suggestion[], intended: string): boolean {
    for (let i: number = 0; i < list.length && i < BAR_SLOTS; i++) {
      if (list[i].kind !== SuggestionKind.VERBATIM && keyOf(list[i].text) === intended) {
        return true;
      }
    }
    return false;
  }

  /** Steht das Wort in einem Wörterbuch (beider Sprachen) oder ist es ein Kompositum? (wie KeyActions.isKnown) */
  private isKnown(key: string): boolean {
    if (this.dict.findKey(key) >= 0 || Compounds.isCompound(this.dict, key)) {
      return true;
    }
    return this.other !== undefined && this.other.findKey(key) >= 0;
  }

  // --- Wörter ---------------------------------------------------------------------------------------

  /** Der Pool: Schlüssel aus den Buchstaben a bis z, für die es Tasten gibt, mit der Häufigkeit als Gewicht. */
  private buildPool(): void {
    let sum: number = 0;
    for (let i: number = 0; i < this.dict.size; i++) {
      const key: string = this.dict.keyOf(i);
      if (!this.usable(key)) {
        continue;
      }
      const frequency: number = this.dict.frequency(i);
      sum += frequency;
      if (this.pool.length > 0 && this.pool[this.pool.length - 1] === key) {
        // Schreibvarianten desselben Schlüssels (Morgen, morgen) zählen als ein Wort.
        this.cumulative[this.cumulative.length - 1] = sum;
      } else {
        this.pool.push(key);
        this.cumulative.push(sum);
      }
    }
    this.poolTotal = sum;
  }

  private usable(key: string): boolean {
    if (key.length < MIN_WORD_LENGTH || key.length > MAX_WORD_LENGTH) {
      return false;
    }
    for (let i: number = 0; i < key.length; i++) {
      const c: number = key.charCodeAt(i);
      if (c < 97 || c > 122 || !this.letterKeys.has(key.charAt(i))) {
        return false;
      }
    }
    return true;
  }

  /** Ein zufälliges Wort des Pools, häufige Wörter öfter. */
  private pick(rng: SimRandom): string {
    const target: number = rng.next() * this.poolTotal;
    let lo: number = 0;
    let hi: number = this.pool.length - 1;
    while (lo < hi) {
      const mid: number = Math.floor((lo + hi) / 2);
      if (this.cumulative[mid] > target) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return this.pool[lo];
  }
}
