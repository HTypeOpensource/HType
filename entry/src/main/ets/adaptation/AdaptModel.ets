import { Board, PlacedKey } from '../keyboard/layout/Board';
import { PersonalFileIo } from '../keyboard/predict/PersonalDictionary';
import {
  AdaptSample,
  AdaptSummary,
  CALIBRATION_WEIGHT,
  keyIdOf,
  Offset,
  PROFILE_KEYS,
  sampleAt,
  TouchAdaptation,
  VP_TO_MM
} from '../keyboard/touch/TouchAdaptation';

/** Wie oft jede Buchstabentaste in der Übung drankommt. */
export const ROUNDS: number = 2;
/** Mit weniger gültigen Berührungen wird die Übung nicht gespeichert. */
export const MIN_SAMPLES: number = 20;
/** So viele Fehltipps in Folge überspringen eine Taste. */
export const MAX_MISSES: number = 3;

export enum ExercisePhase {
  IDLE = 0,
  RUNNING = 1,
  DONE = 2
}

/** Was nach einer Aktion mitgeteilt werden soll. */
export enum AdaptNotice {
  NONE = 0,
  SAVED = 1,
  TOO_FEW = 2,
  SCREEN_CHANGED = 3,
  UNAVAILABLE = 4,
  RESET = 5
}

/** Eine Zeile der Übersicht: die Schätzung eines Profils. */
export class ProfileRow {
  readonly key: string;
  readonly samples: number;
  readonly keys: number;
  /** Mittlerer Versatz in Millimetern (positiv: rechts beziehungsweise tiefer). */
  readonly meanXmm: number;
  readonly meanYmm: number;

  constructor(key: string, summary: AdaptSummary) {
    this.key = key;
    this.samples = summary.samples;
    this.keys = summary.keys;
    this.meanXmm = summary.meanX * VP_TO_MM;
    this.meanYmm = summary.meanY * VP_TO_MM;
  }
}

/** Ein Punkt der Ergebnisansicht: wo HType die Mitte einer Taste jetzt erwartet (Koordinaten der Tastenfläche). */
export class DotInfo {
  readonly id: string;
  readonly x: number;
  readonly y: number;

  constructor(id: string, x: number, y: number) {
    this.id = id;
    this.x = x;
    this.y = y;
  }
}

/** Zahl mit einer Nachkommastelle und Komma (Betrag; die Richtung steht im Text). */
export function formatMm(value: number): string {
  return Math.abs(value).toFixed(1).replace('.', ',');
}

/**
 * Die App-Seite „Tippgenauigkeit“: zeigt die gelernten Werte der vier Profile, führt die Kalibrierübung und
 * setzt zurück. Die Seite öffnet dieselbe Datei wie die Tastatur; die Tastatur liest sie beim nächsten
 * Eingabefeld neu.
 *
 * In der Übung erscheinen nacheinander alle Buchstabentasten, jede ROUNDS-mal in zufälliger Reihenfolge. Der Nutzer
 * tippt die markierte Taste; die Berührung zählt für diese Taste, auch wenn der Finger daneben landet. Das ist,
 * anders als das Mitlesen beim Schreiben, ohne Verzerrung: Beim Schreiben entstehen nur Berührungen, die eine Taste
 * trafen. Die Übung ersetzt die Werte ihres Profils.
 */
@ObservedV2
export class AdaptModel {
  @Trace rows: ProfileRow[] = [];
  @Trace passive: boolean = true;
  @Trace available: boolean = false;
  @Trace phase: ExercisePhase = ExercisePhase.IDLE;
  @Trace done: number = 0;
  @Trace total: number = 0;
  @Trace target: PlacedKey | undefined = undefined;
  /** Das Profil der zuletzt gespeicherten Übung (für die Ergebnisansicht). */
  @Trace resultKey: string = '';

  /** Zufallszahlen für die Reihenfolge (Tests ersetzen sie). */
  random: () => number = (): number => Math.random();
  readonly adaptation: TouchAdaptation = new TouchAdaptation();

  private queue: PlacedKey[] = [];
  private collected: AdaptSample[] = [];
  private profileKey: string = '';
  private misses: number = 0;
  private position: number = 0;

  /** Tastenhöhe (Prozent) der Tastatur, damit die Übung dieselbe Tastenfläche zeigt. */
  get keyHeight(): number {
    return this.adaptation.keyHeight;
  }

  get numberRow(): boolean {
    return this.adaptation.numberRow;
  }

  /** Öffnet die Datei und füllt die Übersicht. */
  open(io: PersonalFileIo): void {
    this.adaptation.attach(io);
    this.available = true;
    this.fill();
  }

  /** Liest die Datei neu, falls die Tastatur sie inzwischen geschrieben hat. */
  refresh(): void {
    if (!this.available) {
      return;
    }
    this.adaptation.reloadIfChanged();
    this.fill();
  }

  setPassive(on: boolean): AdaptNotice {
    if (!this.available) {
      return AdaptNotice.UNAVAILABLE;
    }
    this.adaptation.reloadIfChanged();
    this.adaptation.setPassive(on);
    const saved: boolean = this.adaptation.save();
    this.fill();
    return saved ? AdaptNotice.NONE : AdaptNotice.UNAVAILABLE;
  }

  /** Löscht die Schätzungen aller Profile. */
  resetAll(): AdaptNotice {
    if (!this.available) {
      return AdaptNotice.UNAVAILABLE;
    }
    this.adaptation.reloadIfChanged();
    this.adaptation.reset();
    const saved: boolean = this.adaptation.save();
    this.fill();
    return saved ? AdaptNotice.RESET : AdaptNotice.UNAVAILABLE;
  }

  // --- Übung ----------------------------------------------------------------------------------

