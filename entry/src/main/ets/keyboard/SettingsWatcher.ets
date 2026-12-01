import { Log } from '../common/Log';
import { Safe } from './guard/Safe';

/** So oft wird nachgesehen, ob die Einstellungs-App etwas geändert hat (nur solange ein Eingabefeld offen ist). */
export const SETTINGS_POLL_MS: number = 1000;
/** Kommt der Zeitgeber so viel später als geplant, war der Tastaturprozess in der Zwischenzeit blockiert (Teil 32). */
export const STALL_MIN_MS: number = 1500;
/** Noch längere Verspätungen sind kein Hänger, sondern ein angehaltener Prozess (Bildschirm aus); sie zählen nicht. */
export const STALL_MAX_MS: number = 6000;

/**
 * Sieht in festem Abstand nach, ob die Einstellungs-App die Einstellungsdatei geändert hat. Sie läuft nur, solange ein
 * Eingabefeld offen ist; sonst gibt es kein Nachsehen im Hintergrund. Bei jedem Schritt wird eine kleine Datei gelesen.
 *
 * Nebenbei misst er, wie spät sein eigener Zeitgeber kommt (Teil 32): Blockiert etwas den Tastaturprozess länger als eine
 * Sekunde, kommt der Zeitgeber entsprechend verspätet. Das System beendet einen Prozess, dessen Oberfläche sechs Sekunden hängt;
 * kürzere Hänger zeigen, dass es in diese Richtung geht. Ein Zeitgeber ohne eigene Arbeit kostet nichts extra.
 */
export class SettingsWatcher {
  private readonly check: () => void;
  private timer: number = -1;
  private active: boolean = false;
  private dueAt: number = 0;
  /** Wird mit der Verspätung in Millisekunden gerufen, wenn der Zeitgeber zwischen STALL_MIN_MS und STALL_MAX_MS zu spät kam. */
  onStall: ((lateMs: number) => void) | undefined = undefined;

  constructor(check: () => void) {
    this.check = check;
  }

  running(): boolean {
    return this.active;
  }

  start(): void {
    if (this.active) {
      return;
    }
    this.active = true;
    this.schedule();
  }

  stop(): void {
    this.active = false;
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private schedule(): void {
    this.dueAt = Date.now() + SETTINGS_POLL_MS;
    this.timer = Safe.later('Einstellungsabgleich', (): void => {
      this.timer = -1;
      if (!this.active) {
        return;
      }
      const late: number = Date.now() - this.dueAt;
      const stall: ((lateMs: number) => void) | undefined = this.onStall;
      if (stall !== undefined && late >= STALL_MIN_MS && late <= STALL_MAX_MS) {
        // Das Vermerken darf das Nachsehen nicht beenden.
        Safe.run('Hänger vermerken', (): void => {
          stall(late);
        });
      }
      try {
        this.check();
      } catch (e) {
        Log.fail('Einstellungen', 'Abgleich fehlgeschlagen', e as Error);
      }
      if (this.active) {
        this.schedule();
      }
    }, SETTINGS_POLL_MS);
  }
}
