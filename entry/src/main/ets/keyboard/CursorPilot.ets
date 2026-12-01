import { inputMethodEngine } from '@kit.IMEKit';
import { Log } from '../common/Log';
import { Safe } from './guard/Safe';

const TAG: string = 'Cursor';
/** So lange soll eine Gruppe von Schritten im Feld höchstens dauern. */
const MAX_LAG_MS: number = 300;
/**
 * So lange soll das Feld an dem arbeiten, was sich beim Wischen ansammelt, ohne dass es mitkommt (der Rückstand). Der Cursor
 * läuft nach dem Loslassen höchstens so lange weiter; was darüber hinausgeht, verfällt.
 */
const OWED_LAG_MS: number = 300;
/** So viele Schritte schickt eine Gruppe und so viele stehen höchstens aus. */
const MAX_STEPS: number = 120;
/**
 * Solange die Zeit je Schritt unbekannt ist, geht zuerst nur diese Zahl Schritte hinaus (zum Messen). Teil 42: zwei statt sechs; in
 * EasyAbroad kommt jeder Schritt erst nach Sekunden an, und was einmal hinaus ist, lässt sich nicht zurückholen.
 */
const PROBE_STEPS: number = 2;
/** Ab so vielen Millisekunden je Schritt gilt ein Feld als langsam (zum Beispiel Apps in EasyAbroad und Droitong). */
export const SLOW_STEP_MS: number = 35;
/**
 * Teil 39: Ist der Schalter „träge Apps“ an und hat sich gezeigt, dass das Feld seine Cursorstelle nicht meldet, rechnet der
 * Pilot mit mindestens dieser Zeit je Schritt (solange das noch unbekannt ist, gilt wie bisher die kleine Messgruppe). Ohne Meldung sieht er nur die Antwort, und die kommt in EasyAbroad und Droitong
 * vermutlich sofort, lange bevor das Feld den Schritt anwendet.
 */
const ASSUMED_SLOW_STEP_MS: number = 100;
/** In langsamen Feldern muss der Finger weiter wandern: höchstens so viel mal die übliche Strecke je Zeichen. */
const MAX_GEAR: number = 4;
/** Je Millisekunde über dieser Zahl wächst die Strecke je Zeichen (Zeit je Schritt geteilt durch diese Zahl, mindestens 1). */
const GEAR_BASE_MS: number = 40;
/** So lange wartet der Pilot auf die Antwort zu einer Gruppe von Schritten, zum Setzen und zum Lesen der Stelle. */
const BATCH_TIMEOUT_MS: number = 2500;
/**
 * Teil 41: Die erste Gruppe in einem Feld (Zeit je Schritt noch unbekannt) wartet nur so lange auf die Antwort. In EasyAbroad kommt auf
 * einen Schritt 2,5 s lang keine Antwort; früher wartete der Pilot jedes Mal die vollen 2,5 s, bevor er etwas anderes versuchte.
 */
const PROBE_TIMEOUT_MS: number = 400;
/**
 * Teil 42: So lange wartet der Pilot höchstens darauf, dass das Feld die zuletzt abgeschickten Schritte beantwortet, bevor er weitere
 * schickt (nur in langsamen Feldern). Schritte, die sich im Feld überholen oder stapeln, kommen sonst teils nicht an („viele werden nicht
 * registriert“).
 */
const LATE_WAIT_MS: number = 8000;
/** Teil 42: So viele Pfeilklicks stehen höchstens aus (jeder Klick zählt; nur das Wischen darf verfallen). */
const EXACT_MAX: number = 60;
/** Teil 42: So oft darf das Lesen der Stelle scheitern, solange Schritte ausstehen, bevor das als Urteil über das Feld gilt. */
const BUSY_READS_MAX: number = 3;
const SET_TIMEOUT_MS: number = 1200;
/**
 * Teil 43: In Feldern, in denen ein Schritt Sekunden braucht (EasyAbroad: etwa 5 s), antwortet vermutlich auch das Setzen der Stelle
 * spät. Mit 1,2 s Geduld gab der Pilot dort auf und blieb bei Schritten (ein Zeichen je 5 s). In so einem Feld wartet er länger.
 */
const PATIENT_SET_MS: number = 8000;
const PATIENT_READ_MS: number = 4000;
const READ_TIMEOUT_MS: number = 700;
/** Das Lesen der Stelle über den Text vor dem Cursor (getForward mit großer Länge): So lange wartet der Pilot auf den Text. */
const READ_TEXT_TIMEOUT_MS: number = 1200;
/**
 * Teil 41: So viele Zeichen verlangt der Pilot höchstens vom Text vor dem Cursor, um daraus die Stelle abzuleiten (die Länge des Textes
 * vor dem Cursor ist die Stelle). Kommt genau so viel zurück, ist der Text vermutlich abgeschnitten, und das Ergebnis gilt nicht.
 */
const CARET_TEXT_MAX: number = 20000;
/**
 * Ab dieser Zeit je Schritt lohnt sich das direkte Setzen schon für einen einzigen Schritt (statt ab ABSOLUTE_MIN_STEPS): Ein Schritt
 * kostet dann Sekunden, das Setzen mit Lesen nur wenige Aufrufe, die in solchen Feldern schnell antworten (Einfügen und Lesen des Textes).
 */
const SLOW_SINGLE_MS: number = 400;
/**
 * So lange hält ein Cursorauftrag die Warteschlange höchstens an: in schnellen Feldern kurz; in langsamen Feldern so lange, wie
 * der Rückstand zum Abarbeiten braucht (Schritte, die der Pilot noch schuldet, würden sonst hinter dem nächsten Buchstaben ankommen).
 * Das direkte Setzen besteht aus Lesen, Setzen und Lesen.
 */
const WAIT_STEPS_MS: number = 200;
const WAIT_ABSOLUTE_MS: number = 800;
const WAIT_RELATIVE_SLOW_MS: number = 1000;
/**
 * Das direkte Setzen besteht aus bis zu drei Aufrufen nacheinander (Lesen, Setzen, Lesen); wenige Schritte gehen als Einzelschritte
 * schneller, denn sie laufen hintereinander in einer Gruppe hinaus. Erst ab dieser Zahl lohnt sich das direkte Setzen.
 */
const ABSOLUTE_MIN_STEPS: number = 4;
/** Ist die Stelle direkt gesetzt, kostet die Strecke nichts mehr; dann steht beliebig viel aus. */
const MAX_ABSOLUTE_OWED: number = 600;
/** So oft darf das Setzen der Stelle ohne Wirkung bleiben (beim Wandern nach links, also eindeutig), bevor es als unbrauchbar gilt. */
const NO_CHANGE_LIMIT: number = 2;
/** Nach rechts kann das Textende die Ursache sein; erst nach so vielen Fehlschlägen in Folge gilt das Setzen als unbrauchbar. */
const NO_CHANGE_RIGHT_LIMIT: number = 3;
/**
 * Meldungen des Feldes über die Cursorstelle (selectionChange): So lange wird auf die nächste gewartet, bis eine Gruppe als
 * „vom Feld angewandt“ gilt. Bei der ersten Gruppe, solange unbekannt ist, ob das Feld überhaupt meldet, etwas länger.
 */
