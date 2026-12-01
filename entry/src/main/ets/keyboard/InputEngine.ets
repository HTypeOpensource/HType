import { BusinessError } from '@kit.BasicServicesKit';
import { inputMethodEngine } from '@kit.IMEKit';
import { Clock } from '../common/Clock';
import { Log } from '../common/Log';
import { CursorPilot, CursorStyle } from './CursorPilot';
import { CursorProbe } from './CursorProbe';
import { CallCounts, MAX_ERROR_NOTE, Metrics, TypedKind } from './Metrics';
import { ReplaceMode } from './ReplaceMode';
import { lastClusterLength, planReplace, ReplacePlan } from './TextRules';
import { Safe } from './guard/Safe';

/** Länge des mitgeführten Textendes vor dem Cursor (UTF-16-Einheiten). */
const TAIL_LENGTH: number = 48;
const MIRROR_LIMIT: number = 96;
/** Ruhezeit, bevor das Textende neu aus dem Feld gelesen wird (frisch geschriebener Text liest sich zunächst veraltet). */
const QUIET_MS: number = 90;
const SEED_DELAY_MS: number = 20;
const ENTER_REFRESH_MS: number = 250;
const RETRY_MS: number = 300;
/** Cursorbewegungen kurz nach eigenen Änderungen gelten als selbst verursacht. */
const OWN_WINDOW_MS: number = 300;
/** Antwortet das Feld langsam, melden Apps ihre Cursorbewegung entsprechend später: Das Fenster wächst mit der Antwortzeit. */
const OWN_WINDOW_MAX_MS: number = 1500;
/**
 * So lange wartet der nächste Schreibzugriff auf die Antwort des Feldes auf den vorigen. Antwortet das Feld
 * schneller (üblich: wenige Millisekunden), bleibt die Reihenfolge streng gewahrt. Antwortet es langsamer, geht es
 * nach dieser Zeit trotzdem weiter: Der vorige Aufruf ist dann längst unterwegs, und eine App, die ihre Antworten
 * verzögert, darf das Tippen nicht um die Dauer jeder einzelnen Antwort aufhalten.
 */
const ACK_WAIT_MS: number = 60;
/** Ein Schreibzugriff, den das Feld so lange nicht beantwortet, gilt als nicht mehr in Arbeit (für Lesen und Cursorereignisse). */
const WRITE_TIMEOUT_MS: number = 1500;
/** Antwortet das Feld langsamer als das, wird es einmal im Protokoll vermerkt. */
const SLOW_ACK_MS: number = 250;
/** Antwortet das Feld nicht auf das Lesen des Textendes, wird die Antwort nicht mehr abgewartet. */
const READ_TIMEOUT_MS: number = 800;
/** Nach so vielen gescheiterten Leseversuchen in Folge wird in diesem Feld nicht mehr mitgelesen. */
const MAX_READ_FAILURES: number = 3;
/** Nach so vielen Leseergebnissen in Folge, die wegen weiteren Tippens nicht mehr passen, führt die Tastatur den Text selbst mit. */
const MAX_STALE_READS: number = 2;
/** Bereich der Eingabetasten-Typen (Los, Suchen, Senden, Weiter, Fertig, Zurück), die als Aktion an das Feld gehen. */
const ENTER_ACTION_FIRST: number = 2;
const ENTER_ACTION_LAST: number = 7;
/** Wert der Funktionstaste „Bestätigen“ laut Beschreibung der Schnittstelle. */
const KEY_FUNCTION_CONFIRM: number = 1;
const MAX_LOGGED_RESULTS: number = 3;
const MAX_LOGGED_PROBLEMS: number = 5;
/**
 * „. “ statt zwei Leerzeichen besteht aus zwei Aufrufen (Löschen, Einfügen). Auf die Antwort des Löschens wartet der Auftrag
 * höchstens so lange, danach geht das Einfügen hinaus; der Auftrag hält die Warteschlange insgesamt höchstens
 * DOUBLE_SPACE_WAIT_MS auf. Vorher wartete er bis zu 1,5 s auf jede Antwort, und Apps mit langsamer Antwort (EasyAbroad)
 * hielten die Tastatur sekundenlang an, ohne dass der Punkt kam.
 */
const DOUBLE_SPACE_STEP_MS: number = 150;
/**
 * Teil 53: Stumme Felder. Beantwortet ein Feld drei Aufträge hintereinander nicht innerhalb der Wartezeit (EasyAbroad bestätigt nichts
 * und meldet erst nach Sekunden einen Fehler), ist das Warten reiner Verlust: Die nächste Eingabe geht nach SILENT_WAIT_MS hinaus
 * statt nach ACK_WAIT_MS. Kommt später doch eine Antwort, gilt das Feld wieder als antwortend. Pro Feld wird neu entschieden.
 */
const SILENT_AFTER: number = 3;
const SILENT_WAIT_MS: number = 12;
const DOUBLE_SPACE_WAIT_MS: number = 320;
/** Mindestzeit, die ein Cursorauftrag die Warteschlange anhält; der CursorPilot verlängert sie in langsamen Feldern. */
const CURSOR_WAIT_MS: number = 200;
/**
 * Trägheit eines Feldes (Teil 36): Apps in EasyAbroad und Droitong zeigen jeden Aufruf einzeln, nacheinander und mit Verzögerung.
 * „. “ statt zwei Leerzeichen ist dort Löschen und Einfügen, also verschwindet das Leerzeichen kurz, und der Cursor springt zurück
 * und wieder vor. In solchen Feldern hält die Tastatur das Leerzeichen hinter einem Wort bis zu HOLD_SPACE_MS zurück: Folgt ein
 * zweites Leerzeichen, geht „. “ als ein einziger Aufruf hinaus, und es gibt nichts zu löschen. Folgt etwas anderes, geht das
 * Leerzeichen sofort vor dem Nächsten hinaus (beide Einfügungen werden zu einem Aufruf). Als träge gilt ein Feld, wenn seine
 * Meldung der Cursorstelle im Mittel HOLD_LAG_MS nach dem Abschicken einer Eingabe kommt (oder der CursorPilot Schritte so langsam misst).
 */
const HOLD_SPACE_MS: number = 180;
const HOLD_LAG_MS: number = 45;
/** Eine Meldung der Cursorstelle, die später als das nach einer Eingabe kommt, gilt nicht mehr als ihre Folge. */
const APPLY_MAX_MS: number = 1500;
/** So viele abgeschickte Eingaben merkt sich die Tastatur höchstens, auf deren Meldung sie noch wartet. */
const SENT_LIMIT: number = 8;
/**
 * Teil 54: Die Verzögerung des Feldes ist der Median der letzten LAG_WINDOW Meldungen (zuvor ein gleitender Mittelwert). Eine einzelne
 * Meldung, die einer falschen Eingabe zugeordnet wird (das Feld meldete weniger oder mehr Cursorstellen, als die Tastatur Eingaben
 * schickte), konnte den Wert für mehrere Tasten über HOLD_LAG_MS heben und das Leerzeichen grundlos zurückhalten.
 * Ein Feld, das dauernd langsam meldet, bleibt dabei über der Schwelle.
 */
const LAG_WINDOW: number = 5;
/**
 * Teil 55: Nur eine Meldung der Cursorstelle, die sich eindeutig einer einzigen offenen Eingabe zuordnen lässt und höchstens so lange nach
 * dem Abschicken kommt, zählt als Anwendezeit des Feldes. Im Bericht aus 1.0.54 antwortete das Feld in 1,2 ms auf jede Eingabe, die
 * „Verzögerung“ lag aber bei 700 ms (bis 1,5 s, quer verteilt): Meldungen wurden falschen Eingaben zugeordnet, und 42 Leerzeichen wurden grundlos
 * 180 ms zurückgehalten. Ein Feld, das seine Eingaben wirklich erst nach 45 bis 500 ms anwendet, wird weiter erkannt.
 */
const LAG_MAX_MS: number = 500;
/**
 * Teil 62: Ersetzen eines Wortes in einer der drei anderen Arten (siehe ReplaceMode). Auf jeden Schritt (Löschen, Lesen des Textendes,
 * Markieren, Vorschautext setzen und übernehmen) wartet der Auftrag höchstens REPLACE_STEP_MS; der ganze Auftrag hält die Warteschlange
 * höchstens REPLACE_WAIT_MS an, damit ein Feld, das nicht antwortet, das Tippen nicht aufhält. REPLACE_PAUSE_MS ist die Pause der Art
 * „Mit Pause“ zwischen dem Löschen und dem Einfügen.
 */
const REPLACE_STEP_MS: number = 300;
const REPLACE_PAUSE_MS: number = 120;
const REPLACE_WAIT_MS: number = 1500;
/** Teil 62: So viel Text vor dem Cursor liest „markieren“ und „Vorschautext“, um die Stelle des Cursors zu kennen; ist es mehr, geht dieses Wort den bisherigen Weg. */
const REPLACE_READ_MAX: number = 20000;
/** Teil 62: Nach so vielen Wörtern in Folge, die den bisherigen Weg gehen mussten, gilt die Art in diesem Feld als nicht möglich. */
const REPLACE_MAX_MISSES: number = 3;
/** Teil 62: Wartezeit, bevor der Text vor dem Cursor ein zweites Mal gelesen wird, wenn er nicht zur Mitschrift passte (frisch geschriebener Text liest sich zunächst veraltet). */
const REPLACE_RETRY_MS: number = 80;
/**
 * Teil 63: So lange nach einem Auftrag, dessen Cursormeldung die Tastatur nicht zuordnen kann (Eingabetaste, Bearbeiten, Cursorwege, ein
 * früheres Ersetzen), gilt die gemeldete Cursorstelle nicht als sicher; „markieren“ und „Vorschautext“ lesen dann den Text wie bisher.
 */
const REPLACE_QUIET_MS: number = 400;
/** Teil 45: So lange wartet der Cursor-Test, bis die Tastatur still ist (Millisekunden je Versuch und Zahl der Versuche). */
const PROBE_IDLE_MS: number = 250;
const PROBE_IDLE_TRIES: number = 20;

/** Richtung für Cursor und Auswahl. */
export enum CursorMove {
  LEFT = 0,
  RIGHT = 1,
  UP = 2,
  DOWN = 3
}

/**
 * Bearbeitungen, die das Eingabefeld selbst ausführt. Die Zwischenablage gehört dem Feld, nicht der Tastatur:
 * Ausschneiden und Kopieren legen den Text dort ab, Einfügen holt ihn dort ab. Die Tastatur braucht dafür weder eine
 * Berechtigung noch liest sie die Zwischenablage.
 */
export enum EditAction {
  SELECT_ALL = 0,
  CUT = 1,
  COPY = 2,
  PASTE = 3
}

enum JobKind {
  INSERT = 0,
  DELETE = 1,
  ENTER = 2,
  /** Ein Leerzeichen wird zu „. “: erst löschen, dann einfügen. Muss vollständig fertig sein, bevor etwas folgt. */
  DOUBLE_SPACE = 3,
  /** Cursor um mehrere Zeichen bewegen (ein Aufruf je Zeichen, in Reihenfolge). */
  CURSOR = 4,
  /** Auswahl um mehrere Zeichen erweitern. */
  SELECT = 5,
  /** Alles auswählen, Ausschneiden, Kopieren oder Einfügen. */
  ACTION = 6,
  /** Teil 62: Ein Wort ersetzen in einer der Arten „mit Pause“, „markieren und überschreiben“ oder „Vorschautext“ (ein Auftrag, mehrere Aufrufe). */
  REPLACE = 7
}

/** Heben sich zwei Bewegungen auf (links und rechts, oben und unten)? */
function isOpposite(a: CursorMove, b: CursorMove): boolean {
  return (a === CursorMove.LEFT && b === CursorMove.RIGHT) || (a === CursorMove.RIGHT && b === CursorMove.LEFT) ||
    (a === CursorMove.UP && b === CursorMove.DOWN) || (a === CursorMove.DOWN && b === CursorMove.UP);
}

