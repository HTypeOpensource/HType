import { inputMethodEngine } from '@kit.IMEKit';
import { Log } from '../common/Log';
import { Safe } from './guard/Safe';

const TAG: string = 'Cursortest';
/** So lange wartet der Test auf die Antwort und die Meldung zu einem einzelnen Schritt. */
const STEP_LIMIT_MS: number = 15000;
/** Der Dreierstoß bekommt mehr Zeit: Geht das Feld jeden Schritt einzeln durch, kommen die Meldungen nacheinander. */
const BURST_LIMIT_MS: number = 20000;
/** So lange wartet der Test auf das Setzen der Stelle. */
const SET_LIMIT_MS: number = 15000;
/** So lange wartet der Test auf das Lesen der Stelle und des Textes (je Aufruf). */
const READ_LIMIT_MS: number = 10000;
/** Zum Schluss wartet der Test noch so lange auf Aufrufe, die bis dahin nicht geantwortet haben. */
const GRACE_MS: number = 15000;
/** Zahl der Schritte, die der Dreierstoß auf einmal hinausschickt. */
const BURST_STEPS: number = 3;
/** So viele Zeichen verlangt der Test vom Text vor dem Cursor, um daraus die Stelle abzuleiten (wie der Cursorweg). */
const TEXT_MAX: number = 20000;
/** So viele Meldungen der Cursorstelle merkt sich der Test höchstens. */
const MOMENT_LIMIT: number = 10;
/** Kurze Pause zwischen zwei Messschritten (Millisekunden). */
const GAP_MS: number = 300;

/** Ein Aufruf an das Feld mit dem Zeitpunkt, an dem er hinausging, und dem, an dem das Feld antwortete (Millisekunden seit Beginn des Tests). */
class Call {
  readonly name: string;
  /** Steht vor und hinter der Zahl, die der Aufruf liefert („Stelle “ und „“, „“ und “ Zeichen“). */
  readonly before: string;
  readonly after: string;
  sentAt: number = 0;
  /** Wann die Antwort kam; −1, solange keine kam. */
  answerAt: number = -1;
  refused: boolean = false;
  /** Die Zahl, die der Aufruf geliefert hat (Stelle oder Länge des Textes); −1, wenn es keine gibt. */
  value: number = -1;

  constructor(name: string, before: string = '', after: string = '') {
    this.name = name;
    this.before = before;
    this.after = after;
  }

  /** Hat das Feld geantwortet (oder den Aufruf abgelehnt)? */
  finished(): boolean {
    return this.answerAt >= 0;
  }
}

/** Eine Meldung des Feldes über seine Cursorstelle (Rückruf selectionChange). */
class Moment {
  /** Millisekunden seit Beginn des Tests. */
  readonly at: number;
  /** Die neue Stelle; −1, wenn das Feld keine einzelne Stelle meldet (Auswahl oder ungültig). */
  readonly place: number;

  constructor(at: number, place: number) {
    this.at = at;
    this.place = place;
  }
}

function allFinished(calls: Call[]): boolean {
  for (let i: number = 0; i < calls.length; i++) {
    if (!calls[i].finished()) {
      return false;
    }
  }
  return true;
}

/** Was zu einem Aufruf in den Bericht kommt: wann er hinausging und wie das Feld antwortete. */
function callText(call: Call): string {
  const head: string = `${call.name} (gesendet bei ${call.sentAt} ms): `;
  if (call.refused) {
    return head + 'abgelehnt';
  }
  if (!call.finished()) {
    return head + 'bis zum Ende keine Antwort';
  }
  const value: string = call.value >= 0 ? ` (${call.before}${call.value}${call.after})` : '';
  return `${head}Antwort nach ${call.answerAt - call.sentAt} ms${value}`;
}

