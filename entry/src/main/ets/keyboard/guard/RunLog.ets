import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';

/** Name der Datei mit dem Lebenslauf der Tastatur: wie oft sie gestartet wurde und wie oft sie ohne sauberes Ende aufhörte. */
export const RUN_FILE: string = 'lauf.json';
/** Das „zuletzt gesehen“ wird höchstens so oft geschrieben (Millisekunden). */
export const RUN_ALIVE_GAP_MS: number = 5000;
/** So lang darf der Cursorbericht höchstens sein (Zeichen). */
const MAX_CURSOR_NOTE: number = 300;
/** So lang darf der Bericht zum SMS-Ereignis höchstens sein (Zeichen). */
const MAX_SMS_NOTE: number = 300;
/** So lang darf der Bericht zum Anwenden der Eingaben im Feld höchstens sein (Zeichen). */
const MAX_EDIT_NOTE: number = 300;
/** So lang darf der Bericht des Cursor-Tests höchstens sein (Zeichen). */
const MAX_PROBE_NOTE: number = 1000;

const FORMAT_NAME: string = 'tasta-lauf';
const TAG: string = 'Lauf';

class RunJson {
  format: string = '';
  starts: number = 0;
  unclean: number = 0;
  lastStart: number = 0;
  lastUnclean: number = 0;
  alive: number = 0;
  running: boolean = false;
  /** So oft kam der Zeitgeber der Tastatur seit dem Löschen mehr als STALL_MIN_MS zu spät (Teil 32). */
  stalls: number = 0;
  /** Die längste solche Verspätung in Millisekunden. */
  worstStall: number = 0;
  /** Wann die längste Verspätung vorkam. */
  worstStallAt: number = 0;
  /** Was der Cursorweg im zuletzt bewegten Feld erfahren hat (Zeit je Schritt, Meldung, direktes Setzen; nie Text; Teil 33). */
  cursor: string = '';
  /** Wann das war. */
  cursorAt: number = 0;
  /** Was beim Abonnieren und Auswerten des Ereignisses „SMS empfangen“ geschah (nie Inhalt; Teil 35). */
  sms: string = '';
  smsAt: number = 0;
  /** Wie schnell das zuletzt benutzte Feld Eingaben anwendet und wie „. “ hinausging (nie Text; Teil 36). */
  edit: string = '';
  editAt: number = 0;
  /** Was der Cursor-Test im Feld gemessen hat (Zeiten der Aufrufe, nie Text; Teil 45). */
  probe: string = '';
  probeAt: number = 0;
}

/** Der Lebenslauf, wie ihn die Einstellungs-App anzeigt (alle Zeiten in Millisekunden seit 1970; 0 heißt „nie“). */
export class RunNote {
  /** So oft hat das System die Tastatur seit dem Löschen des Vermerks gestartet. */
  readonly starts: number;
  /** So oft endete ein Lauf, ohne dass die Tastatur sauber beendet wurde (kein onDestroy). */
  readonly unclean: number;
  readonly lastStart: number;
  /** Wann die Tastatur zuletzt noch lebte, bevor ein Lauf ohne sauberes Ende aufhörte (ungefähr, auf wenige Sekunden). */
  readonly lastUnclean: number;
  /** Läuft die Tastatur gerade (der Lauf ist noch nicht beendet)? */
  readonly running: boolean;
  /** So oft war der Tastaturprozess länger als eine Sekunde blockiert (der Zeitgeber kam verspätet). */
  readonly stalls: number;
  /** Die längste solche Blockade in Millisekunden und wann sie war. */
  readonly worstStall: number;
  readonly worstStallAt: number;
  /** Was der Cursorweg im zuletzt bewegten Feld erfahren hat (leer: noch nie) und wann. */
  readonly cursor: string;
  readonly cursorAt: number;
  /** Was mit dem Ereignis „SMS empfangen“ geschah (leer: noch nie) und wann. */
  readonly sms: string;
  readonly smsAt: number;
  /** Wie das zuletzt benutzte Feld Eingaben anwendet (leer: noch nie) und wann. */
  readonly edit: string;
  readonly editAt: number;
  /** Was der Cursor-Test zuletzt gemessen hat (leer: noch nie) und wann. */
  readonly probe: string;
  readonly probeAt: number;