  /**
   * Startet die Übung für die Buchstabentasten der Tastenfläche; die Werte gelten für das Profil profileKey.
   * Ergebnis: wahr, wenn die Übung läuft.
   */
  start(board: Board, profileKey: string): boolean {
    if (!this.available || this.phase === ExercisePhase.RUNNING) {
      return false;
    }
    const letters: PlacedKey[] = [];
    for (let r: number = 0; r < board.rows.length; r++) {
      for (let k: number = 0; k < board.rows[r].keys.length; k++) {
        if (keyIdOf(board.rows[r].keys[k]) !== undefined) {
          letters.push(board.rows[r].keys[k]);
        }
      }
    }
    if (letters.length === 0) {
      return false;
    }
    const queue: PlacedKey[] = [];
    for (let round: number = 0; round < ROUNDS; round++) {
      const shuffled: PlacedKey[] = this.shuffled(letters);
      // Dieselbe Taste nie zweimal hintereinander, auch nicht an der Grenze zwischen zwei Durchgängen.
      if (queue.length > 0 && shuffled.length > 1 && shuffled[0] === queue[queue.length - 1]) {
        const first: PlacedKey = shuffled[0];
        shuffled[0] = shuffled[1];
        shuffled[1] = first;
      }
      for (let i: number = 0; i < shuffled.length; i++) {
        queue.push(shuffled[i]);
      }
    }
    this.queue = queue;
    this.collected = [];
    this.profileKey = profileKey;
    this.misses = 0;
    this.position = 0;
    this.total = queue.length;
    this.done = 0;
    this.target = queue[0];
    this.phase = ExercisePhase.RUNNING;
    return true;
  }

  /**
   * Eine Berührung der Übung an (x, y) in Koordinaten der Tastenfläche. profileNow ist das Profil des Geräts in
   * diesem Moment: Hat sich die Ausrichtung seit dem Start geändert, bricht die Übung ab, weil die Werte sonst im
   * falschen Profil landen würden.
   */
  record(x: number, y: number, profileNow: string): AdaptNotice {
    const target: PlacedKey | undefined = this.target;
    if (this.phase !== ExercisePhase.RUNNING || target === undefined) {
      return AdaptNotice.NONE;
    }
    if (profileNow !== this.profileKey) {
      this.cancel();
      return AdaptNotice.SCREEN_CHANGED;
    }
    const sample: AdaptSample | undefined = sampleAt(x, y, target, CALIBRATION_WEIGHT);
    if (sample !== undefined) {
      this.collected.push(sample);
      this.misses = 0;
      return this.advance();
    }
    // Weit daneben: dieselbe Taste noch einmal; nach mehreren Fehltipps in Folge wird sie übersprungen.
    this.misses++;
    if (this.misses >= MAX_MISSES) {
      this.misses = 0;
      return this.advance();
    }
    return AdaptNotice.NONE;
  }

  cancel(): void {
    this.phase = ExercisePhase.IDLE;
    this.target = undefined;
    this.queue = [];
    this.collected = [];
  }

  /** Schließt die Ergebnisansicht. */
  closeResult(): void {
    if (this.phase === ExercisePhase.DONE) {
      this.phase = ExercisePhase.IDLE;
    }
  }

  /** Die Punkte der Ergebnisansicht: Tastenmitte plus der jetzt geltende Versatz, für alle Buchstabentasten. */
  dotsFor(board: Board): DotInfo[] {
    const out: DotInfo[] = [];
    for (let r: number = 0; r < board.rows.length; r++) {
      for (let k: number = 0; k < board.rows[r].keys.length; k++) {
        const key: PlacedKey = board.rows[r].keys[k];
        const id: string | undefined = keyIdOf(key);
        if (id === undefined) {
          continue;
        }
        const offset: Offset = this.adaptation.offsetFor(this.resultKey, key);
        out.push(new DotInfo(key.model.id, key.x + key.w / 2 + offset.x, key.y + key.h / 2 + offset.y));
      }
    }
    return out;
  }

  private advance(): AdaptNotice {
    this.position++;
    this.done = this.position;
    if (this.position < this.queue.length) {
      this.target = this.queue[this.position];
      return AdaptNotice.NONE;
    }
    return this.complete();
  }

  private complete(): AdaptNotice {
    const samples: AdaptSample[] = this.collected;
    this.target = undefined;
    this.queue = [];
    this.collected = [];
    if (samples.length < MIN_SAMPLES) {
      this.phase = ExercisePhase.IDLE;
      return AdaptNotice.TOO_FEW;
    }
    // Zuerst den aktuellen Dateistand lesen, damit die Werte der anderen Profile erhalten bleiben.
    this.adaptation.reloadIfChanged();
    this.adaptation.replaceProfile(this.profileKey, samples);
    if (!this.adaptation.save()) {
      this.phase = ExercisePhase.IDLE;
      return AdaptNotice.UNAVAILABLE;
    }
    this.resultKey = this.profileKey;
    this.phase = ExercisePhase.DONE;
    this.fill();
    return AdaptNotice.SAVED;
  }

  private shuffled(list: PlacedKey[]): PlacedKey[] {
    const copy: PlacedKey[] = list.slice();
    for (let i: number = copy.length - 1; i > 0; i--) {
      const j: number = Math.min(i, Math.floor(this.random() * (i + 1)));
      const swap: PlacedKey = copy[i];
      copy[i] = copy[j];
      copy[j] = swap;
    }
    return copy;
  }

  private fill(): void {
    const list: ProfileRow[] = [];
    for (let i: number = 0; i < PROFILE_KEYS.length; i++) {
      list.push(new ProfileRow(PROFILE_KEYS[i], this.adaptation.summary(PROFILE_KEYS[i])));
    }
    this.rows = list;
    this.passive = this.adaptation.passive;
  }
}