const FIRST_EVENT_MS: number = 250;
const EVENT_IDLE_MIN_MS: number = 250;
const EVENT_IDLE_MAX_MS: number = 1000;
/** Nach so vielen Gruppen in Folge ohne jede Meldung gilt ein Feld, das schon einmal gemeldet hat, als stumm. */
const QUIET_TO_SILENT: number = 8;
/** Meldet ein stummes Feld doch wieder, gilt das nur, wenn es kurz nach einer Gruppe geschieht. */
const HEAL_WINDOW_MS: number = 3000;
/** So lange wartet das Setzen der Stelle auf die Meldung des Feldes, bevor die Stelle gelesen wird. */
const SET_EVENT_MS: number = 350;
const MAX_LOGGED: number = 4;
/** Teil 48 (gebündelte Modi): So viele Schritte gehen höchstens auf einmal hinaus, und so lange hält ein Cursorauftrag die Warteschlange an. */
const BUNDLE_MAX: number = 30;
const WAIT_BUNDLE_MS: number = 30;

/** Kann das Feld die Stelle des Cursors direkt setzen und wieder lesen? */
export enum AbsoluteMode {
  UNKNOWN = 0,
  PROVEN = 1,
  FAILED = 2
}

/** Meldet das Feld, wohin sich sein Cursor bewegt hat (Rückruf selectionChange)? */
export enum EventMode {
  UNKNOWN = 0,
  LIVE = 1,
  SILENT = 2
}

/** Auf welchem Weg der Pilot die Stelle des Cursors lesen kann (Teil 41). */
export enum ReadVia {
  UNKNOWN = 0,
  /** Über getTextIndexAtCursor. */
  INDEX = 1,
  /** Über die Länge des Textes vor dem Cursor (getForward), wenn getTextIndexAtCursor nicht geht. */
  TEXT = 2,
  /** Beides geht nicht. */
  NONE = 3
}

/**
 * Teil 48/49: Wie der Pilot den Cursor bewegt. Teil 48 machte die Arbeitsweise umschaltbar, weil die Wege bis Teil 47 in EasyAbroad und
 * Droitong nichts brachten; „Gebündelt“ lief dort einwandfrei. Teil 49 macht diesen Weg zum Standard.
 */
export enum CursorStyle {
  /** Der Weg bis Teil 47: Gruppen, Messen, Warten, Verwerfen, direktes Setzen. */
  CLASSIC = 0,
  /** Gebündelt, ohne jedes Lesen (auch die Tastatur fragt das Feld nicht nach seinem Text): der Weg, der in EasyAbroad funktionierte. */
  BUNDLED = 1,
  /** Standard ab Teil 49: Die Schritte gehen gebündelt hinaus, die Tastatur liest das Feld aber wie bisher (und gibt es von selbst auf, wenn es nicht antwortet). */
  STANDARD = 2
}

/** Ausgang eines Aufrufs an das Feld. */
enum Outcome {
  OK = 0,
  ERROR = 1,
  TIMEOUT = 2
}

function isHorizontal(direction: inputMethodEngine.Direction): boolean {
  return direction === inputMethodEngine.Direction.CURSOR_LEFT || direction === inputMethodEngine.Direction.CURSOR_RIGHT;
}

/** Vorzeichen waagerecht: rechts +1, links −1; senkrecht 0 (Zeilen ändern die Stelle um unterschiedlich viel). */
function horizontalSign(direction: inputMethodEngine.Direction): number {
  if (direction === inputMethodEngine.Direction.CURSOR_RIGHT) {
    return 1;
  }
  return direction === inputMethodEngine.Direction.CURSOR_LEFT ? -1 : 0;
}

/**
 * Bewegt den Cursor um mehrere Zeichen. Jeder Schritt ist ein eigener Aufruf an das Feld, und Apps mit langsamer Antwort
 * (EasyAbroad, Droitong, die Android-Umgebungen auf dem Huawei-Gerät) arbeiten die Aufrufe nacheinander ab: Wer 30 Zeichen weit
 * wischt, wartet dann 30 Antwortzeiten, und der Cursor läuft nach, wenn der Finger längst steht. Der Pilot sorgt dafür, dass das
 * Feld nie mehr Arbeit bekommt, als es in kurzer Zeit schafft:
 *
 * - Was beim Wischen zu bewegen ist, sammelt der Pilot als Rückstand („schuldet“) und schickt es in Gruppen hinaus. Er wartet auf
 *   die Gruppe, bevor die nächste folgt. Der Rückstand ist nach oben begrenzt (OWED_LAG_MS Arbeit des Feldes): Der Cursor läuft
 *   nach dem Loslassen höchstens so lange weiter, und was darüber hinausgeht, verfällt. Wandert der Finger zurück, hebt sich der
 *   Rückstand auf.
 * - Woran er merkt, dass das Feld mitkommt: an der Antwort auf die Aufrufe und an den Meldungen des Feldes über seine Cursorstelle
 *   (selectionChange). Die Antwort kommt in manchen Android-Umgebungen sofort, lange bevor das Feld den Schritt anwendet;
 *   dann verrät nur die Meldung, wie weit das Feld wirklich ist. Eine Gruppe gilt erst als fertig, wenn das Feld alle Schritte
 *   gemeldet hat (oder eine Weile nichts mehr meldet). Meldet ein Feld gar nicht, zählt nur die Antwort.
 * - Schnelle Felder: Alle Schritte gehen auf einmal hinaus, wie bisher. Solange die Zeit je Schritt unbekannt ist, geht zuerst
 *   eine kleine Gruppe hinaus; ihre Dauer ergibt die Zeit je Schritt.
 * - Langsame Felder, die „Auswahl setzen“ und „Stelle lesen“ können: Die Stelle wird mit einem Aufruf gesetzt
 *   (selectByRange mit gleichem Anfang und Ende) und danach gelesen (getTextIndexAtCursor); das ist unabhängig von der Zahl
 *   der Zeichen. Die Schnittstelle sagt nicht, was Anfang gleich Ende bedeutet, und „gesendet“ heißt nicht „angewandt“. Darum
 *   zählt nur, was das Lesen oder die Meldung des Feldes danach zeigt: Bleibt die Stelle beim Wandern nach links zweimal
 *   unverändert oder lässt sie sich nicht lesen, bleibt es in dieser Eingabesitzung bei den Schritten.
 * - Langsame Felder ohne direktes Setzen: Die Strecke, die der Finger je Zeichen zurücklegen muss, wächst mit der Zeit je Schritt
 *   (gearing), damit Finger und Cursor zusammenbleiben, statt dass der Finger weit voraus ist und der Rest verfällt.
 *
 * Die gelesene Stelle wird nur wiederverwendet, solange der Text unverändert blieb (epoch).
 */
export class CursorPilot {
  /** Zähler der Änderungen am Text und der Cursorbewegungen von außen; ändert er sich, ist die gelesene Stelle ungültig. */
  epoch: (() => number) | undefined = undefined;

  /** Gilt gerade der Schalter „träge Apps“? Wird von der Eingabe-Schicht gesetzt (Teil 39). */
  slowFields: (() => boolean) | undefined = undefined;

  /** Teil 48: Die Arbeitsweise; sie gehört der Eingabe-Schicht und bleibt über Sitzungen hinweg. Die Tastatur setzt ab Teil 49 „Standard“. */
  style: CursorStyle = CursorStyle.CLASSIC;