  constructor(starts: number, unclean: number, lastStart: number, lastUnclean: number, running: boolean, stalls: number = 0,
    worstStall: number = 0, worstStallAt: number = 0, cursor: string = '', cursorAt: number = 0, sms: string = '',
    smsAt: number = 0, edit: string = '', editAt: number = 0, probe: string = '', probeAt: number = 0) {
    this.starts = starts;
    this.unclean = unclean;
    this.lastStart = lastStart;
    this.lastUnclean = lastUnclean;
    this.running = running;
    this.stalls = stalls;
    this.worstStall = worstStall;
    this.worstStallAt = worstStallAt;
    this.cursor = cursor;
    this.cursorAt = cursorAt;
    this.sms = sms;
    this.smsAt = smsAt;
    this.edit = edit;
    this.editAt = editAt;
    this.probe = probe;
    this.probeAt = probeAt;
  }
}

/**
 * Lebenslauf der Tastatur (Teil 32). Wenn sich die Tastatur „von selbst“ schließt und öffnet, gibt es drei mögliche Gründe,
 * und von außen sieht man keinen Unterschied: Das System beendet den Prozess (Fehler, Speicher, Hänger), das System startet die
 * Erweiterung sauber neu, oder der Prozess läuft weiter und nur das Eingabefeld wechselt (die App holt den Fokus neu). Beim Start
 * schreibt die Tastatur „läuft“ in eine kleine Datei, beim sauberen Ende (onDestroy) „beendet“. Findet der nächste Start noch
 * „läuft“ vor, ist der Prozess ohne sauberes Ende verschwunden; die Zahl und der Zeitpunkt stehen auf der Entwickler-Seite.
 * Dazwischen vermerkt die Tastatur bei jedem Feldwechsel (höchstens alle RUN_ALIVE_GAP_MS), dass sie noch lebt. Die Datei
 * enthält nur Zähler und Zeiten.
 */
export class RunLog {
  private io: PersonalFileIo | undefined = undefined;
  private lastAliveAt: number = 0;
  private lastCursor: string = '';
  private lastSms: string = '';
  private lastEdit: string = '';

  /** Ein neuer Lauf beginnt (Tastatur wird erstellt). */
  begin(io: PersonalFileIo, now: number): void {
    this.io = io;
    const previous: RunJson | undefined = RunLog.read(io);
    const data: RunJson = RunLog.fresh(previous);
    if (previous !== undefined && previous.running) {
      data.unclean = previous.unclean + 1;
      data.lastUnclean = previous.alive > 0 ? previous.alive : previous.lastStart;
    }
    data.starts = (previous === undefined ? 0 : previous.starts) + 1;
    data.lastStart = now;
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /** Die Tastatur lebt noch (bei Feldbeginn und Feldende); schreibt höchstens alle RUN_ALIVE_GAP_MS. */
  alive(now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || now - this.lastAliveAt < RUN_ALIVE_GAP_MS) {
      return;
    }
    this.lastAliveAt = now;
    const existing: RunJson | undefined = RunLog.read(io);
    // Hat jemand die Datei gelöscht (Entwickler-Seite), beginnt sie mit diesem Lauf von vorn.
    const data: RunJson = RunLog.fresh(existing);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.alive = now;
    data.running = true;
    this.save(data);
  }

