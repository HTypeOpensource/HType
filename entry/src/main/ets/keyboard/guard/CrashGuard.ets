import { errorManager } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';
import { CrashLog } from './CrashLog';
import { Safe } from './Safe';

const TAG: string = 'Schutz';
const MAX_LOGGED: number = 3;

/**
 * Fängt Ausnahmen ab, die sonst den Tastaturprozess beenden würden (Teil 29, überarbeitet in Teil 32). Zwei Wege führen hierher:
 *
 * 1. Safe.run und Safe.later (Teil 32) umgeben die Rückrufe des Systems, die Berührungen und die Zeitgeber der Tastatur. Eine
 *    Ausnahme dort wird gemeldet, bevor sie jemand anderen erreicht; das ist der Normalfall.
 * 2. errorManager.on('error') fängt, was trotzdem durchkommt (zum Beispiel Fehler in der Oberfläche). Nach der Anmeldung eines
 *    Beobachters beendet das System den Prozess bei einer unbehandelten Ausnahme nicht mehr; die Referenz empfiehlt, danach
 *    selbst zu beenden. Die Tastatur tut das bewusst nicht: Sie räumt nur auf (laufende Berührungen, Vorschau), vermerkt den
 *    Fehler in fehler.json und arbeitet weiter, denn ein Neustart des Prozesses sähe für den Nutzer aus, als schlösse und
 *    öffnete sich die Tastatur von selbst. Häufen sich die Fehler (mehr als CRASH_BURST in CRASH_WINDOW_MS), meldet sie den
 *    Beobachter ab; der nächste ungefangene Fehler beendet den Prozess dann wie ohne Schutz, und das System startet die Tastatur
 *    frisch.
 */
export class CrashGuard {
  private readonly log: CrashLog = new CrashLog();
  private id: number = -1;
  private logged: number = 0;
  private recover: (() => void) | undefined = undefined;
  private started: boolean = false;
  /** Zahl der Fehler, die seit dem Start abgefangen wurden. */
  private total: number = 0;

  /** Meldet den Beobachter an. „recover“ bringt die Oberfläche nach einem Fehler in einen ruhigen Zustand. */
  start(io: PersonalFileIo, recover: () => void): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.log.attach(io);
    this.recover = recover;
    Safe.setSink((where: string, err: Error): void => {
      this.caught(`${where}: ${err.name}: ${err.message}${CrashGuard.stackOf(err)}`, false);
    });
    const observer: errorManager.ErrorObserver = {
      onUnhandledException: (message: string): void => {
        this.caught(message, true);
      }
    };
    try {
      this.id = errorManager.on('error', observer);
    } catch (e) {
      Log.fail(TAG, 'Fehlerbeobachter nicht anmeldbar', e as Error);
    }
  }

  /** Meldet alles ab: Safe hat danach keinen Empfänger mehr, der Beobachter des Systems ist weg. */
  stop(): void {
    this.started = false;
    this.recover = undefined;
    Safe.setSink(undefined);
    this.unregister();
  }

  /** Wie viele Fehler seit dem Start dieser Tastatur abgefangen wurden. */
  caughtCount(): number {
    return this.total;
  }

  private static stackOf(err: Error): string {
    const stack: string | undefined = err.stack;
    return stack !== undefined && stack.length > 0 ? `\n${stack}` : '';
  }

  private unregister(): void {
    const id: number = this.id;
    this.id = -1;
    if (id < 0) {
      return;
    }
    try {
      errorManager.off('error', id).catch((err: BusinessError): void => {
        Log.fail(TAG, 'Fehlerbeobachter nicht abmeldbar', err);
      });
    } catch (e) {
      Log.fail(TAG, 'Fehlerbeobachter nicht abmeldbar', e as Error);
    }
  }

  private caught(message: string, fromObserver: boolean): void {
    this.total++;
    if (this.logged < MAX_LOGGED) {
      this.logged++;
      Log.error(TAG, `Ausnahme abgefangen: ${message.substring(0, 300)}`);
    }
    let goOn: boolean = true;
    try {
      goOn = this.log.note(message, Date.now());
    } catch (e) {
      // Das Vermerken darf selbst nie scheitern lassen, was es schützen soll.
      Log.fail(TAG, 'Fehler nicht vermerkbar', e as Error);
    }
    const recover: (() => void) | undefined = this.recover;
    if (recover !== undefined) {
      try {
        recover();
      } catch (e) {
        Log.fail(TAG, 'Aufräumen nach einer Ausnahme fehlgeschlagen', e as Error);
      }
    }
    if (!goOn && fromObserver && this.id >= 0) {
      Log.error(TAG, 'Zu viele Ausnahmen in kurzer Zeit: Der Beobachter wird abgemeldet, das System startet die Tastatur neu');
      this.unregister();
    }
  }
}