function burstText(calls: Call[]): string {
  const answers: string[] = [];
  for (let i: number = 0; i < calls.length; i++) {
    const call: Call = calls[i];
    answers.push(call.refused ? 'abgelehnt' : (call.finished() ? String(call.answerAt - call.sentAt) : 'keine'));
  }
  const sent: number = calls.length > 0 ? calls[0].sentAt : 0;
  return `${calls.length} Schritte auf einmal (gesendet bei ${sent} ms): Antworten nach ${answers.join('/')} ms`;
}

/**
 * Der Cursor-Test (Teil 45, in Teil 46 überarbeitet). In EasyAbroad und Droitong läuft der Cursor beim Wischen nur etwa alle fünf
 * Sekunden um ein Zeichen, obwohl die Wischgeste richtig erkannt wird (die Vibration kommt im Takt des Fingers). Warum, ist nicht
 * bekannt. Der Test misst das, statt zu raten. Er schickt der Reihe nach:
 *   1. einen Schritt nach links (moveCursor), 2. drei Schritte nach links auf einmal (wie der Cursorweg sie schickt),
 *   3. das Setzen der Stelle eine Stelle weiter links (selectByRange; die Stelle kennt er aus den Meldungen des Feldes),
 *   4. das Lesen der Stelle (getTextIndexAtCursor), 5. das Lesen des Textes vor dem Cursor (getForward).
 * Die Schritte kommen zuerst, das Lesen zuletzt: Ein Aufruf, der im Feld hängt, soll die Messung der anderen nicht verdecken (der Test in
 * Teil 45 begann mit dem Lesen und bekam in einem Feld auf keinen Aufruf je eine Antwort). Der Test bricht keinen Aufruf ab: Er wartet
 * je Schritt eine Frist, schickt dann den nächsten, vermerkt aber jede Antwort, auch eine späte, und wartet zum Schluss noch einmal auf
 * Nachzügler. Im Bericht stehen je Aufruf der Zeitpunkt des Absendens und die Zeit bis zur Antwort, dazu alle Meldungen der Cursorstelle
 * des Feldes (der Rückruf selectionChange, der Zeitpunkt, an dem das Feld wirklich ausgeführt hat). Nur Zahlen und feste Wörter, nie
 * Text aus dem Feld.
 *
 * Der Test bewegt den Cursor im Feld um bis zu fünf Zeichen nach links; er schreibt und löscht nichts.
 */
export class CursorProbe {
  /** Nur für Prüfungen: Faktor für alle Fristen (1 im Betrieb). */
  static scale: number = 1;

  private running: boolean = false;
  private generation: number = 0;
  /** Beginn des Tests. */
  private startedAt: number = 0;
  private calls: Call[] = [];
  private moments: Moment[] = [];
  /** Die Aufrufe des Tests, benannt, damit der Zwischenstand und der Bericht beim Abbruch sie zeigen können. */
  private stepCall: Call | undefined = undefined;
  private burstCalls: Call[] = [];
  private setCall: Call | undefined = undefined;
  private indexCall: Call | undefined = undefined;
  private textCall: Call | undefined = undefined;
  /** Nimmt den Zwischenstand nach jedem Messschritt entgegen. */
  private progress: ((report: string) => void) | undefined = undefined;
  /** Weckt eine wartende Funktion, wenn eine Antwort oder eine Meldung kam. */
  private waiter: (() => void) | undefined = undefined;
  /** Beendet das Warten sofort (Abbruch). */
  private wake: (() => void) | undefined = undefined;

  /** Läuft der Test gerade? */
  get active(): boolean {
    return this.running;
  }

  /** Das Feld meldet eine Cursorstelle (Rückruf selectionChange, vom InputEngine durchgereicht). */
  noteSelection(newBegin: number, newEnd: number): void {
    if (!this.running) {
      return;
    }
    if (this.moments.length < MOMENT_LIMIT) {
      this.moments.push(new Moment(Date.now() - this.startedAt, newBegin >= 0 && newBegin === newEnd ? newBegin : -1));
    }
    this.poke();
  }