  /** Zählt Schritte, die verfielen, weil das Feld sie nicht schnell genug abarbeitet (für Protokoll und Tests). */
  droppedSteps: number = 0;
  /** Zählt Aufrufe zum direkten Setzen der Stelle. */
  absoluteSets: number = 0;
  /** Zählt einzelne Schritt-Aufrufe. */
  relativeCalls: number = 0;
  /** Zählt Gruppen von Einzelschritten. */
  batches: number = 0;
  /** Zählt Schritte, die das Feld über die Meldungen seiner Cursorstelle bestätigt hat. */
  confirmedSteps: number = 0;
  /** Die längste Dauer einer Gruppe von der Abgabe bis zur letzten Bestätigung (Millisekunden). */
  worstBatchMs: number = 0;

  private generation: number = 0;
  private stepMs: number = 0;
  private mode: AbsoluteMode = AbsoluteMode.UNKNOWN;
  private events: EventMode = EventMode.UNKNOWN;
  private noChange: number = 0;
  private noChangeRight: number = 0;
  private caret: number = -1;
  private caretEpoch: number = -1;
  private logged: number = 0;
  /** Was der Cursor waagerecht (rechts +) und senkrecht (unten +) noch zu bewegen hat. */
  private owedH: number = 0;
  private owedV: number = 0;
  private client: inputMethodEngine.InputClient | undefined = undefined;
  private worker: Promise<void> | undefined = undefined;
  private workerId: number = 0;
  /** Einzelschritte, die abgeschickt wurden, und davon die, die das Feld gemeldet hat. */
  private sentTotal: number = 0;
  private seenTotal: number = 0;
  private batchSign: number = 0;
  private waiter: (() => void) | undefined = undefined;
  private quiet: number = 0;
  private lastBatchAt: number = 0;
  private lastBatchSign: number = 0;
  private lastConfirmAt: number = 0;
  private eventCount: number = 0;
  private eventCaret: number = -1;
  private caretWaiter: (() => void) | undefined = undefined;
  /** Teil 41: Weg zum Lesen der Stelle, Grund des Aufgebens und die späteste Antwort auf Schritte (für den Bericht). */
  private readVia: ReadVia = ReadVia.UNKNOWN;
  private failReason: string = '';
  private answerMs: number = -1;
  private answerSteps: number = 0;
  /** Teil 42: Schritte, die das Feld noch nicht beantwortet hat, und wer darauf wartet. */
  private unanswered: number = 0;
  private answerWaiter: (() => void) | undefined = undefined;
  /** Teil 42: Wie viele der aufstehenden Schritte Pfeilklicks sind (waagerecht, senkrecht); sie verfallen nicht. */
  private exactH: number = 0;
  private exactV: number = 0;
  /** Teil 42: Dauer des letzten Lesens der Stelle und des letzten Setzens (Millisekunden, −1: noch keines) und Fehlschläge beim Lesen, während Schritte ausstanden. */
  private readMs: number = -1;
  private setMs: number = -1;
  private readBusy: number = 0;
  /** Teil 43: Eine Gruppe von Schritten blieb in der Wartezeit ohne Antwort (das Feld ist träge, auch wenn die Zeit je Schritt klein errechnet wird). */
  private probeTimedOut: boolean = false;
  /** Teil 48 (Gebündelt): Die letzte Menge Schritte, ihre Antworten und wann die erste und die letzte kam (Millisekunden nach dem Abschicken). */
  private bundleSent: number = 0;
  private bundleAnswered: number = 0;
  private bundleFirstMs: number = -1;
  private bundleLastMs: number = -1;
  private bundleRefused: number = 0;
  private bundleMax: number = 0;

  /** Neue Eingabesitzung: Messwerte und gelesene Stelle verfallen, ebenso was sich über das direkte Setzen herausstellte. */
  attach(): void {
    this.reset();
  }

  detach(): void {
    this.reset();
  }

  get absoluteMode(): AbsoluteMode {
    return this.mode;
  }

  /** Meldet das Feld seine Cursorstelle? (Unbekannt, solange noch keine Gruppe ausgewertet wurde.) */
  get eventMode(): EventMode {
    return this.events;
  }

  /** Auf welchem Weg die Stelle des Cursors gelesen wird (Teil 41). */
  get caretReadVia(): ReadVia {
    return this.readVia;
  }

  /** Geschätzte Dauer eines Schrittes in Millisekunden (0: noch nicht gemessen). */
  get stepEstimateMs(): number {
    return this.stepMs;
  }

  /** Angenommene Zeit je Schritt, solange feststeht, dass das Feld nichts meldet, und der Schalter „träge Apps“ an ist (sonst 0). */
  private get assumedMs(): number {
    if (this.events !== EventMode.SILENT || this.slowFields === undefined || !this.slowFields()) {
      return 0;
    }
    return ASSUMED_SLOW_STEP_MS;
  }

  /** Teil 43: Braucht das Feld Sekunden (Schritt ohne Antwort in der Wartezeit oder 400 ms und mehr je Schritt)? Dann gilt mehr Geduld. */
  private get patient(): boolean {
    return this.step >= SLOW_SINGLE_MS || this.probeTimedOut;
  }

  /** Die Zeit je Schritt, mit der der Pilot plant: das Gemessene, mindestens die angenommene. */
  private get step(): number {
    return Math.max(this.stepMs, this.assumedMs);
  }

  /** Gehen die Schritte gebündelt hinaus (Standard und Gebündelt) statt in Gruppen mit Messen und Warten (Alt)? */
  private get bundles(): boolean {
    return this.style !== CursorStyle.CLASSIC;
  }

  /** So lange hält ein Cursorauftrag die Warteschlange höchstens an. */
  get waitMs(): number {
    if (this.bundles) {
      return WAIT_BUNDLE_MS;
    }
    if (this.step < SLOW_STEP_MS) {
      return WAIT_STEPS_MS;
    }
    return this.mode === AbsoluteMode.FAILED ? WAIT_RELATIVE_SLOW_MS : WAIT_ABSOLUTE_MS;
  }

  /**
   * Wie viel mal die übliche Strecke der Finger je Zeichen wandern muss: 1 in schnellen Feldern und wenn die Stelle direkt gesetzt
   * wird; sonst wächst sie mit der Zeit je Schritt (bis MAX_GEAR), damit der Cursor dem Finger folgen kann.
   */
  get gearing(): number {
    if (this.bundles || this.mode === AbsoluteMode.PROVEN || this.step < SLOW_STEP_MS) {
      return 1;
    }
    return Math.min(MAX_GEAR, Math.max(1, this.step / GEAR_BASE_MS));
  }

  /** Arbeitet der Pilot noch (oder erwartet er Meldungen des Feldes zu abgeschickten Schritten)? */
  get active(): boolean {
    return this.worker !== undefined || this.sentTotal > this.seenTotal;
  }

  /** Ein Satz für die Entwickler-Seite: was der Pilot in diesem Feld erfahren hat. Leer, wenn er nichts bewegt hat. */
  describe(): string {
    if (this.batches === 0 && this.absoluteSets === 0) {
      return '';
    }
    if (this.bundles) {
      const name: string = this.style === CursorStyle.BUNDLED ? 'Gebündelt, ohne Lesen' : 'Standard, gebündelt';
      // Nur Zahlen, Buchstaben, Leerzeichen, Kommas und Klammern (der Bericht darf nichts anderes enthalten).
      return `Modus ${name}, ${this.relativeCalls} Schritte in ${this.batches} Mengen (größte ${this.bundleMax}, ${this.droppedSteps} verworfen), ` +
        `die letzte Menge ${this.bundleSent} Schritte, ${this.bundleAnswered} beantwortet, ${this.bundleRefused} abgelehnt, erste Antwort ` +
        `${this.bundleFirstMs < 0 ? 'keine' : `nach ${this.bundleFirstMs} ms`}, letzte ${this.bundleLastMs < 0 ? 'keine' : `nach ${this.bundleLastMs} ms`}`;
    }
    return 'Modus Alt, ' + this.describeClassic();
  }

