import { Log } from '../../common/Log';

/** Wer abgefangene Fehler entgegennimmt: Ort („Zeitgeber der Vorschläge“) und der Fehler selbst. */
export type FaultSink = (where: string, err: Error) => void;

const TAG: string = 'Schutz';
/** So viele Fehler schreibt Safe selbst ins Protokoll, wenn niemand sie entgegennimmt; danach schweigt es. */
const MAX_OWN_LOGS: number = 5;

/**
 * Fehlergrenze der Tastatur (Teil 32). Eine Ausnahme, die ein Rückruf des Systems, ein Zeitgeber oder eine Berührung
 * auslöst und die niemand abfängt, beendet den Tastaturprozess; das System startet ihn neu, und für den Nutzer sieht es aus,
 * als schlösse und öffnete sich die Tastatur von selbst. Alles, was die Tastatur an solche Einstiegspunkte hängt, läuft deshalb
 * über Safe.run oder Safe.later: Die Ausnahme bleibt dort, wird gemeldet (der CrashGuard trägt sich als Empfänger ein, vermerkt sie
 * in der Fehlerdatei und räumt Berührungen und Anzeigen ab), und die Tastatur arbeitet weiter.
 */
export class Safe {
  private static sink: FaultSink | undefined = undefined;
  private static ownLogs: number = 0;

  /** Trägt den Empfänger ein; undefined meldet ihn ab. Es gibt höchstens einen. */
  static setSink(sink: FaultSink | undefined): void {
    Safe.sink = sink;
  }

  /** Führt action aus. Eine Ausnahme wird gemeldet und nicht weitergereicht. */
  static run(where: string, action: () => void): void {
    try {
      action();
    } catch (e) {
      Safe.report(where, e as Error);
    }
  }

  /** Wie setTimeout, aber eine Ausnahme im Rückruf bleibt im Rückruf. Die Kennung gilt für clearTimeout. */
  static later(where: string, action: () => void, ms: number): number {
    return setTimeout((): void => {
      Safe.run(where, action);
    }, ms);
  }

  /** Meldet einen Fehler an den Empfänger. Das Melden selbst wirft nie. */
  static report(where: string, err: Error): void {
    const sink: FaultSink | undefined = Safe.sink;
    if (sink !== undefined) {
      try {
        sink(where, err);
        return;
      } catch (e) {
        // Der Empfänger darf nicht an dem scheitern, was er schützt; dann bleibt das Protokoll.
        Safe.logOwn(where, e as Error);
        return;
      }
    }
    Safe.logOwn(where, err);
  }

  private static logOwn(where: string, err: Error): void {
    if (Safe.ownLogs >= MAX_OWN_LOGS) {
      return;
    }
    Safe.ownLogs++;
    Log.fail(TAG, `Fehler in „${where}“ abgefangen`, err);
  }
}