  /**
   * Bricht einen laufenden Test ab (das Feld wechselt oder endet). Gibt den Stand bis dahin als Bericht zurück (leer, wenn kein Test
   * lief), damit auch ein abgebrochener Test eine Spur im Bericht hinterlässt.
   */
  cancel(): string {
    const report: string = this.running ? this.describe('abgebrochen, das Feld wechselte oder endete', false) : '';
    this.generation++;
    this.running = false;
    this.progress = undefined;
    const waking: (() => void) | undefined = this.wake;
    if (waking !== undefined) {
      waking();
    }
    return report;
  }

  /**
   * Startet den Test. Er läuft im Hintergrund durch; nach jedem Messschritt wird progress mit dem Zwischenstand gerufen (wer den
   * Bericht zu früh kopiert, sieht so wenigstens den Stand bis dahin), am Ende finished mit dem endgültigen Bericht. Bei Abbruch
   * liefert cancel() den Stand. Ein zweiter Aufruf, solange der Test läuft, tut nichts.
   */
  run(client: inputMethodEngine.InputClient, finished: (report: string) => void, progress: (report: string) => void): void {
    if (this.running) {
      return;
    }
    this.running = true;
    this.progress = progress;
    const gen: number = ++this.generation;
    this.sequence(client, gen).then((report: string): void => {
      if (gen !== this.generation) {
        return;
      }
      this.running = false;
      this.progress = undefined;
      Safe.run('Cursortest: Bericht', (): void => {
        finished(report);
      });
    }).catch((err: Error): void => {
      Log.fail(TAG, 'Cursortest abgebrochen', err);
      if (gen !== this.generation) {
        return;
      }
      this.running = false;
      this.progress = undefined;
      Safe.run('Cursortest: Bericht', (): void => {
        finished('Ablauf 2: abgebrochen (Fehler beim Messen)');
      });
    });
  }

  private limit(ms: number): number {
    return Math.max(1, Math.round(ms * CursorProbe.scale));
  }

  private async sequence(client: inputMethodEngine.InputClient, gen: number): Promise<string> {
    this.startedAt = Date.now();
    this.calls = [];
    this.moments = [];
    this.stepCall = undefined;
    this.burstCalls = [];
    this.setCall = undefined;
    this.indexCall = undefined;
    this.textCall = undefined;

    // 1. Ein Schritt nach links. Antwort und Meldung des Feldes werden abgewartet.
    const step: Call = this.launch(new Call('Schritt links'), (): Promise<number> => this.stepOnce(client), gen);
    this.stepCall = step;
    await this.waitUntil((): boolean => step.finished() && this.moments.length >= 1, this.limit(STEP_LIMIT_MS));
    if (!(await this.settle(gen))) {
      return '';
    }
    this.report();
    // Hat das Feld den Schritt nicht gemeldet, wartet der Test bei den folgenden nicht mehr auf Meldungen (sie werden trotzdem vermerkt).
    const reports: boolean = this.moments.length >= 1;

    // 2. Drei Schritte auf einmal, so wie der Cursorweg sie hinausschickt.
    const mark: number = this.moments.length;
    const burst: Call[] = [];
    for (let i: number = 0; i < BURST_STEPS; i++) {
      burst.push(this.launch(new Call('Schritt'), (): Promise<number> => this.stepOnce(client), gen));
    }
    this.burstCalls = burst;
    await this.waitUntil((): boolean => allFinished(burst) && (!reports || this.moments.length >= mark + BURST_STEPS),
      this.limit(BURST_LIMIT_MS));
    if (!(await this.settle(gen))) {
      return '';
    }
    this.report();

    // 3. Die Stelle setzen. Die Stelle kennt der Test aus den Meldungen des Feldes.
    let set: Call | undefined = undefined;
    const known: number = this.lastPlace();
    if (known >= 1) {
      set = await this.setTo(client, known - 1, reports, gen);
      if (!(await this.settle(gen))) {
        return '';
      }
      this.report();
    }

    // 4. Die Stelle lesen, 5. den Text vor dem Cursor lesen.
    const index: Call = this.launch(new Call('Stelle lesen', 'Stelle '), (): Promise<number> => client.getTextIndexAtCursor(), gen);
    this.indexCall = index;
    await this.waitUntil((): boolean => index.finished(), this.limit(READ_LIMIT_MS));
    if (!(await this.settle(gen))) {
      return '';
    }
    this.report();
    const text: Call = this.launch(new Call('Text lesen', '', ' Zeichen'), (): Promise<number> => this.readLength(client), gen);
    this.textCall = text;
    await this.waitUntil((): boolean => text.finished(), this.limit(READ_LIMIT_MS));
    if (!(await this.settle(gen))) {
      return '';
    }
    this.report();

    // Kannte der Test die Stelle erst nach dem Lesen, wird das Setzen jetzt nachgeholt.
    if (set === undefined) {
      const read: number = index.finished() && index.value >= 0 ? index.value : (text.finished() && text.value >= 0 ? text.value : -1);
      if (read >= 1) {
        set = await this.setTo(client, read - 1, reports, gen);
      }
    }

    // Nachzügler: Aufrufe, die bis jetzt nicht geantwortet haben, bekommen noch eine Frist.
    await this.waitUntil((): boolean => allFinished(this.calls), this.limit(GRACE_MS));
    if (gen !== this.generation) {
      return '';
    }

    return this.describe('', true);
  }