  private describeClassic(): string {
    const assumed: boolean = this.assumedMs > 0 && this.stepMs < this.assumedMs;
    const speed: string = assumed ? `${this.step} ms je Schritt (angenommen, Schalter für träge Apps)` :
      (this.stepMs > 0 ? `${this.stepMs} ms je Schritt` : 'Zeit je Schritt unbekannt');
    const reports: string = this.events === EventMode.LIVE ? 'meldet die Cursorstelle' :
      (this.events === EventMode.SILENT ? 'meldet die Cursorstelle nicht' : 'Meldung unbekannt');
    const direct: string = this.mode === AbsoluteMode.PROVEN ? 'direktes Setzen geht' :
      (this.mode === AbsoluteMode.FAILED ? 'direktes Setzen geht nicht' : 'direktes Setzen offen');
    const reason: string = this.mode === AbsoluteMode.FAILED && this.failReason.length > 0 ? ` (${this.failReason})` : '';
    const reading: string = this.readVia === ReadVia.INDEX ? 'Stelle lesen über die Schnittstelle' :
      (this.readVia === ReadVia.TEXT ? 'Stelle lesen über den Text vor dem Cursor' :
        (this.readVia === ReadVia.NONE ? 'Stelle lesen nicht möglich' : 'Stelle lesen offen'));
    const answer: string = this.relativeCalls === 0 ? '' : (this.answerMs < 0 ? ', Antwort auf Schritte bisher keine' :
      `, Antwort auf ${this.answerSteps} Schritte nach ${this.answerMs} ms`);
    const timing: string = (this.readMs >= 0 ? `, Lesen ${this.readMs} ms` : '') + (this.setMs >= 0 ? `, Setzen ${this.setMs} ms` : '') +
      (this.readBusy > 0 ? `, Lesen scheiterte ${this.readBusy} mal bei ausstehenden Schritten` : '');
    return `${speed}, ${reports}, ${direct}${reason}, ${reading}${timing}, ${this.relativeCalls} Schritte, ${this.droppedSteps} verworfen, ` +
      `längste Gruppe ${Math.round(this.worstBatchMs)} ms${answer}`;
  }

  /**
   * Bewegt den Cursor um count Zeichen (Zeilen bei oben und unten) in die Richtung. Die Schritte kommen zum Rückstand; mehrere
   * Aufrufe laufen in einem Durchgang ab. Der Aufruf endet, wenn der Rückstand abgearbeitet ist; Fehler des Feldes meldet er nicht
   * nach außen.
   */
  run(client: inputMethodEngine.InputClient, direction: inputMethodEngine.Direction, count: number, exact: boolean = false): Promise<void> {
    const steps: number = Math.floor(count);
    if (steps >= 1) {
      this.client = client;
      this.owe(direction, steps, exact);
    }
    return this.drain();
  }

  /**
   * Das Feld meldet, wohin sich sein Cursor bewegt hat (jeder Aufruf des Rückrufs selectionChange mit geänderter Stelle).
   * Meldungen, die zu den abgeschickten Schritten passen, bestätigen sie.
   */
  noteSelection(oldBegin: number, oldEnd: number, newBegin: number, newEnd: number): void {
    const now: number = Date.now();
    this.eventCount++;
    this.eventCaret = newBegin >= 0 && newBegin === newEnd ? newBegin : -1;
    if (oldBegin >= 0 && oldBegin === oldEnd && newBegin >= 0 && newBegin === newEnd && newBegin !== oldBegin) {
      this.confirm(newBegin - oldBegin, now);
    }
    const waiting: (() => void) | undefined = this.caretWaiter;
    if (waiting !== undefined) {
      waiting();
    }
  }

  private reset(): void {
    this.generation++;
    this.stepMs = 0;
    this.mode = AbsoluteMode.UNKNOWN;
    this.events = EventMode.UNKNOWN;
    this.noChange = 0;
    this.noChangeRight = 0;
    this.caret = -1;
    this.caretEpoch = -1;
    this.logged = 0;
    this.owedH = 0;
    this.owedV = 0;
    this.client = undefined;
    // Ein Durchgang der früheren Sitzung endet von selbst (er prüft generation); ein neuer Aufruf beginnt einen eigenen.
    this.worker = undefined;
    this.workerId++;
    this.sentTotal = 0;
    this.seenTotal = 0;
    this.batchSign = 0;
    this.quiet = 0;
    this.lastBatchAt = 0;
    this.lastBatchSign = 0;
    this.lastConfirmAt = 0;
    this.eventCount = 0;
    this.eventCaret = -1;
    this.readVia = ReadVia.UNKNOWN;
    this.failReason = '';
    this.answerMs = -1;
    this.answerSteps = 0;
    this.unanswered = 0;
    this.exactH = 0;
    this.exactV = 0;
    this.readMs = -1;
    this.setMs = -1;
    this.readBusy = 0;
    this.probeTimedOut = false;
    this.bundleSent = 0;
    this.bundleAnswered = 0;
    this.bundleFirstMs = -1;
    this.bundleLastMs = -1;
    this.bundleRefused = 0;
    this.bundleMax = 0;
    // Auch die Zähler des Berichts beginnen mit der Sitzung neu: Ein Feld, in dem der Cursor nicht bewegt wurde, meldet nichts und
    // überschreibt so nicht die Zeile des zuletzt bewegten Feldes (der Bericht wird vor dem Ende der Sitzung geschrieben).
    this.droppedSteps = 0;
    this.absoluteSets = 0;
    this.relativeCalls = 0;
    this.batches = 0;
    this.worstBatchMs = 0;
    const waiting: (() => void) | undefined = this.waiter;
    if (waiting !== undefined) {
      waiting();
    }
    const caretWaiting: (() => void) | undefined = this.caretWaiter;
    if (caretWaiting !== undefined) {
      caretWaiting();
    }
    this.wakeAnswer();
  }

  /** Teil 42: Weckt, wer auf die Antworten des Feldes auf abgeschickte Schritte wartet. */
  private wakeAnswer(): void {
    const waiting: (() => void) | undefined = this.answerWaiter;
    if (waiting !== undefined) {
      waiting();
    }
  }