  /** Der Zeitgeber der Tastatur kam um lateMs zu spät: Der Prozess war so lange blockiert. */
  noteStall(lateMs: number, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return;
    }
    const existing: RunJson | undefined = RunLog.read(io);
    const data: RunJson = existing !== undefined ? existing : RunLog.fresh(undefined);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.stalls++;
    if (lateMs > data.worstStall) {
      data.worstStall = Math.round(lateMs);
      data.worstStallAt = now;
    }
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /**
   * Was der Cursorweg im Feld erfahren hat, das eben endet (Teil 33): Zeit je Schritt, ob das Feld seine Cursorstelle meldet, ob sich
   * die Stelle direkt setzen lässt. Steht auf der Entwickler-Seite; so lässt sich in EasyAbroad und Droitong sehen, warum der Cursor
   * dort langsam ist, ohne das Protokoll zu lesen. Leere und unveränderte Berichte werden nicht geschrieben.
   */
  noteCursor(text: string, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || text.length === 0 || text === this.lastCursor) {
      return;
    }
    this.lastCursor = text;
    const existing: RunJson | undefined = RunLog.read(io);
    const data: RunJson = existing !== undefined ? existing : RunLog.fresh(undefined);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.cursor = text.substring(0, MAX_CURSOR_NOTE);
    data.cursorAt = now;
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /**
   * Was mit dem Ereignis „SMS empfangen“ geschah (Teil 35): abonniert oder nicht und warum, was ein Ereignis mitbrachte (Namen und
   * Art der Parameter), ob ein Code erkannt wurde. Nie der Inhalt der SMS. Leere und unveränderte Berichte werden nicht
   * geschrieben.
   */
  noteSms(text: string, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || text.length === 0 || text === this.lastSms) {
      return;
    }
    this.lastSms = text;
    const existing: RunJson | undefined = RunLog.read(io);
    const data: RunJson = existing !== undefined ? existing : RunLog.fresh(undefined);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.sms = text.substring(0, MAX_SMS_NOTE);
    data.smsAt = now;
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /**
   * Wie das Feld, das eben endet, die Eingaben der Tastatur anwendet (Teil 36): nach wie vielen Millisekunden sie im Feld erscheinen,
   * ob Leerzeichen zurückgehalten werden und wie oft „. “ als ein Schritt oder als zwei hinausging. Steht auf der Entwickler-Seite;
   * so lässt sich in EasyAbroad und Droitong sehen, ob die Doppel-Leertaste dort in einem Schritt geht. Nur Zahlen und feste Wörter.
   * Leere und unveränderte Berichte werden nicht geschrieben.
   */
  noteEdit(text: string, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || text.length === 0 || text === this.lastEdit) {
      return;
    }
    this.lastEdit = text;
    const existing: RunJson | undefined = RunLog.read(io);
    const data: RunJson = existing !== undefined ? existing : RunLog.fresh(undefined);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.edit = text.substring(0, MAX_EDIT_NOTE);
    data.editAt = now;
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /**
   * Der Bericht des Cursor-Tests (Teil 45): wie lange das Feld für Lesen, Setzen und Schritte des Cursors braucht und wann es sie
   * ausführt. Steht auf der Entwickler-Seite und im Bericht. Er überschreibt nur den Bericht des letzten Tests und wird anders als
   * die Zeile zum zuletzt bewegten Feld nicht beim Ende des Feldes ersetzt. Nur Zahlen und feste Wörter, nie Text aus dem Feld.
   */
  noteProbe(text: string, now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || text.length === 0) {
      return;
    }
    const existing: RunJson | undefined = RunLog.read(io);
    const data: RunJson = existing !== undefined ? existing : RunLog.fresh(undefined);
    if (existing === undefined) {
      data.starts = 1;
      data.lastStart = now;
    }
    data.probe = text.substring(0, MAX_PROBE_NOTE);
    data.probeAt = now;
    data.alive = now;
    data.running = true;
    this.lastAliveAt = now;
    this.save(data);
  }

  /** Die Tastatur wird sauber beendet. */
  end(now: number): void {
    const io: PersonalFileIo | undefined = this.io;
    this.io = undefined;
    if (io === undefined) {
      return;
    }
    const existing: RunJson | undefined = RunLog.read(io);
    if (existing === undefined) {
      return;
    }
    existing.alive = now;
    existing.running = false;
    this.save(existing, io);
  }

  /** Liest die Datei für die Einstellungs-App; undefined, wenn es sie nicht gibt oder sie nicht gültig ist. */
  static load(io: PersonalFileIo): RunNote | undefined {
    const data: RunJson | undefined = RunLog.read(io);
    if (data === undefined) {
      return undefined;
    }
    return new RunNote(data.starts, data.unclean, data.lastStart, data.lastUnclean, data.running, data.stalls, data.worstStall,
      data.worstStallAt, data.cursor, data.cursorAt, data.sms, data.smsAt, data.edit, data.editAt, data.probe, data.probeAt);
  }

  private static fresh(from: RunJson | undefined): RunJson {
    const data: RunJson = new RunJson();
    data.format = FORMAT_NAME;
    if (from !== undefined) {
      data.starts = from.starts;
      data.unclean = from.unclean;
      data.lastStart = from.lastStart;
      data.lastUnclean = from.lastUnclean;
      data.stalls = from.stalls;
      data.worstStall = from.worstStall;
      data.worstStallAt = from.worstStallAt;
      data.cursor = from.cursor;
      data.cursorAt = from.cursorAt;
      data.sms = from.sms;
      data.smsAt = from.smsAt;
      data.edit = from.edit;
      data.editAt = from.editAt;
      data.probe = from.probe;
      data.probeAt = from.probeAt;
    }
    return data;
  }

  private static read(io: PersonalFileIo): RunJson | undefined {
    const text: string | undefined = io.read();
    if (text === undefined) {
      return undefined;
    }
    try {
      const data: RunJson | null = JSON.parse(text) as RunJson | null;
      if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME || typeof data.starts !== 'number' ||
        typeof data.unclean !== 'number' || typeof data.lastStart !== 'number' || typeof data.lastUnclean !== 'number' ||
        typeof data.alive !== 'number' || typeof data.running !== 'boolean') {
        return undefined;
      }
      const out: RunJson = new RunJson();
      out.format = FORMAT_NAME;
      out.starts = Math.max(0, Math.floor(data.starts));
      out.unclean = Math.max(0, Math.floor(data.unclean));
      out.lastStart = Math.max(0, data.lastStart);
      out.lastUnclean = Math.max(0, data.lastUnclean);
      out.alive = Math.max(0, data.alive);
      out.running = data.running;
      // Die Felder zu den Blockaden kamen später dazu; fehlen sie, gilt 0.
      out.stalls = typeof data.stalls === 'number' ? Math.max(0, Math.floor(data.stalls)) : 0;
      out.worstStall = typeof data.worstStall === 'number' ? Math.max(0, data.worstStall) : 0;
      out.worstStallAt = typeof data.worstStallAt === 'number' ? Math.max(0, data.worstStallAt) : 0;
      // Der Cursorbericht kam mit Teil 33 dazu; fehlt er, bleibt er leer.
      out.cursor = typeof data.cursor === 'string' ? data.cursor.substring(0, MAX_CURSOR_NOTE) : '';
      out.cursorAt = typeof data.cursorAt === 'number' ? Math.max(0, data.cursorAt) : 0;
      // Der Bericht zum SMS-Ereignis kam mit Teil 35 dazu; fehlt er, bleibt er leer.
      out.sms = typeof data.sms === 'string' ? data.sms.substring(0, MAX_SMS_NOTE) : '';
      out.smsAt = typeof data.smsAt === 'number' ? Math.max(0, data.smsAt) : 0;
      // Der Bericht zum Anwenden der Eingaben kam mit Teil 36 dazu; fehlt er, bleibt er leer.
      out.edit = typeof data.edit === 'string' ? data.edit.substring(0, MAX_EDIT_NOTE) : '';
      out.editAt = typeof data.editAt === 'number' ? Math.max(0, data.editAt) : 0;
      // Der Bericht des Cursor-Tests kam mit Teil 45 dazu; fehlt er, bleibt er leer.
      out.probe = typeof data.probe === 'string' ? data.probe.substring(0, MAX_PROBE_NOTE) : '';
      out.probeAt = typeof data.probeAt === 'number' ? Math.max(0, data.probeAt) : 0;
      return out;
    } catch (e) {
      Log.warn(TAG, `Lebenslauf nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }

  private save(data: RunJson, target?: PersonalFileIo): void {
    const io: PersonalFileIo | undefined = target !== undefined ? target : this.io;
    if (io !== undefined && !io.write(JSON.stringify(data))) {
      Log.warn(TAG, 'Lebenslauf nicht schreibbar');
    }
  }
}