function directionOf(move: CursorMove): inputMethodEngine.Direction {
  switch (move) {
    case CursorMove.LEFT:
      return inputMethodEngine.Direction.CURSOR_LEFT;
    case CursorMove.RIGHT:
      return inputMethodEngine.Direction.CURSOR_RIGHT;
    case CursorMove.UP:
      return inputMethodEngine.Direction.CURSOR_UP;
    default:
      return inputMethodEngine.Direction.CURSOR_DOWN;
  }
}

function extendActionOf(action: EditAction): inputMethodEngine.ExtendAction {
  switch (action) {
    case EditAction.SELECT_ALL:
      return inputMethodEngine.ExtendAction.SELECT_ALL;
    case EditAction.CUT:
      return inputMethodEngine.ExtendAction.CUT;
    case EditAction.COPY:
      return inputMethodEngine.ExtendAction.COPY;
    default:
      return inputMethodEngine.ExtendAction.PASTE;
  }
}

/** Teil 53: Warum ein Leerzeichen zurückgehalten wird (für die Messwerte). */
enum HoldReason {
  NONE = 0,
  /** Das Feld meldet seine Eingaben mit 45 ms und mehr Verzögerung. */
  LAG = 1,
  /** Der Cursor braucht je Schritt 45 ms und mehr. */
  STEP = 2,
  /** Der Schalter „träge Apps“ gilt und das Feld hat sich nicht als schnell gezeigt. */
  SWITCH = 3
}

/** Teil 52: Der Fehlercode des Systems (BusinessError.code); -1, wenn der Fehler keinen hat. */
function errorCodeOf(err: Error): number {
  const code: number = (err as BusinessError).code;
  return typeof code === 'number' && Number.isFinite(code) ? code : -1;
}

/**
 * Teil 52: Macht aus einer Systemmeldung einen kurzen Text aus Buchstaben, Ziffern und einfachen Satzzeichen (höchstens
 * MAX_ERROR_NOTE Zeichen). Alles andere fällt weg, damit nichts Fremdes in die Messwerte gelangt.
 */