  /**
   * Teil 42: Wartet in langsamen Feldern, bis das Feld die zuletzt abgeschickten Schritte beantwortet hat (höchstens maxMs), damit
   * nie ein Schritt auf einen anderen trifft, der noch nicht angekommen ist. Kam bis dahin keine Antwort, gelten die Schritte als
   * erledigt (verloren oder ohne Antwort angewandt), und es geht weiter.
   */
  private untilAnswered(gen: number, maxMs: number): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      if (this.unanswered <= 0 || this.step < SLOW_STEP_MS || maxMs <= 0) {
        resolve();
        return;
      }
      let timer: number = -1;
      let done: boolean = false;
      const finish = (): void => {
        if (done) {
          return;
        }
        done = true;
        if (timer !== -1) {
          clearTimeout(timer);
          timer = -1;
        }
        this.answerWaiter = undefined;
        resolve();
      };
      timer = Safe.later('Cursorweg', (): void => {
        timer = -1;
        if (gen === this.generation) {
          this.unanswered = 0;
        }
        finish();
      }, maxMs);
      this.answerWaiter = (): void => {
        if (gen !== this.generation || this.unanswered <= 0) {
          finish();
        }
      };
    });
  }

  private currentEpoch(): number {
    return this.epoch !== undefined ? this.epoch() : 0;
  }

  /** Eine passende Meldung des Feldes: Sie bestätigt so viele Schritte, wie sich die Stelle bewegt hat. */
  private confirm(delta: number, now: number): void {
    const sign: number = delta > 0 ? 1 : -1;
    if (this.events === EventMode.SILENT && now - this.lastBatchAt < HEAL_WINDOW_MS &&
      (this.lastBatchSign === 0 || this.lastBatchSign === sign)) {
      // Ein Feld, das stumm schien, meldet doch (die erste Gruppe lag vielleicht am Textrand).
      this.events = EventMode.LIVE;
      this.quiet = 0;
    }
    if (this.sentTotal <= this.seenTotal) {
      return;
    }
    if (this.batchSign !== 0 && this.batchSign !== sign) {
      return;
    }
    const gain: number = this.batchSign === 0 ? 1 : Math.abs(delta);
    this.seenTotal = Math.min(this.sentTotal, this.seenTotal + gain);
    this.confirmedSteps += gain;
    this.lastConfirmAt = now;
    if (this.events === EventMode.UNKNOWN) {
      this.events = EventMode.LIVE;
      this.quiet = 0;
      if (this.logged < MAX_LOGGED) {
        this.logged++;
        Log.info(TAG, 'Das Feld meldet seine Cursorstelle: Die Schritte werden an den Meldungen des Feldes abgemessen');
      }
    }
    const waiting: (() => void) | undefined = this.waiter;
    if (waiting !== undefined) {
      waiting();
    }
  }

  /** So viele Schritte (oder Zeilen) dürfen höchstens ausstehen. */
  private maxOwed(horizontal: boolean): number {
    if (this.bundles) {
      return BUNDLE_MAX;
    }
    if (horizontal && this.mode === AbsoluteMode.PROVEN) {
      return MAX_ABSOLUTE_OWED;
    }
    if (this.step <= 0 || (horizontal && this.mode === AbsoluteMode.UNKNOWN && this.step >= SLOW_STEP_MS)) {
      // Noch unbekannt, ob das Feld die Stelle direkt setzen kann: Der erste Versuch darf die ganze Strecke nehmen.
      return MAX_STEPS;
    }
    const least: number = horizontal && this.mode !== AbsoluteMode.FAILED ? ABSOLUTE_MIN_STEPS : 2;
    return Math.min(MAX_STEPS, Math.max(least, Math.floor(OWED_LAG_MS / this.step)));
  }

  /** Begrenzt einen Rückstand; was darüber hinausgeht, verfällt. */
  private limit(value: number, horizontal: boolean): number {
    // Pfeilklicks (exact) zählen alle; nur was das Wischen ansammelt, verfällt.
    const cap: number = Math.max(this.maxOwed(horizontal), horizontal ? this.exactH : this.exactV);
    if (value > cap) {
      this.droppedSteps += value - cap;
      return cap;
    }
    if (value < -cap) {
      this.droppedSteps += -cap - value;
      return -cap;
    }
    return value;
  }

  private owe(direction: inputMethodEngine.Direction, steps: number, exact: boolean = false): void {
    const positive: boolean = direction === inputMethodEngine.Direction.CURSOR_RIGHT ||
      direction === inputMethodEngine.Direction.CURSOR_DOWN;
    const signed: number = positive ? steps : -steps;
    if (isHorizontal(direction)) {
      const want: number = this.owedH + signed;
      if (exact) {
        this.exactH = Math.max(this.exactH, Math.min(EXACT_MAX, Math.abs(want)));
      }
      this.owedH = this.limit(want, true);
    } else {
      const want: number = this.owedV + signed;
      if (exact) {
        this.exactV = Math.max(this.exactV, Math.min(EXACT_MAX, Math.abs(want)));
      }
      this.owedV = this.limit(want, false);
    }
  }

  /** Die Zeit je Schritt hat sich geändert: Was über die neue Grenze hinaus aussteht, verfällt. */
  private clampOwed(): void {
    this.owedH = this.limit(this.owedH, true);
    this.owedV = this.limit(this.owedV, false);
  }

  /** So viele Schritte schafft das Feld in MAX_LAG_MS. */
  private batchCap(): number {
    if (this.step <= 0) {
      return PROBE_STEPS;
    }
    return Math.max(1, Math.min(MAX_STEPS, Math.floor(MAX_LAG_MS / this.step)));
  }

  /** Das Ende des laufenden Durchgangs; gibt es keinen, beginnt einer. */
  private drain(): Promise<void> {
    const existing: Promise<void> | undefined = this.worker;
    if (existing !== undefined) {
      return existing;
    }
    if (this.owedH === 0 && this.owedV === 0) {
      return Promise.resolve();
    }
    const gen: number = this.generation;
    const id: number = ++this.workerId;
    // Der Durchgang beginnt erst nach dieser Zeile (nicht sofort), damit worker gesetzt ist, bevor er enden kann.
    const started: Promise<void> = Promise.resolve().then((): Promise<void> => this.work(gen, id)).catch((err: Error): void => {
      this.note('Cursorweg abgebrochen', err);
    });
    this.worker = started;
    return started;
  }

  private async work(gen: number, id: number): Promise<void> {
    try {
      while (gen === this.generation) {
        const client: inputMethodEngine.InputClient | undefined = this.client;
        if (client === undefined) {
          break;
        }
        this.exactH = Math.min(this.exactH, Math.abs(this.owedH));
        this.exactV = Math.min(this.exactV, Math.abs(this.owedV));
        if (this.bundles) {
          if (this.owedH === 0 && this.owedV === 0) {
            break;
          }
          this.sendBundle(client, gen);
        } else if (this.owedH !== 0) {
          await this.horizontalLeg(client, gen);
        } else if (this.owedV !== 0) {
          await this.relativeLeg(client, false, gen);
        } else {
          break;
        }
      }
    } catch (e) {
      this.note('Cursorweg abgebrochen', e as Error);
      this.owedH = 0;
      this.owedV = 0;
      this.seenTotal = this.sentTotal;
    }
    // Ohne Unterbrechung nach der letzten Prüfung: Ein Aufruf, der danach käme, startet einen neuen Durchgang.
    if (this.workerId === id) {
      this.worker = undefined;
    }
  }

  private async horizontalLeg(client: inputMethodEngine.InputClient, gen: number): Promise<void> {
    const least: number = this.patient ? 1 : ABSOLUTE_MIN_STEPS;
    if (Math.abs(this.owedH) >= least && this.mode !== AbsoluteMode.FAILED && this.step >= SLOW_STEP_MS &&
      this.readBusy > 0 && this.unanswered > 0) {
      // Das Lesen scheiterte schon einmal, solange Schritte ausstanden: erst abwarten, bis das Feld sie beantwortet hat. Was sich
      // währenddessen ansammelt, kommt mit in die Rechnung (der Rückstand wird erst danach gelesen).
      await this.untilAnswered(gen, LATE_WAIT_MS);
      if (gen !== this.generation) {
        return;
      }
    }
    const owed: number = this.owedH;
    const count: number = Math.abs(owed);
    if (count >= least && this.mode !== AbsoluteMode.FAILED && this.step >= SLOW_STEP_MS) {
      const direction: inputMethodEngine.Direction = owed > 0 ? inputMethodEngine.Direction.CURSOR_RIGHT :
        inputMethodEngine.Direction.CURSOR_LEFT;
      this.owedH = 0;
      const rest: number = await this.runAbsolute(client, direction, count, gen);
      if (rest > 0 && gen === this.generation) {
        // Das Setzen hat nichts bewegt: Die Schritte holen als Einzelschritte nach; was in dieser Gruppe nicht mehr Platz hat, bleibt
        // im Rückstand (und verfällt nur, wenn es über dessen Grenze hinausgeht).
        const steps: number = Math.min(rest, this.batchCap());
        if (rest > steps) {
          this.owe(direction, rest - steps, this.exactH > 0);
        }
        await this.sendBatch(client, direction, steps, gen);
      }
      return;
    }
    await this.relativeLeg(client, true, gen);
  }

  /**
   * Teil 48 (Gebündelt): Schickt alles, was zu bewegen ist, sofort und ohne zu warten hinaus (waagerecht, dann senkrecht). Die Antworten
   * werden nur vermerkt: Der Bericht zeigt, wann die erste und die letzte kam. Nichts wird gemessen, gelesen oder verworfen (bis auf die
   * Obergrenze BUNDLE_MAX je Aufruf).
   */
  private sendBundle(client: inputMethodEngine.InputClient, gen: number): void {
    const horizontal: boolean = this.owedH !== 0;
    const owed: number = horizontal ? this.owedH : this.owedV;
    const positive: boolean = owed > 0;
    const steps: number = Math.min(BUNDLE_MAX, Math.abs(owed));
    if (horizontal) {
      this.owedH = 0;
    } else {
      this.owedV = 0;
    }
    let direction: inputMethodEngine.Direction;
    if (horizontal) {
      direction = positive ? inputMethodEngine.Direction.CURSOR_RIGHT : inputMethodEngine.Direction.CURSOR_LEFT;
    } else {
      direction = positive ? inputMethodEngine.Direction.CURSOR_DOWN : inputMethodEngine.Direction.CURSOR_UP;
    }
    const t0: number = Date.now();
    this.bundleSent = steps;
    this.bundleAnswered = 0;
    this.bundleFirstMs = -1;
    this.bundleLastMs = -1;
    this.bundleRefused = 0;
    this.bundleMax = Math.max(this.bundleMax, steps);
    this.relativeCalls += steps;
    this.batches++;
    this.caret = -1;
    for (let i: number = 0; i < steps; i++) {
      this.fireStep(client, direction, t0, gen);
    }
  }

  /** Ein Schritt der Menge; die Antwort (oder Ablehnung) kommt, wann sie kommt, und wird nur vermerkt. */
  private fireStep(client: inputMethodEngine.InputClient, direction: inputMethodEngine.Direction, t0: number, gen: number): void {
    const answered = (refused: boolean): void => {
      if (gen !== this.generation) {
        return;
      }
      const ms: number = Date.now() - t0;
      if (refused) {
        this.bundleRefused++;
      } else {
        this.bundleAnswered++;
      }
      if (this.bundleFirstMs < 0) {
        this.bundleFirstMs = ms;
      }
      this.bundleLastMs = ms;
    };
    try {
      client.moveCursor(direction).then((): void => {
        answered(false);
      }).catch((err: Error): void => {
        this.note('Aufruf abgelehnt', err);
        answered(true);
      });
    } catch (e) {
      this.note('Aufruf abgelehnt', e as Error);
      answered(true);
    }
  }

  /** Schickt so viele Schritte des Rückstands hinaus, wie das Feld in MAX_LAG_MS schafft. */
  private async relativeLeg(client: inputMethodEngine.InputClient, horizontal: boolean, gen: number): Promise<void> {
    const owed: number = horizontal ? this.owedH : this.owedV;
    const positive: boolean = owed > 0;
    const steps: number = Math.min(Math.abs(owed), this.batchCap());
    if (horizontal) {
      this.owedH = positive ? owed - steps : owed + steps;
    } else {
      this.owedV = positive ? owed - steps : owed + steps;
    }
    let direction: inputMethodEngine.Direction;
    if (horizontal) {
      direction = positive ? inputMethodEngine.Direction.CURSOR_RIGHT : inputMethodEngine.Direction.CURSOR_LEFT;
    } else {
      direction = positive ? inputMethodEngine.Direction.CURSOR_DOWN : inputMethodEngine.Direction.CURSOR_UP;
    }
    await this.sendBatch(client, direction, steps, gen);
  }

  /** So lange wartet eine Gruppe auf die nächste Meldung des Feldes (Zeit ohne Meldung, nicht Gesamtzeit). */
  private idleMs(): number {
    if (this.events === EventMode.UNKNOWN || this.step <= 0) {
      return FIRST_EVENT_MS;
    }
    return Math.min(EVENT_IDLE_MAX_MS, Math.max(EVENT_IDLE_MIN_MS, Math.round(this.step * 2.5)));
  }

  /**
   * Schickt steps Schritte auf einmal hinaus (die Aufrufe laufen in Reihenfolge), wartet auf die Antworten und, wenn das Feld
   * seine Cursorstelle meldet, auf die Meldungen dazu, und misst, wie lange das Feld dafür braucht.
   */
  private async sendBatch(client: inputMethodEngine.InputClient, direction: inputMethodEngine.Direction, steps: number,
    gen: number): Promise<void> {
    if (steps < 1) {
      return;
    }
    // Teil 42: Hat sich gezeigt, dass das Feld Schritte erst nach Sekunden beantwortet, kommen neue erst danach (ein Feld, das nie
    // antwortet, hält nichts auf).
    await this.untilAnswered(gen, this.answerMs >= 1000 ? Math.min(LATE_WAIT_MS, this.answerMs + 1000) : 0);
    if (gen !== this.generation) {
      return;
    }
    const t0: number = Date.now();
    const seenBefore: number = this.seenTotal;
    this.lastBatchAt = t0;
    this.batchSign = horizontalSign(direction);
    this.lastBatchSign = this.batchSign;
    this.sentTotal += steps;
    this.unanswered += steps;
    const calls: Promise<void>[] = [];
    for (let i: number = 0; i < steps; i++) {
      calls.push(client.moveCursor(direction));
    }
    this.relativeCalls += steps;
    this.batches++;
    this.caret = -1;
    const all: Promise<void> = Promise.all(calls).then((): void => {
    });
    // Auch eine späte Antwort wird vermerkt (der Bericht zeigt, wie lange das Feld brauchte), ohne dass der Pilot darauf wartet.
    const answered = (): void => {
      if (gen === this.generation) {
        // Kamen die Schritte erst nach der Wartezeit an, hat sich die Stelle seit dem letzten Lesen noch einmal bewegt.
        this.caret = -1;
        this.unanswered = Math.max(0, this.unanswered - steps);
        this.wakeAnswer();
      }
    };
    all.then((): void => {
      this.answerMs = Date.now() - t0;
      this.answerSteps = steps;
      answered();
    }).catch((err: Error): void => {
      this.note('Aufruf abgelehnt', err);
      answered();
    });
    const timeout: number = this.stepMs <= 0 ? PROBE_TIMEOUT_MS : BATCH_TIMEOUT_MS;
    const outcome: Outcome = await this.completes(all, timeout);
    if (gen !== this.generation) {
      return;
    }
    const answeredAt: number = Date.now();
    if (this.events !== EventMode.SILENT && this.seenTotal < this.sentTotal) {
      await this.waitSeen(this.idleMs(), t0 + BATCH_TIMEOUT_MS);
      if (gen !== this.generation) {
        return;
      }
    }
    const got: number = this.seenTotal - seenBefore;
    if (this.events !== EventMode.SILENT && got < steps) {
      // Das Feld hat nicht alles gemeldet: Es ist nichts mehr zu erwarten (Textrand) oder es meldet nicht.
      if (got === 0) {
        this.quiet++;
        if (this.events === EventMode.UNKNOWN || this.quiet >= QUIET_TO_SILENT) {
          this.events = EventMode.SILENT;
          if (this.logged < MAX_LOGGED) {
            this.logged++;
            Log.info(TAG, 'Das Feld meldet seine Cursorstelle nicht: Die Schritte werden an den Antworten abgemessen');
          }
        }
      } else {
        this.quiet = 0;
      }
    } else if (got >= steps) {
      this.quiet = 0;
    }
    this.seenTotal = this.sentTotal;
    if (this.events === EventMode.LIVE && got === 0) {
      // Es kam nichts zurück (am Textrand ändert sich nichts): Daraus lässt sich keine Zeit je Schritt ablesen.
      return;
    }
    const measured: boolean = this.events === EventMode.LIVE && got > 0;
    const end: number = measured ? Math.max(answeredAt, this.lastConfirmAt) : answeredAt;
    const basis: number = measured && got < steps ? got : steps;
    const per: number = outcome === Outcome.TIMEOUT ? timeout / steps : Math.max(1, (end - t0) / basis);
    if (outcome === Outcome.TIMEOUT) {
      this.probeTimedOut = true;
    } else if (per < SLOW_STEP_MS) {
      this.probeTimedOut = false;
    }
    this.stepMs = this.stepMs <= 0 ? Math.round(per) : Math.round(this.stepMs * 0.6 + per * 0.4);
    this.worstBatchMs = Math.max(this.worstBatchMs, end - t0);
    this.clampOwed();
  }

  /**
   * Wartet, bis das Feld alle abgeschickten Schritte gemeldet hat, höchstens bis untilAt und nicht länger als idleMs ohne Meldung.
   * Ergebnis: wahr, wenn alle gemeldet sind.
   */
  private waitSeen(idleMs: number, untilAt: number): Promise<boolean> {
    return new Promise<boolean>((resolve: (value: boolean) => void): void => {
      if (this.seenTotal >= this.sentTotal) {
        resolve(true);
        return;
      }
      let timer: number = -1;
      const finish = (): void => {
        if (timer !== -1) {
          clearTimeout(timer);
          timer = -1;
        }
        this.waiter = undefined;
        resolve(this.seenTotal >= this.sentTotal);
      };
      const arm = (): void => {
        if (timer !== -1) {
          clearTimeout(timer);
          timer = -1;
        }
        const left: number = untilAt - Date.now();
        if (left <= 0) {
          finish();
          return;
        }
        timer = Safe.later('Cursorweg', (): void => {
          timer = -1;
          finish();
        }, Math.min(idleMs, left));
      };
      this.waiter = (): void => {
        if (this.seenTotal >= this.sentTotal) {
          finish();
        } else {
          arm();
        }
      };
      arm();
    });
  }

  /**
   * Setzt die Stelle direkt. Ergebnis: die Schritte, die danach noch einzeln auszuführen sind (0, wenn der Weg fertig ist oder
   * wenn unklar ist, ob das Feld etwas angewandt hat; dann würden weitere Schritte doppelt bewegen).
   */
  private async runAbsolute(client: inputMethodEngine.InputClient, direction: inputMethodEngine.Direction,
    count: number, gen: number): Promise<number> {
    const sign: number = direction === inputMethodEngine.Direction.CURSOR_RIGHT ? 1 : -1;
    if (this.caret < 0 || this.caretEpoch !== this.currentEpoch()) {
      const index: number = await this.readCaret(client);
      if (gen !== this.generation) {
        return 0;
      }
      if (index < 0) {
        if (this.unanswered > 0 && this.readVia !== ReadVia.NONE && this.readBusy < BUSY_READS_MAX) {
          // Das Feld arbeitet noch an Schritten und antwortet deshalb vielleicht nicht aufs Lesen: kein Urteil über das Feld. Der
          // Rückstand bleibt stehen; der nächste Anlauf wartet zuerst die Antworten ab (und liest dann).
          this.readBusy++;
          this.owe(direction, count, this.exactH > 0);
          return 0;
        }
        this.giveUp('Die Stelle des Cursors lässt sich nicht lesen');
        return count;
      }
      this.caret = index;
      this.caretEpoch = this.currentEpoch();
    }
    const before: number = this.caret;
    if (before === 0 && sign < 0) {
      // Ganz links gibt es nichts zu setzen. Ein Feld, das den Text vor dem Cursor nur leer liefert (nicht umgesetzt), sähe aber genauso aus:
      // Ein Setzen auf 0 würde den Cursor an den Textanfang springen lassen. Deshalb gehen die Schritte einzeln hinaus (am Anfang
      // bewirken sie nichts).
      return count;
    }
    const target: number = Math.max(0, before + sign * count);
    this.absoluteSets++;
    const range: inputMethodEngine.Range = { start: target, end: target };
    const stamp: number = this.eventCount;
    const outcome: Outcome = await this.setRange(client, range);
    if (gen !== this.generation) {
      return 0;
    }
    if (outcome !== Outcome.OK) {
      this.caret = -1;
      this.giveUp(outcome === Outcome.ERROR ? 'Das Feld lehnt das Setzen der Stelle ab' : 'Das Feld antwortet auf das Setzen der Stelle nicht');
      // Bei einer Ablehnung ist nichts bewegt worden, dann holen die Schritte nach; bei Schweigen ist es unklar.
      return outcome === Outcome.ERROR ? count : 0;
    }
    let actual: number = -1;
    if (this.events !== EventMode.SILENT) {
      // Meldet das Feld die Stelle, genügt die Meldung als Beweis; sonst oder bei Abweichung entscheidet das Lesen.
      const reported: number = await this.caretFromEvent(stamp, SET_EVENT_MS);
      if (gen !== this.generation) {
        return 0;
      }
      if (reported === target) {
        actual = reported;
      }
    }
    if (actual < 0) {
      actual = await this.readCaret(client);
      if (gen !== this.generation) {
        return 0;
      }
    }
    if (actual < 0) {
      this.caret = -1;
      this.giveUp('Die Stelle lässt sich nach dem Setzen nicht lesen');
      return 0;
    }
    this.caret = actual;
    this.caretEpoch = this.currentEpoch();
    if (actual === before && target !== before) {
      // Nach rechts kann das Textende die Ursache sein; nach links ist es eindeutig ein Feld, das die Stelle nicht setzt.
      if (sign < 0 && before > 0) {
        this.noChange++;
        if (this.noChange >= NO_CHANGE_LIMIT) {
          this.giveUp('Das Feld setzt die Stelle nicht (sie blieb zweimal gleich)');
        }
      } else if (sign > 0) {
        this.noChangeRight++;
        if (this.noChangeRight >= NO_CHANGE_RIGHT_LIMIT) {
          this.giveUp('Das Feld setzt die Stelle nicht (sie blieb dreimal gleich)');
        }
      }
      return count;
    }
    this.noChange = 0;
    this.noChangeRight = 0;
    if (actual === target && this.mode !== AbsoluteMode.PROVEN) {
      this.mode = AbsoluteMode.PROVEN;
      if (this.logged < MAX_LOGGED) {
        this.logged++;
        Log.info(TAG, `Langsames Feld (${this.stepMs} ms je Schritt): Die Stelle wird direkt gesetzt, Stelle ${before} → ${actual}`);
      }
    }
    return 0;
  }

  private giveUp(reason: string): void {
    this.mode = AbsoluteMode.FAILED;
    if (this.failReason.length === 0) {
      this.failReason = reason;
    }
    if (this.logged < MAX_LOGGED) {
      this.logged++;
      Log.warn(TAG, `${reason}; es bleibt bei einzelnen Schritten`);
    }
  }

  private note(what: string, err: Error): void {
    if (this.logged < MAX_LOGGED) {
      this.logged++;
      Log.fail(TAG, what, err);
    }
  }

  private async setRange(client: inputMethodEngine.InputClient, range: inputMethodEngine.Range): Promise<Outcome> {
    const t0: number = Date.now();
    const gen: number = this.generation;
    try {
      const call: Promise<void> = client.selectByRange(range);
      // Auch eine späte Antwort wird vermerkt (der Bericht zeigt, wie lange das Setzen brauchte).
      call.then((): void => {
        if (gen === this.generation) {
          this.setMs = Date.now() - t0;
        }
      }, (): void => {
      });
      return await this.completes(call, this.patient ? PATIENT_SET_MS : SET_TIMEOUT_MS);
    } catch (e) {
      this.note('Stelle nicht setzbar', e as Error);
      return Outcome.ERROR;
    }
  }

  /** Wartet auf die Antwort eines Aufrufs höchstens ms: fertig, Fehler (abgelehnt) oder keine Antwort. */
  private completes(call: Promise<void>, ms: number): Promise<Outcome> {
    return new Promise<Outcome>((resolve: (value: Outcome) => void): void => {
      let done: boolean = false;
      const timer: number = Safe.later('Cursorweg', (): void => {
        if (!done) {
          done = true;
          resolve(Outcome.TIMEOUT);
        }
      }, ms);
      call.then((): void => {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(Outcome.OK);
        }
      }).catch((err: Error): void => {
        this.note('Aufruf abgelehnt', err);
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(Outcome.ERROR);
        }
      });
    });
  }

  /** Die Stelle aus der ersten Meldung des Feldes nach stamp (höchstens ms warten); −1 ohne Meldung oder bei einer Auswahl. */
  private caretFromEvent(stamp: number, ms: number): Promise<number> {
    return new Promise<number>((resolve: (value: number) => void): void => {
      if (this.eventCount > stamp) {
        resolve(this.eventCaret);
        return;
      }
      let timer: number = -1;
      const finish = (): void => {
        if (timer !== -1) {
          clearTimeout(timer);
          timer = -1;
        }
        this.caretWaiter = undefined;
        resolve(this.eventCount > stamp ? this.eventCaret : -1);
      };
      timer = Safe.later('Cursorweg', (): void => {
        timer = -1;
        finish();
      }, ms);
      this.caretWaiter = finish;
    });
  }

  /**
   * Liest die Stelle des Cursors: zuerst über getTextIndexAtCursor; geht das in diesem Feld nicht (Fehler oder keine Antwort, wie in
   * EasyAbroad), über die Länge des Textes vor dem Cursor. Welcher Weg trägt, merkt sich der Pilot für die Sitzung. −1, wenn nichts geht.
   */
  private async readCaret(client: inputMethodEngine.InputClient): Promise<number> {
    if (this.readVia === ReadVia.NONE || this.style !== CursorStyle.CLASSIC) {
      return -1;
    }
    if (this.readVia !== ReadVia.TEXT) {
      const index: number = await this.readIndex(client);
      if (index >= 0) {
        this.readVia = ReadVia.INDEX;
        return index;
      }
      if (this.readVia === ReadVia.INDEX) {
        // Es ging schon einmal; ein einzelner Fehlschlag ist kein Grund, den Weg zu wechseln.
        return -1;
      }
    }
    const length: number = await this.readTextLength(client);
    if (length >= 0) {
      this.readVia = ReadVia.TEXT;
      return length;
    }
    if (this.readVia === ReadVia.UNKNOWN && this.unanswered === 0) {
      this.readVia = ReadVia.NONE;
    }
    return -1;
  }

  /** Die Länge des Textes vor dem Cursor als Stelle; −1 bei Fehler, ohne Antwort oder wenn der Text vermutlich abgeschnitten ist. */
  private readTextLength(client: inputMethodEngine.InputClient): Promise<number> {
    return new Promise<number>((resolve: (value: number) => void): void => {
      let done: boolean = false;
      const timer: number = Safe.later('Cursorweg', (): void => {
        if (!done) {
          done = true;
          resolve(-1);
        }
      }, this.patient ? PATIENT_READ_MS : READ_TEXT_TIMEOUT_MS);
      const finish = (length: number): void => {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(length);
        }
      };
      const t0: number = Date.now();
      const gen: number = this.generation;
      try {
        client.getForward(CARET_TEXT_MAX).then((text: string): void => {
          if (gen === this.generation) {
            this.readMs = Date.now() - t0;
          }
          finish(typeof text === 'string' && text.length < CARET_TEXT_MAX ? text.length : -1);
        }).catch((err: Error): void => {
          this.note('Text vor dem Cursor nicht lesbar', err);
          finish(-1);
        });
      } catch (e) {
        this.note('Text vor dem Cursor nicht lesbar', e as Error);
        finish(-1);
      }
    });
  }

  /** Liest die Stelle über getTextIndexAtCursor; −1, wenn das Feld nicht antwortet, einen Fehler meldet oder keine gültige Zahl liefert. */
  private readIndex(client: inputMethodEngine.InputClient): Promise<number> {
    return new Promise<number>((resolve: (value: number) => void): void => {
      let done: boolean = false;
      const timer: number = Safe.later('Cursorweg', (): void => {
        if (!done) {
          done = true;
          resolve(-1);
        }
      }, READ_TIMEOUT_MS);
      const finish = (index: number): void => {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(index >= 0 ? Math.floor(index) : -1);
        }
      };
      const t0: number = Date.now();
      try {
        client.getTextIndexAtCursor().then((index: number): void => {
          if (!done && index >= 0) {
            this.readMs = Date.now() - t0;
          }
          finish(index);
        }).catch((err: Error): void => {
          this.note('Stelle nicht lesbar', err);
          finish(-1);
        });
      } catch (e) {
        this.note('Stelle nicht lesbar', e as Error);
        finish(-1);
      }
    });
  }
}
