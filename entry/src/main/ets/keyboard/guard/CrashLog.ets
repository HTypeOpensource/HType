import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';

/** Name der Datei mit dem letzten abgefangenen Fehler der Tastatur (nur Fehlertext und Zeit, nie getippter Text). */
export const CRASH_FILE: string = 'fehler.json';
/** So viele Zeichen des Fehlertextes (Meldung und Aufrufkette) werden höchstens aufbewahrt. */
export const CRASH_MAX_CHARS: number = 1200;
/** Kommen in CRASH_WINDOW_MS mehr Fehler als das, gibt die Tastatur das Abfangen auf (siehe CrashLog.note). */
export const CRASH_BURST: number = 12;
export const CRASH_WINDOW_MS: number = 10000;

const FORMAT_NAME: string = 'tasta-fehler';

class CrashJson {
  format: string = '';
  at: number = 0;
  count: number = 0;
  message: string = '';
}

/** Der letzte abgefangene Fehler, wie ihn die Einstellungs-App anzeigt. */
export class CrashNote {
  /** Zeitpunkt des letzten Fehlers (Millisekunden seit 1970). */
  readonly at: number;
  /** So viele Fehler hat die Tastatur seit dem letzten Löschen der Datei abgefangen. */
  readonly count: number;
  readonly message: string;

  constructor(at: number, count: number, message: string) {
    this.at = at;
    this.count = count;
    this.message = message;
  }
}

/**
 * Merkt sich den letzten Fehler, den die Tastatur abgefangen hat, in einer kleinen Datei. Ohne Abfangen beendet eine
 * unerwartete Ausnahme den Tastaturprozess; das System startet ihn neu, und für den Nutzer schließt und öffnet sich die
 * Tastatur „einfach so“. Mit der Datei lässt sich nachträglich sehen, was passiert ist. Der Fehlertext stammt vom Laufzeitsystem
 * (Meldung und Aufrufkette); die Tastatur schreibt nie getippten Text hinein.
 */
export class CrashLog {
  private io: PersonalFileIo | undefined = undefined;
  private total: number = 0;
  private recent: number[] = [];

  attach(io: PersonalFileIo): void {
    this.io = io;
    const stored: CrashNote | undefined = CrashLog.load(io);
    this.total = stored === undefined ? 0 : stored.count;
  }

  /**
   * Vermerkt einen Fehler. Ergebnis: wahr, solange weiter abgefangen werden soll. Häufen sich die Fehler (mehr als
   * CRASH_BURST in CRASH_WINDOW_MS), steckt die Tastatur in einer Schleife; dann ist ein sauberer Neustart durch das
   * System besser als ein Prozess, der nur noch Fehler wirft, und das Ergebnis ist falsch.
   */
  note(message: string, now: number): boolean {
    this.total++;
    const kept: number[] = [];
    for (let i: number = 0; i < this.recent.length; i++) {
      if (now - this.recent[i] < CRASH_WINDOW_MS) {
        kept.push(this.recent[i]);
      }
    }
    kept.push(now);
    this.recent = kept;
    const io: PersonalFileIo | undefined = this.io;
    // Mitten in einer Fehlerschleife wird nicht bei jedem Fehler geschrieben (jeder Schreibvorgang kostet Zeit im
    // Tastaturprozess); die ersten CRASH_BURST Fehler jedes Zeitfensters sind vermerkt, das genügt zur Diagnose.
    if (io !== undefined && kept.length <= CRASH_BURST) {
      const data: CrashJson = new CrashJson();
      data.format = FORMAT_NAME;
      data.at = now;
      data.count = this.total;
      data.message = message.length > CRASH_MAX_CHARS ? message.substring(0, CRASH_MAX_CHARS) : message;
      io.write(JSON.stringify(data));
    }
    return kept.length <= CRASH_BURST;
  }

  /** Liest die Datei; undefined, wenn es sie nicht gibt oder sie nicht gültig ist. */
  static load(io: PersonalFileIo): CrashNote | undefined {
    const text: string | undefined = io.read();
    if (text === undefined) {
      return undefined;
    }
    try {
      const data: CrashJson | null = JSON.parse(text) as CrashJson | null;
      if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME || typeof data.at !== 'number' ||
        typeof data.count !== 'number' || typeof data.message !== 'string') {
        return undefined;
      }
      return new CrashNote(data.at, Math.max(0, Math.floor(data.count)), data.message.substring(0, CRASH_MAX_CHARS));
    } catch (e) {
      Log.warn('Schutz', `Fehlerdatei nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }
}
