import { Safe } from './guard/Safe';
/** Wartezeit bis zur ersten Wiederholung, wenn eine Taste gehalten wird. */
export const REPEAT_FIRST_MS: number = 380;
/** Abstand der ersten Wiederholungen. */
export const REPEAT_SLOW_MS: number = 70;
/** Abstand, nachdem die Taste eine Weile gehalten wurde. */
export const REPEAT_FAST_MS: number = 36;
/** Nach so vielen Wiederholungen wird schneller wiederholt. */
export const REPEAT_FAST_AFTER: number = 12;

/**
 * Wiederholt eine Aktion, solange eine Taste gehalten wird (Pfeiltasten der Bearbeitungsfläche). Der erste Schritt
 * geschieht beim Aufsetzen und gehört dem Aufrufer; start() sorgt nur für die Wiederholungen danach.
 */
export class KeyRepeater {
  private timer: number = -1;
  private count: number = 0;
  private action: (() => void) | undefined = undefined;

  /** Läuft gerade eine Wiederholung? */
  running(): boolean {
    return this.action !== undefined;
  }

  /** Beginnt zu wiederholen; eine laufende Wiederholung endet vorher. */
  start(action: () => void): void {
    this.stop();
    this.action = action;
    this.count = 0;
    this.timer = Safe.later('Tastenwiederholung', (): void => {
      this.tick();
    }, REPEAT_FIRST_MS);
  }

  /** Beendet die Wiederholung (Finger angehoben, Fläche geschlossen). */
  stop(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.action = undefined;
  }

  private tick(): void {
    const action: (() => void) | undefined = this.action;
    if (action === undefined) {
      return;
    }
    action();
    this.count++;
    const delay: number = this.count >= REPEAT_FAST_AFTER ? REPEAT_FAST_MS : REPEAT_SLOW_MS;
    this.timer = Safe.later('Tastenwiederholung', (): void => {
      this.tick();
    }, delay);
  }
}