  /** Meldet den Zwischenstand. */
  private report(): void {
    const sink: ((report: string) => void) | undefined = this.progress;
    if (sink !== undefined) {
      const text: string = this.describe('läuft noch', false);
      Safe.run('Cursortest: Zwischenstand', (): void => {
        sink(text);
      });
    }
  }

  /** Der Bericht über den Stand des Tests; state steht in Klammern hinter dem Titel (leer beim endgültigen Bericht). */
  private describe(state: string, complete: boolean): string {
    const parts: string[] = [];
    if (this.stepCall !== undefined) {
      parts.push(callText(this.stepCall));
    }
    if (this.burstCalls.length > 0) {
      parts.push(burstText(this.burstCalls));
    }
    if (this.setCall !== undefined) {
      parts.push(callText(this.setCall));
    } else if (complete) {
      parts.push('Setzen nicht geprüft (Stelle unbekannt oder am Textanfang)');
    }
    if (this.indexCall !== undefined) {
      parts.push(callText(this.indexCall));
    }
    if (this.textCall !== undefined) {
      parts.push(callText(this.textCall));
    }
    parts.push(this.momentsText());
    parts.push(`beobachtet ${Date.now() - this.startedAt} ms`);
    const title: string = state.length > 0 ? `Ablauf 2 (${state})` : 'Ablauf 2';
    return `${title}: ${parts.join('; ')}`;
  }

  /** Setzt die Stelle und wartet auf die Antwort und, wenn das Feld seine Stelle meldet, auf die Meldung. */
  private async setTo(client: inputMethodEngine.InputClient, target: number, reports: boolean, gen: number): Promise<Call> {
    const mark: number = this.moments.length;
    const call: Call = this.launch(new Call('Setzen eine Stelle links'), (): Promise<number> => this.setPlace(client, target), gen);
    this.setCall = call;
    await this.waitUntil((): boolean => call.finished() && (!reports || this.moments.length > mark), this.limit(SET_LIMIT_MS));
    return call;
  }

  /** Die letzte Stelle, die das Feld gemeldet hat; −1, wenn keine gemeldet wurde. */
  private lastPlace(): number {
    for (let i: number = this.moments.length - 1; i >= 0; i--) {
      if (this.moments[i].place >= 0) {
        return this.moments[i].place;
      }
    }
    return -1;
  }

