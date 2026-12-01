import { Clock } from '../common/Clock';
import { KeyboardState } from './KeyboardState';
import { AutocorrectLevel } from './predict/AutocorrectLevel';
import { Dictionary } from './predict/Dictionary';
import { DictionaryStore } from './predict/DictionaryStore';
import { SimReport, TouchSimulation } from './touch/TouchSimulation';
import { Safe } from './guard/Safe';

/** Zustand der Simulation im Entwicklermenü. */
export enum SimStatus {
  IDLE = 0,
  RUNNING = 1,
  DONE = 2,
  /** Es fehlt ein Wörterbuch oder es hat zu wenige geeignete Wörter. */
  UNAVAILABLE = 3
}

/** Rechenzeit je Scheibe; zwischen den Scheiben bleibt die Tastatur frei für Berührungen. */
const SLICE_MS: number = 8;
const SLICE_PAUSE_MS: number = 12;
/** Der Zwischenstand wird höchstens so oft an die Anzeige gegeben. */
const PUBLISH_EVERY: number = 8;

/**
 * Führt die Tippsimulation (TouchSimulation) im Tastaturprozess aus, in kleinen Scheiben, und gibt Fortschritt und
 * Ergebnis an die Anzeige. Die Simulation berührt weder das Tippmodell der Tastatur noch das persönliche Wörterbuch
 * noch die Messreihen; sie liest nur die Wörterbücher und die Bildschirmmaße.
 */
@ObservedV2
export class DevSimulation {
  @Trace status: SimStatus = SimStatus.IDLE;
  @Trace done: number = 0;
  @Trace total: number = 0;
  /** Letztes Ergebnis (unveränderlich; wird bei jedem Zwischenstand ersetzt). */
  @Trace report: SimReport | undefined = undefined;
  /** Sprache des Wörterbuchs, mit dem der letzte Lauf lief. */
  @Trace language: string = '';
  /** Millisekunden, die der letzte Lauf an Rechenzeit gebraucht hat (ohne die Pausen). */
  @Trace computeMs: number = 0;

  private readonly state: KeyboardState;
  private readonly store: DictionaryStore;
  private run: TouchSimulation | undefined = undefined;
  private timer: number = -1;
  private slices: number = 0;

  constructor(state: KeyboardState, store: DictionaryStore) {
    this.state = state;
    this.store = store;
  }

  /** Startet einen neuen Lauf; ein laufender wird abgebrochen. */
  start(): void {
    this.stopTimer();
    this.run = undefined;
    const language: string = this.state.language;
    const dict: Dictionary | undefined = this.store.get(language);
    if (dict === undefined) {
      this.fail(language);
      return;
    }
    const other: Dictionary | undefined = this.store.get(language === 'de' ? 'en' : 'de');
    // Ohne Autokorrektur gäbe es nichts zu vergleichen: Dann läuft die Simulation mit der Stufe „normal“.
    const chosen: AutocorrectLevel = this.state.autocorrect;
    const level: AutocorrectLevel = chosen === AutocorrectLevel.OFF ? AutocorrectLevel.NORMAL : chosen;
    const sim: TouchSimulation = new TouchSimulation(dict, other, this.state.buildLetterBoard(), level);
    if (!sim.ready()) {
      this.fail(language);
      return;
    }
    this.run = sim;
    this.language = language;
    this.total = sim.total;
    this.done = 0;
    this.computeMs = 0;
    this.slices = 0;
    this.report = undefined;
    this.status = SimStatus.RUNNING;
    this.schedule(0);
  }

  /** Bricht einen laufenden Lauf ab und verwirft das Zwischenergebnis; ein fertiges Ergebnis bleibt stehen. */
  cancel(): void {
    this.stopTimer();
    if (this.status === SimStatus.RUNNING) {
      this.run = undefined;
      this.report = undefined;
      this.done = 0;
      this.status = SimStatus.IDLE;
    }
  }

  private fail(language: string): void {
    this.language = language;
    this.report = undefined;
    this.done = 0;
    this.total = 0;
    this.status = SimStatus.UNAVAILABLE;
  }

  private schedule(delayMs: number): void {
    this.timer = Safe.later('Simulation', (): void => {
      this.timer = -1;
      this.slice();
    }, delayMs);
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private slice(): void {
    const sim: TouchSimulation | undefined = this.run;
    if (sim === undefined || this.status !== SimStatus.RUNNING) {
      return;
    }
    const started: number = Clock.nowMs();
    const finished: boolean = sim.step(SLICE_MS);
    this.computeMs += Clock.nowMs() - started;
    this.slices++;
    this.done = sim.done;
    if (finished || this.slices % PUBLISH_EVERY === 0) {
      this.report = sim.report();
    }
    if (finished) {
      this.run = undefined;
      this.status = SimStatus.DONE;
      return;
    }
    this.schedule(SLICE_PAUSE_MS);
  }
}
