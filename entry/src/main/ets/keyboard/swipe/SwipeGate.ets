import { Board, PlacedKey } from '../layout/Board';
import { letterCode } from '../touch/TouchEvidence';
import { SwipePath } from './SwipePath';

/**
 * Entscheidung zwischen Tippen und Wischen. Alle Strecken in vp, Zeiten in Millisekunden.
 *
 * Ein Finger gilt erst als „gespannt“, wenn er sich vom Aufsetzpunkt um ARM_DISTANCE entfernt hat; leichtes
 * Rutschen beim Tippen bleibt darunter. Danach muss er innerhalb von DECIDE_WINDOW_MS mindestens MIN_KEYS
 * verschiedene Buchstabentasten berührt und MIN_PATH zurückgelegt haben, sonst bleibt es ein Tippen (mit dem
 * bisherigen Verhalten: Rutscht der Finger auf die Nachbartaste, zählt sie). Wörter aus weniger als drei Tasten
 * lassen sich deshalb nicht wischen, sondern werden getippt.
 */
export const ARM_DISTANCE: number = 14;
export const MIN_PATH: number = 36;
export const MIN_KEYS: number = 3;
export const DECIDE_WINDOW_MS: number = 800;
/** Ein Wischen dauert höchstens so lange; danach bricht es ab (kein Wort braucht länger). */
export const MAX_SWIPE_MS: number = 6000;

export enum GateVerdict {
  /** Noch offen. */
  UNDECIDED = 0,
  /** Es ist ein Wischen. */
  SWIPE = 1,
  /** Es bleibt ein Tippen. */
  TAP = 2,
  /** Ein Wischen musste abgebrochen werden (zu lang). */
  ABORTED = 3
}

/**
 * Verfolgt einen Finger vom Aufsetzen an und sammelt dabei seinen Pfad. Der Pfad enthält auch die Punkte vor der
 * Entscheidung, damit das Wischen am Aufsetzpunkt beginnt.
 */
export class SwipeGate {
  readonly path: SwipePath = new SwipePath();
  verdict: GateVerdict = GateVerdict.UNDECIDED;
  /** Der Finger hat sich um ARM_DISTANCE vom Aufsetzpunkt entfernt. */
  armed: boolean = false;

  private armedAt: number = 0;
  private readonly startedAt: number;
  private readonly startX: number;
  private readonly startY: number;
  private readonly board: Board;
  private readonly visited: PlacedKey[] = [];

  constructor(board: Board, startKey: PlacedKey, x: number, y: number, t: number) {
    this.board = board;
    this.startX = x;
    this.startY = y;
    this.startedAt = t;
    this.path.add(x, y, t);
    this.visited.push(startKey);
  }

  /** Nimmt einen Berührungspunkt auf und liefert die aktuelle Entscheidung. */
  move(x: number, y: number, t: number): GateVerdict {
    if (this.verdict === GateVerdict.TAP || this.verdict === GateVerdict.ABORTED) {
      return this.verdict;
    }
    if (!this.path.add(x, y, t) || t - this.startedAt > MAX_SWIPE_MS) {
      this.verdict = this.verdict === GateVerdict.SWIPE ? GateVerdict.ABORTED : GateVerdict.TAP;
      return this.verdict;
    }
    if (this.verdict === GateVerdict.SWIPE) {
      return this.verdict;
    }
    const key: PlacedKey | undefined = this.board.hit(x, y);
    if (key !== undefined && letterCode(key) >= 0 && this.visited.indexOf(key) < 0) {
      this.visited.push(key);
    }
    if (!this.armed) {
      const dx: number = x - this.startX;
      const dy: number = y - this.startY;
      if (dx * dx + dy * dy < ARM_DISTANCE * ARM_DISTANCE) {
        return this.verdict;
      }
      this.armed = true;
      this.armedAt = t;
    }
    if (t - this.armedAt > DECIDE_WINDOW_MS) {
      this.verdict = GateVerdict.TAP;
    } else if (this.visited.length >= MIN_KEYS && this.path.length() >= MIN_PATH) {
      this.verdict = GateVerdict.SWIPE;
    }
    return this.verdict;
  }

  /** Von außen beenden, solange es offen ist (ein zweiter Finger kam dazu): Es bleibt ein Tippen. */
  cancel(): void {
    if (this.verdict === GateVerdict.UNDECIDED) {
      this.verdict = GateVerdict.TAP;
    }
  }

  /** Wie viele verschiedene Buchstabentasten der Finger bisher berührt hat (die Starttaste eingeschlossen). */
  distinctKeys(): number {
    return this.visited.length;
  }
}