  private momentsText(): string {
    if (this.moments.length === 0) {
      return 'keine Meldung der Cursorstelle durch das Feld';
    }
    const list: string[] = [];
    for (let i: number = 0; i < this.moments.length; i++) {
      const moment: Moment = this.moments[i];
      list.push(`${moment.at}: ${moment.place >= 0 ? moment.place : 'Auswahl'}`);
    }
    return `Meldungen der Cursorstelle (ms seit Beginn: Stelle) ${list.join(', ')}`;
  }

  /**
   * Schickt einen Aufruf hinaus und vermerkt, wann er hinausging und wann (und ob) das Feld antwortete. Eine späte Antwort wird noch
   * vermerkt, solange der Test derselbe ist.
   */
  private launch(call: Call, start: () => Promise<number>, gen: number): Call {
    call.sentAt = Date.now() - this.startedAt;
    this.calls.push(call);
    const answered = (refused: boolean, value: number): void => {
      if (gen !== this.generation || call.finished()) {
        return;
      }
      call.answerAt = Date.now() - this.startedAt;
      call.refused = refused;
      call.value = !refused && typeof value === 'number' && value >= 0 ? Math.floor(value) : -1;
      this.poke();
    };
    try {
      start().then((value: number): void => {
        answered(false, value);
      }).catch((err: Error): void => {
        Log.warn(TAG, `Aufruf abgelehnt (${err.name})`);
        answered(true, -1);
      });
    } catch (e) {
      Log.warn(TAG, `Aufruf nicht möglich (${(e as Error).name})`);
      answered(true, -1);
    }
    return call;
  }

  /** Weckt eine wartende Funktion. */
  private poke(): void {
    const waiting: (() => void) | undefined = this.waiter;
    if (waiting !== undefined) {
      waiting();
    }
  }

  /** Die Stelle des Cursors als Länge des Textes vor dem Cursor (getForward mit großer Länge; die Länge ist die Stelle). */
  private readLength(client: inputMethodEngine.InputClient): Promise<number> {
    return client.getForward(TEXT_MAX).then((text: string): number => {
      return typeof text === 'string' && text.length < TEXT_MAX ? text.length : -1;
    });
  }

  /** Setzt den Cursor mit selectByRange auf die Stelle at. */
  private setPlace(client: inputMethodEngine.InputClient, at: number): Promise<number> {
    const range: inputMethodEngine.Range = { start: at, end: at };
    return client.selectByRange(range).then((): number => -1);
  }

  /** Ein Schritt nach links mit moveCursor. */
  private stepOnce(client: inputMethodEngine.InputClient): Promise<number> {
    return client.moveCursor(inputMethodEngine.Direction.CURSOR_LEFT).then((): number => -1);
  }

  /** Eine kurze Pause zwischen zwei Messschritten; wahr, wenn der Test danach noch derselbe ist (nicht abgebrochen). */
  private settle(gen: number): Promise<boolean> {
    return new Promise<boolean>((resolve: (value: boolean) => void): void => {
      Safe.later('Cursortest', (): void => {
        resolve(gen === this.generation);
      }, GAP_MS);
    });
  }

  /** Wartet, bis done wahr ist (geprüft bei jeder Antwort und jeder Meldung), höchstens limitMs. */
  private waitUntil(done: () => boolean, limitMs: number): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      let timer: number = -1;
      let finished: boolean = false;
      const finish = (): void => {
        if (finished) {
          return;
        }
        finished = true;
        if (timer !== -1) {
          clearTimeout(timer);
          timer = -1;
        }
        this.waiter = undefined;
        this.wake = undefined;
        resolve();
      };
      if (done()) {
        finish();
        return;
      }
      timer = Safe.later('Cursortest', (): void => {
        timer = -1;
        finish();
      }, limitMs);
      this.waiter = (): void => {
        if (done()) {
          finish();
        }
      };
      this.wake = finish;
    });
  }
}