function plainNote(message: string | undefined): string {
  if (message === undefined || typeof message !== 'string') {
    return '';
  }
  let out: string = '';
  for (let i: number = 0; i < message.length && out.length < MAX_ERROR_NOTE; i++) {
    const c: number = message.charCodeAt(i);
    const letter: boolean = (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
    const digit: boolean = c >= 48 && c <= 57;
    if (letter || digit || c === 32 || c === 46 || c === 44 || c === 58 || c === 95 || c === 45 || c === 40 || c === 41) {
      out += message.charAt(i);
    }
  }
  return out;
}

/**
 * Teil 50: Vermerk an einem Schreibzugriff, wann die Taste kam, die ihn auslöste. Wenn das Feld antwortet, geht daraus die Zeit
 * von der Taste bis zur Antwort in die Messwerte (nur Zeiten und eine Art, nie Text). slow hält fest, ob die Tastatur das Feld
 * zu diesem Zeitpunkt als träge behandelte.
 */
class Stamp {
  readonly kind: TypedKind;
  readonly at: number;
  readonly slow: boolean;

  constructor(kind: TypedKind, at: number, slow: boolean) {
    this.kind = kind;
    this.at = at;
    this.slow = slow;
  }
}

/**
 * Ein Schreibzugriff auf das Feld, der in Reihenfolge ausgeführt wird. Folgen mehrere Einfügungen oder mehrere
 * Löschungen aufeinander, bevor die erste abgeschickt wurde, werden sie zu einem Aufruf zusammengefasst
 * (weight zählt, wie viele Tastendrücke darin stecken).
 */
class WriteJob {
  readonly kind: JobKind;
  readonly client: inputMethodEngine.InputClient;
  readonly generation: number;
  text: string;
  count: number;
  weight: number = 1;
  /** Richtung bei CURSOR und SELECT; gleichartige Aufträge werden nur bei gleicher Richtung zusammengefasst. */
  move: CursorMove = CursorMove.LEFT;
  /** Bearbeitung bei ACTION. */
  action: EditAction = EditAction.COPY;
  /** Teil 42: Bei CURSOR: Pfeilklicks, deren Schritte alle zählen (das Wischen darf Schritte verwerfen, wenn das Feld nicht mitkommt). */
  exact: boolean = false;
  /** Teil 50: Zeitpunkte der Tasten, die in diesem Auftrag stecken (für die Messwerte). */
  readonly stamps: Stamp[] = [];
  /** Teil 62: Bei REPLACE die Art; count und text sind dann das ganze Wort und sein Ersatz. */
  mode: ReplaceMode = ReplaceMode.DIRECT;
  /** Teil 62: Bei REPLACE der Weg zurück (und der Weg der Art „mit Pause“): drop Einheiten löschen, dann insert einfügen. */
  plan: ReplacePlan = new ReplacePlan(0, '');
  /** Teil 62: Bei REPLACE das Wort, das laut Mitschrift ersetzt wird; leer, wenn die Mitschrift es nicht kennt. */
  expected: string = '';

  constructor(kind: JobKind, client: inputMethodEngine.InputClient, generation: number, text: string, count: number) {
    this.kind = kind;
    this.client = client;
    this.generation = generation;
    this.text = text;
    this.count = count;
  }

  /** Nimmt einen gleichartigen, noch nicht abgeschickten Auftrag in diesen auf. */
  absorb(other: WriteJob): void {
    this.text += other.text;
    this.count += other.count;
    this.weight += other.weight;
    this.exact = this.exact || other.exact;
    for (let i: number = 0; i < other.stamps.length; i++) {
      this.stamps.push(other.stamps[i]);
    }
  }

  /**
   * So lange wartet der nächste Auftrag höchstens auf die Antwort zu diesem. Aufträge aus mehreren Aufrufen
   * („. “, Cursor, Auswahl) und Bearbeitungen des Feldes müssen fertig sein, bevor etwas folgt.
   */
  get waitMs(): number {
    switch (this.kind) {
      case JobKind.DOUBLE_SPACE:
        // Teil 65: Markiert die Tastatur das Leerzeichen und überschreibt es, kann sie vorher den Text lesen; dann gilt die lange Wartezeit.
        return this.mode === ReplaceMode.DIRECT ? DOUBLE_SPACE_WAIT_MS : REPLACE_WAIT_MS;
      case JobKind.CURSOR:
        return CURSOR_WAIT_MS;
      case JobKind.SELECT:
      case JobKind.ACTION:
        return WRITE_TIMEOUT_MS;
      case JobKind.REPLACE:
        return REPLACE_WAIT_MS;
      default:
        return ACK_WAIT_MS;
    }
  }

  get label(): string {
    switch (this.kind) {
      case JobKind.DELETE:
        return 'Löschen';
      case JobKind.ENTER:
        return 'Eingabetaste';
      case JobKind.CURSOR:
        return 'Cursor';
      case JobKind.SELECT:
        return 'Auswahl';
      case JobKind.ACTION:
        return 'Bearbeiten';
      case JobKind.REPLACE:
        return 'Ersetzen';
      default:
        return this.text.endsWith('\n') ? 'Zeilenumbruch' : 'Einfügen';
    }
  }
}

/**
 * Schreibt Text in das Eingabefeld. Alle Änderungen laufen nacheinander durch eine Warteschlange, damit
 * schnelles Tippen die Reihenfolge nicht verliert. Auf die Antwort des Feldes wird dabei nur kurz gewartet
 * (ACK_WAIT_MS), und Tasten, die sich in der Zwischenzeit ansammeln, gehen als ein Aufruf hinaus: Eine App, die ihre
 * Antworten verzögert, darf nicht jede Taste um die Dauer ihrer Antwort aufhalten. Das Textende vor dem Cursor wird lokal gespiegelt
 * (für Großschreibung und Doppel-Leerzeichen) und nur nach einer Ruhepause neu aus dem Feld gelesen.
 * Lesen läuft getrennt von der Schreib-Warteschlange und hat eine Zeitgrenze: Eine App, die auf das
 * Lesen nicht antwortet, darf das Tippen nie aufhalten. In privaten Feldern wird nie gelesen oder gespiegelt.
 *
 * Lässt sich das Textende nicht lesen (keine Antwort, Fehler, oder das Feld liest sich langsamer, als getippt
 * wird), führt die Tastatur den Text vor dem Cursor selbst mit („blind“): Sie geht davon aus, dass das Feld beim
 * Start leer war, und schreibt alles mit, was sie selbst eingibt. So bleiben Vorschläge, Autokorrektur und
 * Großschreibung auch in Apps mit eigenem Eingabefeld nutzbar. Bewegt der Nutzer den Cursor und meldet die App
 * das, beginnt die Mitschrift neu, und das erste Wort danach wird nicht korrigiert.
 */
export class InputEngine {
  /** Wird gerufen, wenn sich das bekannte Textende von außen geändert hat. */
  onContextChanged: (() => void) | undefined = undefined;

  private client: inputMethodEngine.InputClient | undefined = undefined;
  private tracking: boolean = false;
  /** Das System hat die Eingabe beendet; der Client bleibt zum Schreiben nutzbar, gelesen wird nicht mehr. */
  private paused: boolean = false;
  private mirror: string = '';
  private complete: boolean = false;
  private known: boolean = false;
  private selection: boolean = false;
  private generation: number = 0;
  private mutations: number = 0;
  /**
   * Zählt, wie oft sich der Text oder die Cursorstelle anders als durch Cursorschritte der Tastatur geändert hat (Schreiben,
   * Bearbeiten, Cursor von außen). Der CursorPilot behält die gelesene Stelle nur, solange der Zähler gleich bleibt.
   */
  private caretEpoch: number = 0;
  private readonly pilot: CursorPilot = new CursorPilot();
  /** Aufträge, die noch nicht abgeschickt sind oder deren Antwort gerade noch abgewartet wird. */
  private pending: number = 0;
  /** Abgeschickte Aufträge, deren Antwort noch aussteht (das Feld ist schon im Begriff, sie anzuwenden). */
  private inFlight: number = 0;
  private lastDispatchAt: number = 0;
  private lastMutationAt: number = 0;
  private refreshTimer: number = -1;
  private refreshing: boolean = false;
  private readFailures: number = 0;
  private readsDisabled: boolean = false;
  private jobs: WriteJob[] = [];
  private running: boolean = false;
  private loggedResults: number = 0;
  private loggedProblems: number = 0;
  private loggedSlow: boolean = false;
  /** Das Feld liefert sein Textende nicht: Die Mitschrift der eigenen Eingaben gilt als Text vor dem Cursor. */
  private blind: boolean = false;
  /** Leseergebnisse in Folge, die wegen weiteren Tippens verworfen wurden, solange das Textende unbekannt war. */
  private staleReads: number = 0;
  /** Der Anfang des Textes vor dem Cursor ist unbekannt (Cursor bewegt, Mitschrift gekürzt, Unbekanntes gelöscht). */
  private startLost: boolean = false;
  /** Der Cursor wurde von außen bewegt, seit die Tastatur zuletzt danach gefragt wurde. */
  private invalidated: boolean = false;
  private loggedBlind: number = 0;
  /** Gleitender Mittelwert der Antwortzeit des Feldes (ms); 0 solange noch keine Antwort kam. */
  private ackMs: number = 0;
  private loggedExternal: number = 0;
  private loggedEnter: number = 0;
  private loggedSpace: number = 0;
  /** Das Leerzeichen hinter einem Wort, das in einem trägen Feld noch nicht an das Feld ging (Teil 36). */
  private held: WriteJob | undefined = undefined;
  private heldTimer: number = -1;
  /** Abschickzeiten der Eingaben, auf deren Meldung der Cursorstelle die Tastatur noch wartet (ältester zuerst). */
  private sentAt: number[] = [];
  /** Teil 56: Wie weit jede dieser Eingaben den Cursor verschiebt (Einfügen: Länge, Löschen: negative Zahl), gleiche Reihenfolge wie sentAt. */
  private sentDelta: number[] = [];
  /** Teil 56: Die zuletzt gemeldete Cursorstelle (ohne Auswahl); -1, solange unbekannt. */
  private reportCaret: number = -1;
  /** Median der letzten Zeiten vom Abschicken einer Eingabe bis zur Meldung des Feldes (ms); 0, solange keine Meldung kam. */
  private applyMs: number = 0;
  /** Teil 54: Die letzten Zeiten daraus (höchstens LAG_WINDOW, älteste zuerst). */
  private lagWindow: number[] = [];
  /** Teil 53: Aufträge hintereinander, die das Feld nicht innerhalb der Wartezeit beantwortet hat. */
  private silentRun: number = 0;
  /** Teil 53: Das Feld bestätigt nichts: Aufträge warten nur SILENT_WAIT_MS auf die Antwort. */
  private silent: boolean = false;
  /** Zählt in diesem Feld, wie oft ein Leerzeichen zurückgehalten wurde und wie „. “ hinausging (ein Aufruf oder zwei). */
  private spacesHeld: number = 0;
  /** Hat der Nutzer das Zurückhalten fest eingeschaltet (Teil 38)? Nur für den Bericht. */
  private holdForced: boolean = false;
  private spaceMerged: number = 0;
  private spacePairs: number = 0;
  /** Der Cursor-Test (Teil 45): misst Lesen, Setzen und Schritte des Cursors im Feld. */
  private readonly probe: CursorProbe = new CursorProbe();
  /** Der Test ist bestellt und wartet darauf, dass die Tastatur still wird. */
  private probeWaiting: boolean = false;
  /** Wird gerufen, wenn der Test endet oder abgebrochen wird (die Anzeige setzt sich damit zurück). */
  private probeDone: (() => void) | undefined = undefined;

  /** Gilt der Schalter „träge Apps“ (Teil 38, ab Teil 39 auch für den Cursor)? Setzt die Laufzeit; ohne sie gilt er nicht. */
  slowFields: (() => boolean) | undefined = undefined;
  /** Teil 62: Die gewählte Art, ein Wort zu ersetzen; ohne Laufzeit gilt „wie bisher“. */
  replaceMode: (() => ReplaceMode) | undefined = undefined;
  /** Teil 62: In diesem Feld ging „markieren“ oder „Vorschautext“ nicht; bis zum nächsten Feld gilt wieder Löschen und Einfügen. */
  private replaceBroken: boolean = false;
  /** Teil 62: Wörter in Folge, bei denen die gewählte Art nicht ging und der bisherige Weg einsprang. */
  private replaceMisses: number = 0;
  /** Teil 63: Wann zuletzt ein Auftrag ausging, dessen Cursormeldung sich nicht über sentAt zuordnen lässt. */
  private untrackedAt: number = 0;
  private loggedReplace: number = 0;
  /** Nimmt den Bericht des Cursor-Tests entgegen (Teil 45); die Tastatur schreibt ihn in den Lebenslauf. */
  onProbeReport: ((report: string) => void) | undefined = undefined;

  constructor() {
    this.pilot.epoch = (): number => this.caretEpoch;
    this.pilot.slowFields = (): boolean => this.slowOn();
  }

  private slowOn(): boolean {
    return this.slowFields !== undefined && this.slowFields();
  }

  attach(client: inputMethodEngine.InputClient, tracking: boolean): void {
    // Ein zurückgehaltenes Leerzeichen gehört noch zum alten Feld und geht dorthin hinaus.
    this.flushHeld();
    this.generation++;
    this.cancelProbe();
    this.caretEpoch++;
    this.pilot.attach();
    this.cancelRefresh();
    this.dropHeld();
    this.sentAt = [];
    this.sentDelta = [];
    this.reportCaret = -1;
    this.applyMs = 0;
    this.lagWindow = [];
    this.silentRun = 0;
    this.silent = false;
    this.spacesHeld = 0;
    this.spaceMerged = 0;
    this.spacePairs = 0;
    this.client = client;
    this.tracking = tracking;
    this.paused = false;
    this.mirror = '';
    this.complete = false;
    this.known = false;
    this.selection = false;
    this.pending = 0;
    this.inFlight = 0;
    this.refreshing = false;
    this.readFailures = 0;
    this.readsDisabled = false;
    this.loggedResults = 0;
    this.loggedProblems = 0;
    this.loggedSlow = false;
    this.blind = false;
    this.staleReads = 0;
    this.startLost = false;
    this.invalidated = false;
    this.loggedBlind = 0;
    this.ackMs = 0;
    this.loggedExternal = 0;
    this.loggedEnter = 0;
    this.loggedSpace = 0;
    this.replaceBroken = false;
    this.replaceMisses = 0;
    this.loggedReplace = 0;
    this.untrackedAt = 0;
    if (tracking) {
      this.scheduleRefresh(SEED_DELAY_MS);
    }
  }

  detach(): void {
    this.flushHeld();
    this.generation++;
    this.cancelProbe();
    this.caretEpoch++;
    this.pilot.detach();
    this.cancelRefresh();
    this.dropHeld();
    this.sentAt = [];
    this.sentDelta = [];
    this.reportCaret = -1;
    this.client = undefined;
    this.tracking = false;
    this.paused = false;
    this.mirror = '';
    this.complete = false;
    this.known = false;
    this.selection = false;
    this.pending = 0;
    this.inFlight = 0;
    this.refreshing = false;
    this.blind = false;
    this.staleReads = 0;
    this.startLost = false;
    this.invalidated = false;
  }

  /**
   * Das System meldet das Ende der Eingabe. Der Client wird nicht verworfen: Käme das Ereignis verspätet,
   * nachdem schon ein neues Feld begonnen hat, würde sonst das Tippen abgeschaltet. Gelesen wird nicht mehr.
   */
  suspend(): void {
    this.cancelRefresh();
    this.mutations++;
    this.caretEpoch++;
    this.paused = true;
    this.mirror = '';
    this.complete = false;
    this.known = false;
    this.selection = false;
    this.blind = false;
  }

  /** Das Feld wurde privat oder nicht mehr privat. */
  setTracking(tracking: boolean): void {
    if (tracking === this.tracking) {
      return;
    }
    this.tracking = tracking;
    this.mutations++;
    this.mirror = '';
    this.complete = false;
    this.known = false;
    this.blind = false;
    this.staleReads = 0;
    this.startLost = false;
    this.cancelRefresh();
    if (tracking && this.client !== undefined) {
      this.scheduleRefresh(SEED_DELAY_MS);
    }
  }

  tail(): string {
    return this.mirror;
  }

  /** Enthält tail() den ganzen Text vor dem Cursor? */
  isComplete(): boolean {
    return this.complete;
  }

  contextKnown(): boolean {
    return this.known;
  }

  hasSelection(): boolean {
    return this.selection;
  }

  /** Führt die Tastatur den Text vor dem Cursor selbst mit, weil das Feld ihn nicht liefert? */
  isBlind(): boolean {
    return this.blind;
  }

  /** War der Cursor seit dem letzten Aufruf von außen bewegt worden? Setzt die Meldung zurück. */
  takeInvalidated(): boolean {
    const value: boolean = this.invalidated;
    this.invalidated = false;
    return value;
  }

  commitText(text: string, kind: TypedKind = TypedKind.TEXT): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    if (text.length === 0) {
      return;
    }
    const replaces: boolean = this.takeSelection();
    this.mutations++;
    this.appendMirror(text);
    this.enqueue(this.stamped(new WriteJob(JobKind.INSERT, client, this.generation, text, 0), kind, Clock.nowMs()));
    if (replaces) {
      this.invalidateText();
    }
  }

  /**
   * Leertaste. Mit allowDouble wird das Leerzeichen davor zu „. “. Der Aufrufer sagt damit, dass die Taste zuvor ein
   * Leerzeichen hinter ein Wort geschrieben hat; die Tastatur muss das nicht aus dem Textende ablesen können (es ist in
   * Apps, die ihre Antworten verzögern, oft gerade unbekannt). Kennt sie das Textende und widerspricht es, bleibt es bei
   * einem Leerzeichen.
   *
   * Mit mayDouble sagt der Aufrufer, dass dieses Leerzeichen hinter einem Wort steht und ein zweites es zu „. “ machen würde.
   * In trägen Feldern (siehe HOLD_SPACE_MS) wird es dann kurz zurückgehalten: Kommt das zweite, geht „. “ in einem Aufruf hinaus.
   */
  commitSpace(allowDouble: boolean, mayDouble: boolean = false, forceHold: boolean = false): void {
    this.holdForced = forceHold;
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    const mirrorAgrees: boolean = this.mirror.length === 0 || this.mirror.endsWith(' ');
    if (allowDouble && !(this.tracking && !this.selection && mirrorAgrees) && this.loggedSpace < MAX_LOGGED_RESULTS) {
      // Die Tastatur wollte „. “ schreiben, das Feld widerspricht: im Protokoll steht, woran es lag (ohne Text).
      this.loggedSpace++;
      Log.info('Eingabe', `Doppel-Leertaste nicht ausgeführt: Verfolgung ${this.tracking}, Auswahl ${this.selection}, Textende passt ${mirrorAgrees}`);
    }
    if (allowDouble && this.tracking && !this.selection && mirrorAgrees) {
      this.mutations++;
      if (this.mirror.length > 0) {
        this.mirror = this.mirror.substring(0, this.mirror.length - 1) + '. ';
      } else {
        this.appendMirror('. ');
      }
      if (this.takeHeld(client)) {
        // Das erste Leerzeichen ist nie ins Feld gegangen: Es gibt nichts zu löschen, „. “ geht als eine Einfügung hinaus.
        this.spaceMerged++;
        this.enqueue(this.stamped(new WriteJob(JobKind.INSERT, client, this.generation, '. ', 0), TypedKind.SPACE,
          Clock.nowMs()));
        return;
      }
      this.spacePairs++;
      const pair: WriteJob = new WriteJob(JobKind.DOUBLE_SPACE, client, this.generation, '', 0);
      // Teil 65: Ist „Markieren und überschreiben“ gewählt (Knopf L blau), wird das Leerzeichen markiert und mit „. “ überschrieben, statt
      // gelöscht und ersetzt: Felder, die nach dem Löschen den Cursor ans Textende setzen (Live-Chat in EasyAbroad), schrieben „. “ sonst ans Ende.
      pair.mode = this.markWanted() ? ReplaceMode.MARK : ReplaceMode.DIRECT;
      this.enqueue(this.stamped(pair, TypedKind.SPACE, Clock.nowMs()));
      return;
    }
    const reason: HoldReason = mayDouble ? this.holdReason(forceHold) : HoldReason.NONE;
    if (reason !== HoldReason.NONE) {
      this.noteHold(reason);
      this.holdSpace(client);
      return;
    }
    this.commitText(' ', TypedKind.SPACE);
  }

  /**
   * Teil 50: Behandelt die Tastatur dieses Feld gerade als träge? Dieselben Bedingungen wie beim Zurückhalten des Leerzeichens, dazu
   * Felder, deren Text sich nicht lesen lässt. Nur für die Messwerte: Sie trennen normale von trägen Feldern.
   */
  private sluggish(): boolean {
    return this.blind || Math.max(this.applyMs, this.pilot.stepEstimateMs) >= HOLD_LAG_MS ||
      (this.slowOn() && !this.provenFast());
  }

  /** Teil 50: Vermerkt am Auftrag, wann die Taste kam und ob das Feld da als träge galt; gibt den Auftrag zurück. */
  private stamped(job: WriteJob, kind: TypedKind, at: number): WriteJob {
    job.stamps.push(new Stamp(kind, at, this.sluggish()));
    return job;
  }

  /**
   * Aus welchem Grund hält die Tastatur ein Leerzeichen hinter einem Wort kurz zurück (HoldReason.NONE: gar nicht)? Nur in trägen Feldern, die ihre
   * Cursorstelle melden oder Schritte langsam anwenden. Teil 53: Dieselbe Entscheidung wie zuvor, nur mit dem Grund dazu.
   */
  private holdReason(forced: boolean): HoldReason {
    if (!this.tracking || this.selection || this.paused) {
      return HoldReason.NONE;
    }
    if (this.applyMs >= HOLD_LAG_MS) {
      return HoldReason.LAG;
    }
    if (this.pilot.stepEstimateMs >= HOLD_LAG_MS) {
      return HoldReason.STEP;
    }
    // Teil 38: Der Schalter „träge Apps“ gilt unabhängig davon, ob das Feld seine Cursorstelle meldet. Teil 39: Nicht in Feldern,
    // die sich als schnell erwiesen haben (sie melden und brauchen weniger als HOLD_LAG_MS); dort gäbe es nur eine Verzögerung.
    return (forced || this.slowOn()) && !this.provenFast() ? HoldReason.SWITCH : HoldReason.NONE;
  }

  /** Teil 53: Zählt den Grund fürs Zurückhalten eines Leerzeichens. */
  private noteHold(reason: HoldReason): void {
    const counts: CallCounts = Metrics.get().calls;
    if (reason === HoldReason.LAG) {
      counts.heldByLag++;
    } else if (reason === HoldReason.STEP) {
      counts.heldByStep++;
    } else {
      counts.heldBySwitch++;
    }
  }

  /** Teil 53: Gilt das Feld als stumm (es bestätigt Aufträge nicht, die Tastatur wartet nur kurz)? */
  get silentField(): boolean {
    return this.silent;
  }

  /** Hat das Feld seine Eingaben gemeldet, und zwar schnell? Dann hilft Zurückhalten nicht, es verzögert nur. */
  private provenFast(): boolean {
    return this.applyMs > 0 && this.applyMs < HOLD_LAG_MS;
  }

  /** Schreibt das Leerzeichen in die Mitschrift und hält den Auftrag zurück; nach HOLD_SPACE_MS geht er hinaus, spätestens vor jedem anderen Zugriff. */
  private holdSpace(client: inputMethodEngine.InputClient): void {
    this.flushHeld();
    this.mutations++;
    this.appendMirror(' ');
    this.spacesHeld++;
    this.caretEpoch++;
    // Der zurückgehaltene Auftrag zählt als ausstehend: Das Textende wird nicht gelesen, solange er nicht im Feld ist.
    this.pending++;
    this.lastMutationAt = Date.now();
    this.held = this.stamped(new WriteJob(JobKind.INSERT, client, this.generation, ' ', 0), TypedKind.SPACE, Clock.nowMs());
    this.heldTimer = Safe.later('Leerzeichen zurückhalten', (): void => {
      this.heldTimer = -1;
      this.flushHeld();
    }, HOLD_SPACE_MS);
  }

  /** Nimmt das zurückgehaltene Leerzeichen zurück (es geht nie ins Feld). Ergebnis: wahr, wenn eines da war und zu diesem Feld gehörte. */
  private takeHeld(client: inputMethodEngine.InputClient): boolean {
    const job: WriteJob | undefined = this.held;
    if (job === undefined) {
      return false;
    }
    this.held = undefined;
    if (this.heldTimer !== -1) {
      clearTimeout(this.heldTimer);
      this.heldTimer = -1;
    }
    if (job.client !== client || job.generation !== this.generation) {
      return false;
    }
    this.pending = Math.max(0, this.pending - job.weight);
    return true;
  }

  /**
   * Schickt ein zurückgehaltenes Leerzeichen jetzt ab: Es kommt vor allem, was danach kommt, in die Warteschlange. Mit start wird die
   * Warteschlange gleich angestoßen; wer gleich selbst einen Auftrag anhängt, lässt das aus, damit beide Einfügungen zu einem
   * Aufruf zusammenfließen (das Leerzeichen und der nächste Buchstabe).
   */
  private flushHeld(start: boolean = true): void {
    const job: WriteJob | undefined = this.held;
    if (job === undefined) {
      return;
    }
    this.held = undefined;
    if (this.heldTimer !== -1) {
      clearTimeout(this.heldTimer);
      this.heldTimer = -1;
    }
    this.jobs.push(job);
    if (start) {
      this.pump();
    }
  }

  /** Verwirft ein zurückgehaltenes Leerzeichen ohne es zu schreiben (neues Feld, Ende der Eingabe). */
  private dropHeld(): void {
    this.held = undefined;
    if (this.heldTimer !== -1) {
      clearTimeout(this.heldTimer);
      this.heldTimer = -1;
    }
  }

  /**
   * Ersetzt die letzten count Zeichen vor dem Cursor durch text. Ist das Textende bekannt, wird nur der Teil gelöscht und
   * neu geschrieben, der sich wirklich ändert („nciht“ zu „nicht“ lässt „n“ stehen): Der Nutzer sieht weniger Flackern,
   * und das Feld bekommt höchstens zwei Aufrufe (ein Löschen, ein Einfügen) statt einer Kette einzelner Löschungen.
   */
  replaceTail(count: number, text: string): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    if (count <= 0) {
      this.commitText(text);
      return;
    }
    const startedAt: number = Clock.nowMs();
    const known: boolean = this.tracking && this.mirror.length >= count;
    const expected: string = known ? this.mirror.substring(this.mirror.length - count) : '';
    const plan: ReplacePlan = known ? planReplace(expected, text) : new ReplacePlan(count, text);
    if (plan.drop === 0 && plan.insert.length === 0) {
      return;
    }
    const selected: boolean = this.selection;
    const replaces: boolean = this.takeSelection();
    this.mutations++;
    if (this.tracking) {
      this.dropMirror(plan.drop);
      this.appendMirror(plan.insert);
    }
    const mode: ReplaceMode = this.replaceModeFor(selected || replaces, plan, count, text);
    if (mode !== ReplaceMode.DIRECT) {
      // Teil 62: Ein Auftrag mit mehreren Aufrufen; der Text im Feld ist danach derselbe wie bei Löschen und Einfügen.
      const job: WriteJob = new WriteJob(JobKind.REPLACE, client, this.generation, text, count);
      job.mode = mode;
      job.plan = plan;
      job.expected = expected;
      this.enqueue(job);
      if (replaces) {
        this.invalidateText();
      }
      return;
    }
    // Zwei Aufträge nacheinander (Löschen, Einfügen): Das Feld bekommt sie, sobald es das Löschen bestätigt hat, spätestens
    // nach ACK_WAIT_MS, und folgende Tasten reihen sich dahinter ein. Weniger Wartezeit als bei einem Auftrag, der beide
    // Antworten abwartet, und die Reihenfolge bleibt gewahrt wie bei jeder anderen Eingabe.
    // Teil 50: Die Zeit des Ersetzens zählt bis zur Antwort auf den letzten Auftrag (Einfügen, sonst Löschen).
    if (plan.drop > 0) {
      const erase: WriteJob = new WriteJob(JobKind.DELETE, client, this.generation, '', plan.drop);
      this.enqueue(plan.insert.length > 0 ? erase : this.stamped(erase, TypedKind.CORRECTION, startedAt));
    }
    if (plan.insert.length > 0) {
      this.enqueue(this.stamped(new WriteJob(JobKind.INSERT, client, this.generation, plan.insert, 0),
        TypedKind.CORRECTION, startedAt));
    }
    if (replaces) {
      this.invalidateText();
    }
  }

  /** Teil 65: Ist Markieren und Überschreiben gewählt (Knopf L blau) und in diesem Feld nicht als unmöglich erkannt? */
  private markWanted(): boolean {
    const choose: (() => ReplaceMode) | undefined = this.replaceMode;
    return choose !== undefined && !this.replaceBroken && choose() !== ReplaceMode.DIRECT;
  }

  /**
   * Teil 62: Die Art, in der dieses Wort ersetzt wird. Bei einer Auswahl im Feld, ohne Ersatztext oder ohne etwas zu löschen, und wo die
   * gewählte Art im Feld nicht ging, bleibt es beim bisherigen Weg (Löschen, dann Einfügen als zwei Aufträge).
   */
  private replaceModeFor(selected: boolean, plan: ReplacePlan, count: number, text: string): ReplaceMode {
    const choose: (() => ReplaceMode) | undefined = this.replaceMode;
    if (selected || choose === undefined) {
      return ReplaceMode.DIRECT;
    }
    const wanted: ReplaceMode = choose();
    if (wanted === ReplaceMode.PAUSE) {
      return plan.drop > 0 && plan.insert.length > 0 ? ReplaceMode.PAUSE : ReplaceMode.DIRECT;
    }
    if ((wanted === ReplaceMode.MARK || wanted === ReplaceMode.PREVIEW) && !this.replaceBroken) {
      return count > 0 && text.length > 0 ? wanted : ReplaceMode.DIRECT;
    }
    return ReplaceMode.DIRECT;
  }

  /** Nimmt die letzten count Einheiten aus der Mitschrift; ist sie danach leer, ist davor Unbekanntes. */
  private dropMirror(count: number): void {
    if (count <= 0) {
      return;
    }
    this.mirror = this.mirror.substring(0, Math.max(0, this.mirror.length - count));
    if (this.mirror.length === 0 && !this.complete) {
      if (this.blind) {
        this.startLost = true;
      } else {
        this.known = false;
        this.scheduleRefresh(QUIET_MS);
      }
    }
  }

  /**
   * Löschen vor dem Cursor; zusammengesetzte Zeichen werden ganz entfernt: Surrogatpaare und Emoji mit Hautton,
   * Variantenselektor oder Joiner-Folge (zum Beispiel eine Familie) fallen mit einem Rückschritt weg. Kennt die
   * Tastatur den Text vor dem Cursor nicht, löscht sie eine Einheit.
   */
  backspace(): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    const replaces: boolean = this.takeSelection();
    this.mutations++;
    let count: number = 1;
    if (this.tracking && this.mirror.length > 0) {
      count = Math.max(1, lastClusterLength(this.mirror));
      this.mirror = this.mirror.substring(0, this.mirror.length - count);
      if (this.mirror.length === 0 && !this.complete) {
        if (this.blind) {
          // Das Feld lässt sich nicht lesen: Die Mitschrift ist aufgebraucht, davor liegt Unbekanntes.
          this.startLost = true;
        } else {
          this.known = false;
          this.scheduleRefresh(QUIET_MS);
        }
      }
    } else if (this.tracking && this.mirror.length === 0 && (this.blind || !this.known)) {
      // Es wird Text gelöscht, den die Tastatur nicht kennt.
      this.complete = false;
      this.startLost = true;
    }
    this.enqueue(this.stamped(new WriteJob(JobKind.DELETE, client, this.generation, '', count), TypedKind.ERASE,
      Clock.nowMs()));
    if (replaces) {
      this.invalidateText();
    }
  }

  /**
   * Bewegt den Cursor um steps Zeichen. Der Text vor dem Cursor ist danach unbekannt und wird nach einer Ruhepause
   * neu gelesen; bis dahin schlägt die Tastatur nichts vor.
   */
  moveCursor(move: CursorMove, steps: number, exact: boolean = false): void {
    this.enqueueMove(JobKind.CURSOR, move, steps, exact);
  }

  /**
   * Wie viel mal die übliche Strecke der Finger auf der Leertaste je Zeichen wandern muss. In Feldern, die die Cursorschritte
   * langsam anwenden, wächst sie, damit der Cursor dem Finger folgen kann.
   */
  get cursorGearing(): number {
    return this.pilot.gearing;
  }

  /**
   * Teil 45: Startet den Cursor-Test im verbundenen Feld (siehe CursorProbe). Er wartet, bis die Tastatur nichts mehr schreibt,
   * misst dann nacheinander Lesen, Setzen und Schritte des Cursors und gibt den Bericht an onProbeReport. done wird gerufen, wenn
   * der Test endet oder abgebrochen wird (zum Beispiel weil das Feld wechselt). Wahr, wenn der Test beginnt; falsch ohne
   * verbundenes Feld oder wenn schon einer läuft.
   */
  runCursorTest(done: () => void): boolean {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined || this.probe.active || this.probeWaiting) {
      return false;
    }
    this.probeWaiting = true;
    this.probeDone = done;
    this.startProbe(client, this.generation, 0);
    return true;
  }

  private startProbe(client: inputMethodEngine.InputClient, gen: number, tries: number): void {
    if (!this.probeWaiting || gen !== this.generation || this.client !== client) {
      return;
    }
    if (this.busy() && tries < PROBE_IDLE_TRIES) {
      Safe.later('Cursortest', (): void => {
        this.startProbe(client, gen, tries + 1);
      }, PROBE_IDLE_MS);
      return;
    }
    this.probeWaiting = false;
    this.flushHeld();
    this.probe.run(client, (report: string): void => {
      this.finishProbe(report);
    }, (report: string): void => {
      const sink: ((report: string) => void) | undefined = this.onProbeReport;
      if (sink !== undefined) {
        sink(report);
      }
    });
  }

  /** Der Test ist durch: Der Cursor steht woanders, als die Tastatur weiß; der Bericht geht an den Lebenslauf. */
  private finishProbe(report: string): void {
    this.caretEpoch++;
    this.lastMutationAt = Date.now();
    this.invalidateText();
    const sink: ((report: string) => void) | undefined = this.onProbeReport;
    if (sink !== undefined) {
      sink(report);
    }
    const done: (() => void) | undefined = this.probeDone;
    this.probeDone = undefined;
    if (done !== undefined) {
      done();
    }
  }

  /** Bricht einen laufenden oder bestellten Test ab (das Feld wechselt oder endet). */
  private cancelProbe(): void {
    this.probeWaiting = false;
    // Auch ein abgebrochener Test hinterlässt eine Spur im Bericht (der Stand bis dahin).
    const partial: string = this.probe.cancel();
    const sink: ((report: string) => void) | undefined = this.onProbeReport;
    if (partial.length > 0 && sink !== undefined) {
      sink(partial);
    }
    const done: (() => void) | undefined = this.probeDone;
    this.probeDone = undefined;
    if (done !== undefined) {
      done();
    }
  }

  /** Teil 48: Die Arbeitsweise des Cursors (nur die Entwickleranzeige ändert sie). */
  get cursorStyle(): CursorStyle {
    return this.pilot.style;
  }

  setCursorStyle(style: CursorStyle): void {
    this.pilot.style = style;
  }

  /** Was der Cursorweg in diesem Feld erfahren hat, als ein Satz für die Entwickler-Seite (leer, wenn der Cursor nicht bewegt wurde). */
  cursorSummary(): string {
    return this.pilot.describe();
  }

  /** Erweitert die Auswahl um steps Zeichen in die Richtung (wie Umschalt + Pfeiltaste). */
  selectMove(move: CursorMove, steps: number): void {
    this.enqueueMove(JobKind.SELECT, move, steps, false);
  }

  /** Alles auswählen, Ausschneiden, Kopieren oder Einfügen: Das Feld führt es selbst aus. */
  editAction(action: EditAction): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    const job: WriteJob = new WriteJob(JobKind.ACTION, client, this.generation, '', 0);
    job.action = action;
    if (action === EditAction.SELECT_ALL) {
      this.selection = true;
      this.invalidateText();
    } else if (action !== EditAction.COPY) {
      this.selection = false;
      this.invalidateText();
    }
    this.enqueue(job);
  }

  private enqueueMove(kind: JobKind, move: CursorMove, steps: number, exact: boolean): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    if (steps < 1) {
      return;
    }
    const count: number = Math.floor(steps);
    // Ein zurückgehaltenes Leerzeichen steht vor jeder Cursorbewegung in der Warteschlange.
    this.flushHeld();
    // Das Ereignis des Feldes bestätigt oder berichtigt die Annahme: Auswahl erweitern gibt (fast sicher) eine
    // Auswahl, den Cursor bewegen hebt sie auf.
    this.selection = kind === JobKind.SELECT;
    this.invalidateText();
    if (kind === JobKind.CURSOR && this.netAgainstQueued(client, move, count)) {
      return;
    }
    const job: WriteJob = new WriteJob(kind, client, this.generation, '', count);
    job.move = move;
    job.exact = exact;
    this.enqueue(job);
  }

  /**
   * Wandert der Finger zurück, bevor der letzte Cursorauftrag abgeschickt wurde, heben sich die Wege auf: Der wartende Auftrag
   * schrumpft (oder kehrt die Richtung um), statt dass das Feld erst hin und dann zurück bewegt wird. Ergebnis: wahr, wenn die
   * Bewegung darin aufgegangen ist.
   */
  private netAgainstQueued(client: inputMethodEngine.InputClient, move: CursorMove, count: number): boolean {
    if (this.jobs.length === 0) {
      return false;
    }
    const last: WriteJob = this.jobs[this.jobs.length - 1];
    if (last.kind !== JobKind.CURSOR || last.generation !== this.generation || last.client !== client ||
      !isOpposite(last.move, move)) {
      return false;
    }
    const rest: number = last.count - count;
    if (rest > 0) {
      last.count = rest;
    } else if (rest === 0) {
      this.jobs.pop();
      this.pending = Math.max(0, this.pending - last.weight);
    } else {
      last.move = move;
      last.count = -rest;
    }
    this.lastMutationAt = Date.now();
    return true;
  }

  /**
   * Ersetzt eine Eingabe die Auswahl im Feld, ist der Text vor dem neuen Cursor nicht mehr der gespiegelte. Ergebnis:
   * wahr, wenn eine Auswahl bestand (dann ruft der Aufrufer nach dem Schreiben invalidateText).
   */
  private takeSelection(): boolean {
    if (!this.selection || !this.tracking) {
      return false;
    }
    this.selection = false;
    return true;
  }

  /**
   * Der Text vor dem Cursor hat sich geändert, ohne dass die Tastatur ihn kennt (Cursor bewegt, Auswahl, Ausschneiden,
   * Einfügen): Die Mitschrift ist ungültig, das Textende wird nach einer Ruhepause neu gelesen. Die Tastatur wird nur
   * benachrichtigt, wenn sie den Text bis eben kannte; die Bewegung des Cursors in Schritten löst so nicht jedes Mal
   * eine Neuberechnung aus.
   */
  private invalidateText(): void {
    if (!this.tracking || this.paused || this.client === undefined) {
      return;
    }
    const wasKnown: boolean = this.known;
    this.mutations++;
    this.mirror = '';
    this.complete = false;
    this.startLost = true;
    this.invalidated = true;
    if (this.blind) {
      // Das Textende lässt sich nicht lesen: Die Tastatur führt es ab hier neu mit. Ein Leseversuch bleibt möglich.
      if (!this.readsDisabled) {
        this.scheduleRefresh(QUIET_MS);
      }
    } else {
      this.known = false;
      this.scheduleRefresh(QUIET_MS);
    }
    if (wasKnown) {
      this.notify();
    }
  }

  /**
   * Enter: entweder ein Zeilenumbruch oder die Aktion des Feldes (Suchen, Senden, Fertig). Für die Aktion braucht das
   * Feld den Typ seiner Eingabetaste (enterKeyType aus den Eigenschaften des Feldes): Felder von Apps mit ArkUI, etwa die
   * Suchleiste des Huawei-Browsers, führen „Suchen“ nur aus, wenn dieser Typ ankommt; der Wert 1 allein löste dort nichts aus.
   */
  sendEnter(newline: boolean, enterKeyType: number): void {
    if (newline) {
      this.commitText('\n');
      return;
    }
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined) {
      this.noteDropped();
      return;
    }
    this.mutations++;
    this.enqueue(new WriteJob(JobKind.ENTER, client, this.generation, '', enterKeyType));
    if (this.tracking) {
      this.scheduleRefresh(ENTER_REFRESH_MS);
    }
  }

  /**
   * Der Cursor hat sich bewegt. Direkt nach eigenen Änderungen ist das erwartet; sonst hat der Nutzer in
   * das Feld getippt oder die App hat den Text geändert, und das gespiegelte Textende ist ungültig.
   */
  onSelectionChange(oldBegin: number, oldEnd: number, newBegin: number, newEnd: number): void {
    const moved: boolean = oldBegin !== newBegin || oldEnd !== newEnd;
    // Apps mit eigenem Eingabefeld melden manchmal -1 oder gleiche Werte in anderer Form: Eine Auswahl gibt es nur bei zwei gültigen, verschiedenen Enden.
    this.selection = newBegin >= 0 && newEnd >= 0 && newBegin !== newEnd;
    if (!moved || this.client === undefined) {
      return;
    }
    // Der Cursor-Test hört mit; seine Schritte gehen den Pilot nichts an.
    this.probe.noteSelection(newBegin, newEnd);
    // Der Pilot misst an den Meldungen, wie weit das Feld mit den Cursorschritten ist (auch bei eigenen Schritten).
    if (!this.probe.active) {
      this.pilot.noteSelection(oldBegin, oldEnd, newBegin, newEnd);
    }
    // Teil 56: Eine Meldung, die zu einer offenen eigenen Eingabe gehört (noch nicht gemeldet, höchstens APPLY_MAX_MS alt), ist deren Folge,
    // auch wenn sie später kommt als das Zeitfenster für eigene Änderungen. Browser und Web-Felder melden die Cursorstelle oft erst nach
    // Hunderten Millisekunden; früher galt sie dann als „Cursor von außen bewegt“, die Mitschrift wurde verworfen und das Textende neu gelesen.
    const paired: boolean = this.noteApplied(newBegin, newEnd);
    const sinceMs: number = Date.now() - this.lastMutationAt;
    const own: boolean = paired || this.busy() || sinceMs < this.ownWindowMs();
    if (!own) {
      // Der Cursor steht woanders, als es die Tastatur weiß: Eine gelesene Stelle gilt nicht mehr (auch in privaten Feldern).
      this.caretEpoch++;
    }
    if (!this.tracking || this.paused || own) {
      return;
    }
    if (this.loggedExternal < MAX_LOGGED_RESULTS) {
      this.loggedExternal++;
      Log.info('Eingabe', `Cursor von außen bewegt (${sinceMs} ms nach der letzten eigenen Änderung, Fenster ${this.ownWindowMs()} ms)`);
    }
    Metrics.get().calls.externalMoves++;
    this.mutations++;
    this.mirror = '';
    this.complete = false;
    this.startLost = true;
    this.invalidated = true;
    if (this.blind) {
      // Das Textende lässt sich nicht lesen: Die Tastatur führt es ab hier neu mit. Ein Leseversuch bleibt möglich.
      if (!this.readsDisabled) {
        this.scheduleRefresh(QUIET_MS);
      }
    } else {
      this.known = false;
      this.scheduleRefresh(QUIET_MS);
    }
    this.notify();
  }

  /** So lange nach einer eigenen Änderung gilt eine Cursorbewegung noch als von ihr verursacht. */
  private ownWindowMs(): number {
    const slowest: number = Math.max(this.ackMs, this.pilot.stepEstimateMs);
    return Math.min(OWN_WINDOW_MAX_MS, Math.max(OWN_WINDOW_MS, slowest * 2 + 200));
  }

  private appendMirror(text: string): void {
    if (!this.tracking) {
      return;
    }
    this.mirror += text;
    if (this.mirror.length > MIRROR_LIMIT) {
      this.mirror = this.mirror.substring(this.mirror.length - TAIL_LENGTH);
      this.complete = false;
      this.startLost = true;
    }
  }

  private scheduleRefresh(delayMs: number): void {
    this.cancelRefresh();
    this.refreshTimer = Safe.later('Textende neu lesen', (): void => {
      this.refreshTimer = -1;
      this.refresh();
    }, delayMs);
  }

  private cancelRefresh(): void {
    if (this.refreshTimer !== -1) {
      clearTimeout(this.refreshTimer);
      this.refreshTimer = -1;
    }
  }

  /**
   * Liest das Textende neu, ohne die Schreib-Warteschlange zu benutzen. Läuft noch ein Schreibzugriff, wird
   * später gelesen. Die Antwort wird verworfen, wenn inzwischen lokal geändert wurde. Bleibt die Antwort aus
   * oder scheitert das Lesen mehrmals, wird in diesem Feld nicht mehr mitgelesen.
   */
  private refresh(): void {
    const client: inputMethodEngine.InputClient | undefined = this.client;
    if (client === undefined || !this.tracking || this.paused || this.readsDisabled || this.refreshing) {
      return;
    }
    if (this.pilot.style === CursorStyle.BUNDLED) {
      // Teil 48: Im Cursor-Modus „Gebündelt, ohne Lesen“ fragt die Tastatur das Feld nicht nach seinem Text (die Mitschrift gilt).
      this.goBlind('Lesen ausgeschaltet (Cursor-Modus)');
      return;
    }
    if (this.busy()) {
      this.scheduleRefresh(QUIET_MS);
      return;
    }
    const mark: number = this.mutations;
    const gen: number = this.generation;
    this.refreshing = true;
    let finished: boolean = false;
    let timer: number = -1;
    const finish = (text: string | undefined): void => {
      if (finished) {
        return;
      }
      finished = true;
      if (timer !== -1) {
        clearTimeout(timer);
      }
      if (gen !== this.generation) {
        return;
      }
      this.refreshing = false;
      if (!this.tracking || this.paused) {
        return;
      }
      if (text === undefined) {
        this.readFailures++;
        if (!this.known) {
          this.goBlind('Textende nicht lesbar');
        }
        if (this.readFailures >= MAX_READ_FAILURES) {
          this.readsDisabled = true;
          Log.warn('Eingabe', 'Textende wird in diesem Feld nicht mehr gelesen');
        } else {
          this.scheduleRefresh(RETRY_MS);
        }
        return;
      }
      this.readFailures = 0;
      if (mark !== this.mutations) {
        if (!this.known) {
          this.staleReads++;
          if (this.staleReads >= MAX_STALE_READS) {
            this.goBlind('Feld liest sich langsamer, als getippt wird');
          } else {
            this.scheduleRefresh(QUIET_MS);
          }
        }
        return;
      }
      this.staleReads = 0;
      this.blind = false;
      this.startLost = false;
      this.mirror = text;
      this.complete = text.length < TAIL_LENGTH;
      this.known = true;
      this.notify();
    };
    timer = Safe.later('Lesen des Textendes', (): void => {
      timer = -1;
      Log.warn('Eingabe', 'Lesen des Textendes: keine Antwort');
      finish(undefined);
    }, READ_TIMEOUT_MS);
    const readStart: number = Clock.nowMs();
    Metrics.get().calls.reads++;
    try {
      client.getForward(TAIL_LENGTH).then((text: string): void => {
        Metrics.get().readTime.add(Clock.nowMs() - readStart);
        finish(text);
      }).catch((err: Error): void => {
        Log.fail('Eingabe', 'Textende nicht lesbar', err);
        finish(undefined);
      });
    } catch (e) {
      Log.fail('Eingabe', 'Textende nicht lesbar', e as Error);
      finish(undefined);
    }
  }

  /** Merkt, wann eine Eingabe hinausging; ihre Meldung der Cursorstelle zeigt später, wie lange das Feld brauchte. */
  private noteSent(job: WriteJob, at: number): void {
    // Teil 56: „. “ besteht aus Löschen (-1) und Einfügen (+2).
    const steps: number[] = job.kind === JobKind.DOUBLE_SPACE ? [-1, 2] :
      (job.kind === JobKind.INSERT ? [job.text.length] : (job.kind === JobKind.DELETE ? [-job.count] : []));
    for (let i: number = 0; i < steps.length && this.sentAt.length < SENT_LIMIT; i++) {
      this.sentAt.push(at);
      this.sentDelta.push(steps[i]);
    }
  }

  /**
   * Das Feld hat eine Cursorstelle gemeldet: Die älteste abgeschickte Eingabe, auf die noch gewartet wird, ist damit im Feld
   * angekommen. Die Zeit seit dem Abschicken ist die Trägheit des Feldes. Meldungen, die der Cursorweg selbst auslöst, zählen nicht.
   *
   * Teil 56: Der Rückgabewert sagt, ob die Meldung **bestätigt** die Folge einer eigenen Eingabe ist: Sie gehört zur ältesten offenen
   * Eingabe, und die gemeldete Stelle ist genau die zuvor gemeldete plus die Verschiebung dieser Eingabe. Nur dann gilt sie als eigen, auch
   * wenn sie später kommt als das Zeitfenster für eigene Änderungen. Eine Stelle, die dazu nicht passt (ein Tipp ins Feld), oder die erste
   * Meldung in einem Feld (noch keine Stelle bekannt) gilt wie bisher nur innerhalb des Zeitfensters als eigen.
   */
  private noteApplied(newBegin: number, newEnd: number): boolean {
    const collapsed: boolean = newBegin === newEnd;
    if (this.pilot.active) {
      this.reportCaret = collapsed ? newEnd : -1;
      return false;
    }
    const now: number = Date.now();
    while (this.sentAt.length > 0 && now - this.sentAt[0] > APPLY_MAX_MS) {
      this.sentAt.shift();
      this.sentDelta.shift();
    }
    const open: number = this.sentAt.length;
    const sent: number | undefined = this.sentAt.shift();
    const delta: number | undefined = this.sentDelta.shift();
    const counts: CallCounts = Metrics.get().calls;
    const before: number = this.reportCaret;
    this.reportCaret = collapsed ? newEnd : -1;
    if (sent === undefined || delta === undefined) {
      counts.reportsUnasked++;
      return false;
    }
    const confirmed: boolean = collapsed && before >= 0 && newEnd === before + delta;
    const lag: number = Math.max(0, now - sent);
    Metrics.get().applyLag.add(lag);
    if (open > 1) {
      // Mehrere Eingaben offen: Meldet das Feld weniger Cursorstellen, als die Tastatur Eingaben schickte, wäre die Zuordnung falsch.
      counts.reportsMixed++;
      return confirmed;
    }
    if (lag > LAG_MAX_MS) {
      counts.reportsLate++;
      return confirmed;
    }
    counts.reportsUsed++;
    this.lagWindow.push(lag);
    if (this.lagWindow.length > LAG_WINDOW) {
      this.lagWindow.shift();
    }
    const sorted: number[] = this.lagWindow.slice().sort((a: number, b: number): number => a - b);
    this.applyMs = Math.round(sorted[(sorted.length - 1) >> 1]);
    Metrics.get().applyAvg.add(this.applyMs);
    return confirmed;
  }

  /**
   * Was die Tastatur in diesem Feld über das Anwenden ihrer Eingaben erfuhr, als ein Satz für die Entwickler-Seite (nur Zahlen und
   * feste Wörter, nie Text aus dem Feld). Leer, wenn es nichts zu berichten gibt.
   */
  editSummary(): string {
    if (this.applyMs === 0 && this.spacesHeld === 0 && this.spaceMerged === 0 && this.spacePairs === 0) {
      return '';
    }
    const lag: string = this.applyMs > 0 ? `Eingabe nach ${this.applyMs} ms im Feld` : 'Feld meldet seine Eingaben nicht';
    const measured: boolean = this.applyMs >= HOLD_LAG_MS || this.pilot.stepEstimateMs >= HOLD_LAG_MS;
    const forced: boolean = this.holdForced || this.slowOn();
    let hold: string = 'Leerzeichen gehen sofort';
    if (measured) {
      hold = 'Leerzeichen werden zurückgehalten';
    } else if (forced) {
      hold = this.provenFast() ? 'Leerzeichen gehen sofort (Schalter an, Feld ist schnell)' : 'Leerzeichen werden fest zurückgehalten (Schalter)';
    }
    return `${lag}, ${hold}, ${this.spacesHeld} zurückgehalten, Doppel-Leertaste ${this.spaceMerged} als ein Schritt und ${this.spacePairs} als zwei`;
  }

  private notify(): void {
    if (this.onContextChanged !== undefined) {
      this.onContextChanged();
    }
  }

  /**
   * Das Feld liefert sein Textende nicht: Ab jetzt gilt die Mitschrift der eigenen Eingaben als Text vor dem
   * Cursor. Wurde der Anfang nicht verloren, gilt das Feld als leer gestartet; sonst ist der Anfang unbekannt.
   * Ein späterer Leseversuch, der gelingt und zum Stand passt, beendet den Blindmodus.
   */
  private goBlind(reason: string): void {
    if (this.blind || !this.tracking || this.paused || this.client === undefined) {
      return;
    }
    this.blind = true;
    this.known = true;
    this.complete = !this.startLost;
    if (this.loggedBlind < MAX_LOGGED_RESULTS) {
      this.loggedBlind++;
      Log.warn('Eingabe', `${reason}: Die Tastatur führt den Text vor dem Cursor selbst mit`);
    }
    this.notify();
  }

  /** Hängt einen Schreibzugriff an die Warteschlange. Zugriffe einer früheren Eingabesitzung werden übersprungen. */
  private enqueue(job: WriteJob): void {
    this.flushHeld(false);
    if (job.kind !== JobKind.CURSOR) {
      this.caretEpoch++;
    }
    this.pending++;
    this.lastMutationAt = Date.now();
    this.jobs.push(job);
    this.pump();
  }

  /** So lange hält der Auftrag die Warteschlange höchstens an; Cursoraufträge richten sich nach der Antwortzeit des Feldes. */
  private waitFor(job: WriteJob): number {
    if (this.silentFor(job)) {
      // Teil 53: In einem stummen Feld bringt das Warten nichts. „. “ besteht aus zwei Aufrufen mit je SILENT_WAIT_MS.
      return job.kind === JobKind.DOUBLE_SPACE ? SILENT_WAIT_MS * 3 : SILENT_WAIT_MS;
    }
    return job.kind === JobKind.CURSOR ? Math.max(job.waitMs, this.pilot.waitMs) : job.waitMs;
  }

  /** Teil 53: Geht dieser Auftrag mit der kurzen Wartezeit eines stummen Feldes hinaus? */
  private silentFor(job: WriteJob): boolean {
    // Teil 65: „. “ durch Markieren und Überschreiben hält die Warteschlange an, bis es fertig ist (Lesen, Markieren und Einfügen dauern in
    // trägen Feldern länger als die kurze Wartezeit; sonst käme das nächste Zeichen vor dem „. “ ins Feld).
    return this.silent && this.measures(job) && !(job.kind === JobKind.DOUBLE_SPACE && job.mode !== ReplaceMode.DIRECT);
  }

  /** Läuft noch etwas, das das Feld gerade erst anwendet? Dann ist sein Text zum Lesen noch nicht verlässlich. */
  private busy(): boolean {
    if (this.pending > 0 || this.pilot.active || this.probe.active) {
      return true;
    }
    return this.inFlight > 0 && Date.now() - this.lastDispatchAt < WRITE_TIMEOUT_MS;
  }

  /**
   * Führt gleichartige, noch wartende Aufträge in job zusammen (Einfügen und Löschen; Cursor und Auswahl in
   * dieselbe Richtung).
   */
  private coalesce(job: WriteJob): void {
    const merges: boolean = job.kind === JobKind.INSERT || job.kind === JobKind.DELETE ||
      job.kind === JobKind.CURSOR || job.kind === JobKind.SELECT;
    if (!merges) {
      return;
    }
    while (this.jobs.length > 0) {
      const next: WriteJob = this.jobs[0];
      if (next.kind !== job.kind || next.generation !== job.generation || next.move !== job.move) {
        return;
      }
      this.jobs.shift();
      job.absorb(next);
    }
  }

  /**
   * Schickt die Eingabetaste. Bei Aktionstypen (Los, Suchen, Senden, Weiter, Fertig, Zurück) geht der Typ des Feldes selbst
   * als Funktionstaste hinaus, so wie die Felder ihn erwarten. Lehnt die Schnittstelle das ab (falscher Wert oder Fehler),
   * folgt als Rückfall die Funktionstaste „Bestätigen“ (1). Hat der erste Weg geklappt, wird nichts doppelt gesendet.
   */
  private async sendEnterKey(client: inputMethodEngine.InputClient, enterKeyType: number): Promise<string> {
    if (enterKeyType >= ENTER_ACTION_FIRST && enterKeyType <= ENTER_ACTION_LAST) {
      try {
        const accepted: boolean = await client.sendKeyFunction(enterKeyType);
        if (accepted) {
          return 'true';
        }
      } catch (e) {
        this.noteFailure(e as Error);
      }
    }
    const result: boolean = await client.sendKeyFunction(KEY_FUNCTION_CONFIRM);
    return String(result);
  }

  /**
   * Wartet auf die Antwort eines Aufrufs höchstens ms. Ergebnis: „true“ oder „false“ (die Antwort des Feldes), „error“ (der
   * Aufruf scheiterte) oder „timeout“ (keine Antwort bis dahin; der Aufruf läuft weiter, ein späterer Fehler wird protokolliert).
   */
  private settle(call: Promise<boolean>, ms: number): Promise<string> {
    return new Promise<string>((resolve: (value: string) => void): void => {
      let done: boolean = false;
      const timer: number = Safe.later('Antwort des Feldes', (): void => {
        if (!done) {
          done = true;
          resolve('timeout');
        }
      }, ms);
      call.then((ok: boolean): void => {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(ok ? 'true' : 'false');
        }
      }).catch((err: Error): void => {
        this.noteFailure(err);
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve('error');
        }
      });
    });
  }

  /**
   * „. “ statt zwei Leerzeichen: das Leerzeichen davor löschen, dann „. “ einfügen. Auf die Antwort des Löschens wird nur
   * DOUBLE_SPACE_STEP_MS gewartet; bleibt sie aus, gilt das Löschen als angenommen (so wie jedes Tippen, dessen Antwort spät kommt),
   * und das Einfügen geht hinaus. Lehnt das Feld das Löschen ab (Fehler oder Antwort „false“), steht das Leerzeichen noch da; dann
   * folgt nur ein weiteres Leerzeichen, so wie ohne diese Funktion. Es entsteht nie „ . “. Die Mitschrift ist danach nicht mehr
   * sicher und wird neu gelesen.
   */
  private async executeDoubleSpace(job: WriteJob, client: inputMethodEngine.InputClient): Promise<string> {
    if (job.mode !== ReplaceMode.DIRECT) {
      const marked: string = await this.doubleSpaceInPlace(job, client);
      if (marked.length > 0) {
        return marked;
      }
    }
    const stepMs: number = this.silent ? SILENT_WAIT_MS : DOUBLE_SPACE_STEP_MS;
    const outcome: string = await this.settle(client.deleteForward(1), stepMs);
    if (outcome === 'false' || outcome === 'error') {
      if (this.loggedSpace < MAX_LOGGED_RESULTS) {
        this.loggedSpace++;
        Log.warn('Eingabe', `Doppel-Leertaste: Das Feld hat das Löschen des Leerzeichens abgelehnt (${outcome}), es folgt nur ein Leerzeichen`);
      }
      const plain: boolean = await client.insertText(' ');
      if (job.generation === this.generation) {
        this.invalidateText();
      }
      return String(plain);
    }
    if (outcome === 'timeout' && this.loggedSpace < MAX_LOGGED_RESULTS) {
      this.loggedSpace++;
      Log.warn('Eingabe', `Doppel-Leertaste: Das Feld antwortet auf das Löschen nicht innerhalb von ${stepMs} ms, das Einfügen folgt trotzdem`);
    }
    const result: boolean = await client.insertText('. ');
    return String(result);
  }

  /**
   * Teil 65: „. “ statt zwei Leerzeichen durch Markieren und Überschreiben: Das Leerzeichen vor dem Cursor wird markiert und mit „. “
   * überschrieben; es gibt kein Löschen, nach dem das Feld den Cursor ans Ende setzen könnte. Die Stelle kommt ohne Lesen aus der
   * gemeldeten Cursorstelle, wenn sie sicher ist (siehe sureCaret), sonst aus dem gelesenen Text; der muss dann auf ein Leerzeichen
   * enden. Gibt das Ergebnis des Feldes zurück oder einen leeren Text, wenn nichts geschehen ist und der bisherige Weg folgen soll.
   */
  private async doubleSpaceInPlace(job: WriteJob, client: inputMethodEngine.InputClient): Promise<string> {
    const startedAt: number = Date.now();
    const label: string = 'Doppel-Leertaste markieren';
    let caret: number = this.sureCaretFor(1, true, 2);
    const read: boolean = caret < 0;
    if (read) {
      let before: string | undefined = await this.readBefore(client);
      if (before !== undefined && !before.endsWith(' ')) {
        await this.pauseFor(REPLACE_RETRY_MS);
        before = await this.readBefore(client);
      }
      if (before === undefined || !before.endsWith(' ')) {
        this.noteReplaceMiss(job, label, before === undefined ? 'Das Feld liefert den Text vor dem Cursor nicht' : 'Vor dem Cursor steht kein Leerzeichen', false);
        return '';
      }
      caret = before.length;
    }
    const range: inputMethodEngine.Range = { start: caret - 1, end: caret };
    const marked: string = await this.settle(client.selectByRange(range).then((): boolean => true), REPLACE_STEP_MS);
    if (marked !== 'true') {
      this.noteReplaceMiss(job, label, `Markieren gescheitert (${marked})`, marked === 'error');
      return '';
    }
    const result: boolean = await client.insertText('. ');
    this.noteReplaceDone(job, label, startedAt, read);
    return String(result);
  }

  /**
   * Teil 62: Ersetzt ein Wort in einer der drei Arten, die nicht „Löschen, dann Einfügen“ als zwei Aufträge sind.
   * Mit Pause: löschen, warten, einfügen. Markieren und Vorschautext: Das Wort bleibt bis zum neuen Text im Feld (es gibt keinen
   * Zwischenstand ohne Wort); beide brauchen die Stelle des Cursors und prüfen vorher, dass der Text davor das Wort ist, das ersetzt
   * werden soll. Geht das nicht (das Feld liefert den Text nicht, er passt nicht, ein Aufruf scheitert), folgt für dieses Wort der
   * bisherige Weg. Scheitert eine Art mehrmals in Folge oder mit einem Fehler des Feldes, gilt sie in diesem Feld als nicht möglich.
   */
  private async executeReplace(job: WriteJob, client: inputMethodEngine.InputClient): Promise<string> {
    let result: string = '';
    if (job.mode === ReplaceMode.MARK || job.mode === ReplaceMode.PREVIEW) {
      result = await this.replaceInPlace(job, client);
    }
    if (result.length === 0) {
      result = await this.replaceByDelete(job, client, job.mode === ReplaceMode.PAUSE);
    }
    // Die Meldungen der Cursorstelle zu diesem Auftrag kommen noch; bis dahin gilt die gemeldete Stelle nicht als sicher.
    this.untrackedAt = Date.now();
    return result;
  }

  /**
   * Teil 63: Die Cursorstelle ohne Lesen, wenn sie sicher bekannt ist; sonst -1. Sicher heißt: Die Mitschrift kennt das Wort, das ersetzt wird,
   * das Feld hat die Cursorstelle gemeldet (ohne Auswahl), es steht keine eigene Eingabe mehr aus, deren Meldung noch kommt, und kein Auftrag
   * ohne zuordenbare Meldung ging gerade erst hinaus. Fehlt eine dieser Bedingungen, liest die Tastatur den Text vor dem Cursor wie in Teil 62.
   */
  private sureCaret(job: WriteJob): number {
    return this.sureCaretFor(job.count, job.expected.length > 0 && job.expected.length === job.count);
  }

  /**
   * Teil 65: Wie sureCaret, für count Einheiten vor dem Cursor; known sagt, ob die Tastatur weiß, was dort steht. own ist die Zahl der
   * Meldungen, die der laufende Auftrag selbst schon in sentAt eingetragen hat (noteSent geschieht vor dem Ausführen); sie zählen nicht
   * als offene fremde Eingabe.
   */
  private sureCaretFor(count: number, known: boolean, own: number = 0): number {
    if (!known || count <= 0 || this.reportCaret < count) {
      return -1;
    }
    if (this.sentAt.length > own || Date.now() - this.untrackedAt < REPLACE_QUIET_MS) {
      return -1;
    }
    return this.reportCaret;
  }

  /** Teil 62: Löschen, optional eine Pause, dann Einfügen: die Aufrufe der bisherigen Art in einem Auftrag. */
  private async replaceByDelete(job: WriteJob, client: inputMethodEngine.InputClient, pause: boolean): Promise<string> {
    const plan: ReplacePlan = job.plan;
    let outcome: string = 'true';
    if (plan.drop > 0) {
      outcome = await this.settle(client.deleteForward(plan.drop), pause ? REPLACE_STEP_MS : ACK_WAIT_MS);
      if (pause && plan.insert.length > 0) {
        await this.pauseFor(REPLACE_PAUSE_MS);
      }
    }
    if (plan.insert.length === 0) {
      return outcome;
    }
    const result: boolean = await client.insertText(plan.insert);
    return String(result);
  }

  /**
   * Teil 62: Markieren und überschreiben oder Vorschautext. Gibt das Ergebnis des Feldes zurück oder einen leeren Text, wenn für dieses
   * Wort nichts geschehen ist und der bisherige Weg folgen soll.
   */
  private async replaceInPlace(job: WriteJob, client: inputMethodEngine.InputClient): Promise<string> {
    const startedAt: number = Date.now();
    const label: string = job.mode === ReplaceMode.MARK ? 'Markieren und überschreiben' : 'Vorschautext';
    let caret: number = this.sureCaret(job);
    const read: boolean = caret < 0;
    if (read) {
      let before: string | undefined = await this.readBefore(client);
      if (before !== undefined && !this.fits(before, job)) {
        await this.pauseFor(REPLACE_RETRY_MS);
        before = await this.readBefore(client);
      }
      if (before === undefined) {
        this.noteReplaceMiss(job, label, 'Das Feld liefert den Text vor dem Cursor nicht', false);
        return '';
      }
      if (!this.fits(before, job)) {
        this.noteReplaceMiss(job, label, 'Der Text im Feld passt nicht zum Wort, das ersetzt werden soll', false);
        return '';
      }
      caret = before.length;
    }
    const range: inputMethodEngine.Range = { start: caret - job.count, end: caret };
    if (job.mode === ReplaceMode.MARK) {
      const marked: string = await this.settle(client.selectByRange(range).then((): boolean => true), REPLACE_STEP_MS);
      if (marked !== 'true') {
        this.noteReplaceMiss(job, label, `Markieren gescheitert (${marked})`, marked === 'error');
        return '';
      }
      const result: boolean = await client.insertText(job.text);
      this.noteReplaceDone(job, label, startedAt, read);
      return String(result);
    }
    const shown: string = await this.settle(client.setPreviewText(job.text, range).then((): boolean => true), REPLACE_STEP_MS);
    if (shown === 'error') {
      this.noteReplaceMiss(job, label, 'Vorschautext nicht möglich (Fehler)', true);
      return '';
    }
    const finished: string = await this.settle(client.finishTextPreview().then((): boolean => true), REPLACE_STEP_MS);
    if (finished === 'error' && job.generation === this.generation && this.loggedReplace < MAX_LOGGED_RESULTS) {
      this.loggedReplace++;
      Log.warn('Eingabe', 'Ersetzen (Vorschautext): Übernehmen des Vorschautextes meldet einen Fehler');
    }
    this.noteReplaceDone(job, label, startedAt, read);
    return 'true';
  }

  /** Teil 62: Endet der Text vor dem Cursor mit dem Wort, das ersetzt werden soll, und ist er mindestens so lang wie das Wort? */
  private fits(before: string, job: WriteJob): boolean {
    if (before.length < job.count) {
      return false;
    }
    return job.expected.length === 0 || before.endsWith(job.expected);
  }

  /** Teil 62: Der gesamte Text vor dem Cursor; undefined bei Fehler, ohne Antwort oder wenn er zu lang zum Mitlesen ist. */
  private readBefore(client: inputMethodEngine.InputClient): Promise<string | undefined> {
    return new Promise<string | undefined>((resolve: (value: string | undefined) => void): void => {
      let done: boolean = false;
      const timer: number = Safe.later('Ersetzen', (): void => {
        if (!done) {
          done = true;
          resolve(undefined);
        }
      }, REPLACE_STEP_MS);
      const finish = (text: string | undefined): void => {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(text);
        }
      };
      try {
        client.getForward(REPLACE_READ_MAX).then((text: string): void => {
          finish(typeof text === 'string' && text.length < REPLACE_READ_MAX ? text : undefined);
        }).catch((err: Error): void => {
          this.noteFailure(err);
          finish(undefined);
        });
      } catch (e) {
        this.noteFailure(e as Error);
        finish(undefined);
      }
    });
  }

  /** Teil 62: Wartet ms Millisekunden. */
  private pauseFor(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      Safe.later('Ersetzen', (): void => {
        resolve();
      }, ms);
    });
  }

  /** Teil 62: Die gewählte Art ging bei diesem Wort nicht; hard heißt: das Feld meldete einen Fehler (dann gilt die Art im Feld als nicht möglich). */
  private noteReplaceMiss(job: WriteJob, label: string, why: string, hard: boolean): void {
    if (job.generation !== this.generation) {
      return;
    }
    this.replaceMisses++;
    if (hard || this.replaceMisses >= REPLACE_MAX_MISSES) {
      this.replaceBroken = true;
    }
    if (this.loggedReplace < MAX_LOGGED_RESULTS) {
      this.loggedReplace++;
      Log.warn('Eingabe', `Ersetzen (${label}): ${why}; es folgt Löschen und Einfügen${this.replaceBroken ? ', in diesem Feld auch für die nächsten Wörter' : ''}`);
    }
  }

  /** Teil 62: Die gewählte Art hat funktioniert (so weit das Feld es meldet). */
  private noteReplaceDone(job: WriteJob, label: string, startedAt: number, read: boolean): void {
    if (job.generation !== this.generation) {
      return;
    }
    this.replaceMisses = 0;
    if (this.loggedReplace < MAX_LOGGED_RESULTS) {
      this.loggedReplace++;
      Log.info('Eingabe', `Ersetzen (${label}): fertig nach ${Date.now() - startedAt} ms${read ? ', mit Lesen des Textes' : ', ohne Lesen'}`);
    }
  }

  /** Schickt den Auftrag ab. Der erste Aufruf an das Feld geschieht sofort, die Antwort kommt später. */
  private async execute(job: WriteJob): Promise<string> {
    const client: inputMethodEngine.InputClient = job.client;
    if (job.kind !== JobKind.INSERT && job.kind !== JobKind.DELETE && job.kind !== JobKind.DOUBLE_SPACE && job.kind !== JobKind.REPLACE) {
      // Teil 63: Zu diesen Aufträgen gehört keine Meldung, die sich über sentAt zuordnen lässt (ein Ersetzen merkt sich die Zeit am Ende selbst).
      this.untrackedAt = Date.now();
    }
    switch (job.kind) {
      case JobKind.DELETE: {
        const result: boolean = await client.deleteForward(job.count);
        return String(result);
      }
      case JobKind.ENTER: {
        return await this.sendEnterKey(client, job.count);
      }
      case JobKind.DOUBLE_SPACE: {
        return await this.executeDoubleSpace(job, client);
      }
      case JobKind.REPLACE: {
        return await this.executeReplace(job, client);
      }
      case JobKind.CURSOR: {
        // Der Pilot schickt die Schritte so, dass das Feld nie mehr Arbeit bekommt, als es in kurzer Zeit schafft (siehe CursorPilot).
        await this.pilot.run(client, directionOf(job.move), job.count, job.exact);
        return 'true';
      }
      case JobKind.SELECT: {
        const movement: inputMethodEngine.Movement = { direction: directionOf(job.move) };
        for (let i: number = 0; i < job.count; i++) {
          await client.selectByMovement(movement);
        }
        return 'true';
      }
      case JobKind.ACTION: {
        await client.sendExtendAction(extendActionOf(job.action));
        return 'true';
      }
      default: {
        const result: boolean = await client.insertText(job.text);
        return String(result);
      }
    }
  }

  /**
   * Führt den nächsten Schreibzugriff aus. Der folgende Zugriff wartet auf die Antwort des Feldes höchstens
   * ACK_WAIT_MS (bei „. “ statt Leerzeichen, das aus zwei Aufrufen besteht, WRITE_TIMEOUT_MS); kommt sie später,
   * geht es trotzdem weiter. Die späte Antwort wird weiter registriert, damit Lesen und Cursorereignisse wissen,
   * dass das Feld noch arbeitet.
   */
  private pump(): void {
    if (this.running) {
      return;
    }
    const job: WriteJob | undefined = this.jobs.shift();
    if (job === undefined) {
      return;
    }
    if (job.generation !== this.generation) {
      this.pump();
      return;
    }
    this.running = true;
    this.coalesce(job);
    const startedAt: number = Date.now();
    const sentAt: number = Clock.nowMs();
    this.lastDispatchAt = startedAt;
    this.noteSent(job, startedAt);
    this.noteDispatched(job, sentAt);
    this.inFlight++;
    if (this.silentFor(job)) {
      Metrics.get().calls.silentJobs++;
    }
    let released: boolean = false;
    let answered: boolean = false;
    let timer: number = -1;
    const release = (): void => {
      if (released) {
        return;
      }
      released = true;
      if (timer !== -1) {
        clearTimeout(timer);
        timer = -1;
      }
      if (job.generation === this.generation) {
        this.pending = Math.max(0, this.pending - job.weight);
        this.lastMutationAt = Date.now();
      }
      this.running = false;
      this.pump();
    };
    const answer = (result: string | undefined): void => {
      if (answered) {
        return;
      }
      answered = true;
      const elapsed: number = Date.now() - startedAt;
      if (job.generation === this.generation) {
        this.inFlight = Math.max(0, this.inFlight - 1);
        if (result !== undefined && (job.kind === JobKind.INSERT || job.kind === JobKind.DELETE || job.kind === JobKind.ENTER)) {
          this.ackMs = this.ackMs === 0 ? elapsed : Math.round(this.ackMs * 0.7 + elapsed * 0.3);
        }
        this.lastMutationAt = Date.now();
        this.noteOutcome(job, result);
        if (result !== undefined && this.measures(job)) {
          // Teil 53: Eine Antwort (auch eine späte) zeigt, dass das Feld bestätigt.
          this.silentRun = 0;
          this.silent = false;
        }
        if (result !== undefined) {
          this.noteResult(job.label, result, elapsed);
          this.noteTimes(job, sentAt);
        }
      }
      release();
    };
    timer = Safe.later('Auftragswarteschlange', (): void => {
      timer = -1;
      if (!answered && job.generation === this.generation && this.measures(job)) {
        Metrics.get().calls.waitedOut++;
        this.noteUnanswered(job);
      }
      release();
    }, this.waitFor(job));
    try {
      this.execute(job).then((result: string): void => {
        answer(result);
      }).catch((err: Error): void => {
        this.noteFailure(err);
        if (!answered) {
          this.noteError(job, sentAt, err);
        }
        answer(undefined);
      });
    } catch (e) {
      this.noteFailure(e as Error);
      if (!answered) {
        this.noteError(job, sentAt, e as Error);
      }
      answer(undefined);
    }
  }

  /**
   * Teil 53: Der Auftrag blieb innerhalb der Wartezeit ohne Antwort. Nach SILENT_AFTER solchen Aufträgen hintereinander gilt das Feld als stumm.
   * Nur Einfügen und Löschen zählen; „. “ hat eine eigene, längere Wartezeit.
   */
  private noteUnanswered(job: WriteJob): void {
    if (job.kind !== JobKind.INSERT && job.kind !== JobKind.DELETE) {
      return;
    }
    this.silentRun++;
    if (this.silentRun >= SILENT_AFTER && !this.silent) {
      this.silent = true;
      Metrics.get().calls.silentOn++;
    }
  }

  /** Teil 51: Gehört der Auftrag zu denen, die gemessen werden (Einfügen, Löschen, Leertaste mit „. “)? */
  private measures(job: WriteJob): boolean {
    return job.kind === JobKind.INSERT || job.kind === JobKind.DELETE || job.kind === JobKind.DOUBLE_SPACE;
  }

  /**
   * Teil 51: Der Auftrag geht jetzt an das Feld. Für jede Taste darin zählt die Zeit seit dem Tastendruck (Warteschlange und
   * Zurückhalten), und das braucht keine Antwort des Feldes: So lassen sich auch Apps messen, die nicht antworten.
   */
  private noteDispatched(job: WriteJob, sentAt: number): void {
    if (!this.measures(job)) {
      return;
    }
    const metrics: Metrics = Metrics.get();
    metrics.calls.calls++;
    for (let i: number = 0; i < job.stamps.length; i++) {
      const stamp: Stamp = job.stamps[i];
      metrics.field(stamp.slow).sent.add(stamp.kind, sentAt - stamp.at);
    }
  }

  /**
   * Teil 52: Ein Auftrag endete mit einem Fehler: Zeit seit dem Abschicken, Fehlercode (die Zahl des Systems, -1 ohne) und die
   * Systemmeldung, auf einfache Zeichen und eine feste Länge bereinigt. Nie Text aus dem Feld.
   */
  private noteError(job: WriteJob, sentAt: number, err: Error): void {
    if (!this.measures(job) || job.generation !== this.generation) {
      return;
    }
    const metrics: Metrics = Metrics.get();
    metrics.failure.add(Clock.nowMs() - sentAt);
    const code: number = errorCodeOf(err);
    metrics.calls.noteError(code, plainNote(err.message));
  }

  /** Teil 51: Zählt, wie das Feld einen Auftrag beendet hat: beantwortet, abgelehnt oder mit Fehler (undefined). */
  private noteOutcome(job: WriteJob, result: string | undefined): void {
    if (!this.measures(job)) {
      return;
    }
    const counts: CallCounts = Metrics.get().calls;
    if (result === undefined) {
      counts.failures++;
      return;
    }
    counts.answers++;
    if (result === 'false') {
      counts.refusals++;
    }
  }

  /**
   * Teil 50: Trägt die Zeiten zu einer Antwort des Feldes in die Messwerte ein: die Dauer des Aufrufs und für jede Taste im
   * Auftrag die Zeit seit dem Tastendruck (Wartezeit in der Warteschlange und Zurückhalten eingeschlossen).
   */
  private noteTimes(job: WriteJob, sentAt: number): void {
    if (!this.measures(job)) {
      return;
    }
    const metrics: Metrics = Metrics.get();
    const now: number = Clock.nowMs();
    if (job.kind !== JobKind.DOUBLE_SPACE) {
      metrics.field(this.sluggish()).answer.add(now - sentAt);
    }
    for (let i: number = 0; i < job.stamps.length; i++) {
      const stamp: Stamp = job.stamps[i];
      metrics.field(stamp.slow).add(stamp.kind, now - stamp.at);
    }
  }

  /** Protokolliert die ersten Antworten des Feldes mit ihrer Dauer, nie den Text selbst. */
  private noteResult(what: string, result: string, elapsedMs: number): void {
    if ((what === 'Eingabetaste' || what === 'Zeilenumbruch') && this.loggedEnter < MAX_LOGGED_RESULTS) {
      // Wie lange eine App für Zeilenumbruch und Eingabetaste braucht, steht im Protokoll (ohne Text).
      this.loggedEnter++;
      Log.info('Eingabe', `${what}: Antwort des Feldes ${result} nach ${elapsedMs} ms`);
    } else if (this.loggedResults < MAX_LOGGED_RESULTS) {
      this.loggedResults++;
      Log.info('Eingabe', `${what}: Antwort des Feldes ${result} nach ${elapsedMs} ms`);
    } else if (result === 'false' && this.loggedProblems < MAX_LOGGED_PROBLEMS) {
      this.loggedProblems++;
      Log.warn('Eingabe', `${what}: Feld hat abgelehnt`);
    }
    if (elapsedMs >= SLOW_ACK_MS && !this.loggedSlow) {
      this.loggedSlow = true;
      Log.warn('Eingabe', `${what}: Feld antwortet langsam (${elapsedMs} ms); die Tasten warten nicht darauf`);
    }
  }

  private noteFailure(err: Error): void {
    if (this.loggedProblems < MAX_LOGGED_PROBLEMS) {
      this.loggedProblems++;
      Log.fail('Eingabe', 'Zugriff auf das Eingabefeld fehlgeschlagen', err);
    }
  }

  /** Eine Eingabe kam an, obwohl kein Feld verbunden ist. */
  private noteDropped(): void {
    if (this.loggedProblems < MAX_LOGGED_PROBLEMS) {
      this.loggedProblems++;
      Log.warn('Eingabe', 'Taste verworfen: kein Eingabefeld verbunden');
    }
  }
}
