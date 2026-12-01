/** Anzahl der letzten Messwerte, aus denen Mittelwert und 95-%-Wert berechnet werden. */
const WINDOW: number = 256;
const PERCENTILE: number = 0.95;

/** Auswertung einer Messreihe; alle Zeiten in Millisekunden. */
export class MetricSummary {
  /** Anzahl aller Messungen seit dem Zurücksetzen. */
  readonly count: number;
  /** Mittelwert der letzten Messungen. */
  readonly mean: number;
  /** 95 % der letzten Messungen waren höchstens so lang. */
  readonly p95: number;
  /** Längste Messung seit dem Zurücksetzen. */
  readonly max: number;

  constructor(count: number, mean: number, p95: number, max: number) {
    this.count = count;
    this.mean = mean;
    this.p95 = p95;
    this.max = max;
  }
}

/** Eine Messreihe: merkt sich die letzten Werte (Ringpuffer) und den größten Wert. */
export class Metric {
  private readonly values: number[] = [];
  private next: number = 0;
  private total: number = 0;
  private peak: number = 0;

  add(ms: number): void {
    const value: number = ms > 0 ? ms : 0;
    if (this.values.length < WINDOW) {
      this.values.push(value);
    } else {
      this.values[this.next] = value;
    }
    this.next = (this.next + 1) % WINDOW;
    this.total++;
    if (value > this.peak) {
      this.peak = value;
    }
  }

  summary(): MetricSummary {
    const n: number = this.values.length;
    if (n === 0) {
      return new MetricSummary(0, 0, 0, 0);
    }
    let sum: number = 0;
    for (let i: number = 0; i < n; i++) {
      sum += this.values[i];
    }
    const sorted: number[] = this.values.slice();
    sorted.sort((a: number, b: number): number => a - b);
    const rank: number = Math.min(n - 1, Math.max(0, Math.ceil(PERCENTILE * n) - 1));
    return new MetricSummary(this.total, sum / n, sorted[rank], this.peak);
  }

  reset(): void {
    this.values.splice(0, this.values.length);
    this.next = 0;
    this.total = 0;
    this.peak = 0;
  }
}

/** Zähler der Gestenerkennung (Teil 11): wie oft getippt, mit Rutschen getippt und gewischt wurde. */
export class SwipeCounts {
  /** Getippte Tasten (jeder Tastendruck, der eine Taste auslöste). */
  taps: number = 0;
  /** Tippen, bei dem der Finger sich weiter als die Spannschwelle bewegte, aber nicht zum Wischen wurde. */
  slides: number = 0;
  /** Als Wischen erkannt und beendet. */
  swipes: number = 0;
  /** Als Wischen erkannt, aber abgebrochen (zu lang, zweiter Finger, Layoutwechsel). */
  aborted: number = 0;

  copy(): SwipeCounts {
    const out: SwipeCounts = new SwipeCounts();
    out.taps = this.taps;
    out.slides = this.slides;
    out.swipes = this.swipes;
    out.aborted = this.aborted;
    return out;
  }

  reset(): void {
    this.taps = 0;
    this.slides = 0;
    this.swipes = 0;
    this.aborted = 0;
  }
}

/** Art einer Eingabe für die Messung „Taste bis Antwort des Feldes“ (Teil 50). */
export enum TypedKind {
  /** Buchstaben, Ziffern, Satzzeichen, Zeilenumbruch und eingefügter Text. */
  TEXT = 0,
  /** Leertaste (auch das zurückgehaltene Leerzeichen und „. “). */
  SPACE = 1,
  /** Wort ersetzen: Korrektur beim Leerzeichen, gewählter Vorschlag, Rücknahme einer Korrektur. */
  CORRECTION = 2,
  /** Löschen mit der Rücktaste. */
  ERASE = 3
}

/** Teil 51: Auswertung der Zeiten je Art der Eingabe (Zeichen, Leerzeichen, Wort ersetzen, Löschen). */
export class KindSummary {
  readonly text: MetricSummary;
  readonly space: MetricSummary;
  readonly correction: MetricSummary;
  readonly erase: MetricSummary;

  constructor(text: MetricSummary, space: MetricSummary, correction: MetricSummary, erase: MetricSummary) {
    this.text = text;
    this.space = space;
    this.correction = correction;
    this.erase = erase;
  }

  static empty(): KindSummary {
    return new KindSummary(new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0),
      new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0));
  }

  total(): number {
    return this.text.count + this.space.count + this.correction.count + this.erase.count;
  }
}

/** Teil 51: Die Messreihen je Art der Eingabe. */
export class KindTimes {
  readonly text: Metric = new Metric();
  readonly space: Metric = new Metric();
  readonly correction: Metric = new Metric();
  readonly erase: Metric = new Metric();

  add(kind: TypedKind, ms: number): void {
    switch (kind) {
      case TypedKind.SPACE:
        this.space.add(ms);
        break;
      case TypedKind.CORRECTION:
        this.correction.add(ms);
        break;
      case TypedKind.ERASE:
        this.erase.add(ms);
        break;
      default:
        this.text.add(ms);
        break;
    }
  }

  summary(): KindSummary {
    return new KindSummary(this.text.summary(), this.space.summary(), this.correction.summary(), this.erase.summary());
  }

  reset(): void {
    this.text.reset();
    this.space.reset();
    this.correction.reset();
    this.erase.reset();
  }
}

/** Teil 52: So viele verschiedene Fehlercodes hält die Auswertung auseinander; weitere zählen zusammen. */
export const MAX_ERROR_KINDS: number = 5;
/** Teil 52: So viele Zeichen der Systemmeldung zu einem Fehler kommen höchstens in die Auswertung. */
export const MAX_ERROR_NOTE: number = 80;

/**
 * Teil 51: Zähler für die Aufträge ans Feld. Ein Auftrag fasst mehrere Tasten zusammen, wenn sie sich ansammeln. Aufträge ohne
 * Antwort ergeben sich aus der Differenz (noch nicht beantwortet oder nie).
 */
export class CallCounts {
  /** Aufträge (Einfügen, Löschen, Leertaste mit „. “), die an das Feld hinausgingen. */
  calls: number = 0;
  /** Davon vom Feld beantwortet (wahr oder falsch). */
  answers: number = 0;
  /** Davon vom Feld abgelehnt (Antwort falsch). */
  refusals: number = 0;
  /** Davon mit Fehler beendet. */
  failures: number = 0;
  /** Wie oft die Warteschlange nach Ablauf der Wartezeit weiterging, ohne dass das Feld geantwortet hatte. */
  waitedOut: number = 0;
  /** Teil 52: Fehlercodes der fehlgeschlagenen Aufträge (höchstens MAX_ERROR_KINDS verschiedene), gleich lang wie tallies und notes. */
  codes: number[] = [];
  /** Teil 52: Wie oft jeder Fehlercode vorkam. */
  tallies: number[] = [];
  /** Teil 52: Die erste Systemmeldung zu jedem Fehlercode (bereinigt, nie Text aus dem Feld). */
  notes: string[] = [];
  /** Teil 52: Fehler mit weiteren Codes, die nicht mehr einzeln gezählt werden. */
  otherErrors: number = 0;
  /** Teil 53: Wie oft die Tastatur ein Feld als stumm erkannte (es bestätigt Aufträge nicht) und danach nur kurz wartete. */
  silentOn: number = 0;
  /** Teil 53: Aufträge, die in einem stummen Feld mit der kurzen Wartezeit hinausgingen. */
  silentJobs: number = 0;
  /** Teil 53: Leerzeichen, die wegen der gemeldeten Verzögerung des Feldes zurückgehalten wurden (45 ms und mehr). */
  heldByLag: number = 0;
  /** Teil 53: Leerzeichen, die wegen der geschätzten Cursor-Schrittzeit zurückgehalten wurden (45 ms und mehr). */
  heldByStep: number = 0;
  /** Teil 53: Leerzeichen, die wegen des Schalters „träge Apps“ zurückgehalten wurden. */
  heldBySwitch: number = 0;
  /** Teil 55: Meldungen der Cursorstelle, die als Verzögerung des Feldes gewertet wurden (genau eine Eingabe offen, höchstens LAG_MAX_MS). */
  reportsUsed: number = 0;
  /** Teil 55: Meldungen, die kamen, während mehrere Eingaben offen waren (die Zuordnung wäre unsicher), und deshalb nicht zählen. */
  reportsMixed: number = 0;
  /** Teil 55: Meldungen mit eindeutiger Zuordnung, aber über LAG_MAX_MS Verzögerung; das ist keine Anwendezeit des Feldes mehr. */
  reportsLate: number = 0;
  /** Teil 55: Meldungen, zu denen keine Eingabe offen war (Cursor von außen, doppelte Meldung). */
  reportsUnasked: number = 0;
  /** Teil 56: Wie oft die Tastatur eine Cursormeldung als „von außen bewegt“ deutete (Mitschrift verworfen, Textende wird neu gelesen). */
  externalMoves: number = 0;
  /** Teil 56: Wie oft die Tastatur das Textende des Feldes gelesen hat (getForward). */
  reads: number = 0;

  /** Teil 52: Zählt einen Fehler mit diesem Code; die erste Meldung dazu bleibt stehen. */
  noteError(code: number, note: string): void {
    for (let i: number = 0; i < this.codes.length; i++) {
      if (this.codes[i] === code) {
        this.tallies[i]++;
        return;
      }
    }
    if (this.codes.length < MAX_ERROR_KINDS) {
      this.codes.push(code);
      this.tallies.push(1);
      this.notes.push(note.length > MAX_ERROR_NOTE ? note.substring(0, MAX_ERROR_NOTE) : note);
    } else {
      this.otherErrors++;
    }
  }

  copy(): CallCounts {
    const out: CallCounts = new CallCounts();
    out.calls = this.calls;
    out.answers = this.answers;
    out.refusals = this.refusals;
    out.failures = this.failures;
    out.waitedOut = this.waitedOut;
    out.codes = this.codes.slice();
    out.tallies = this.tallies.slice();
    out.notes = this.notes.slice();
    out.otherErrors = this.otherErrors;
    out.silentOn = this.silentOn;
    out.silentJobs = this.silentJobs;
    out.heldByLag = this.heldByLag;
    out.heldByStep = this.heldByStep;
    out.heldBySwitch = this.heldBySwitch;
    out.reportsUsed = this.reportsUsed;
    out.reportsMixed = this.reportsMixed;
    out.reportsLate = this.reportsLate;
    out.reportsUnasked = this.reportsUnasked;
    out.externalMoves = this.externalMoves;
    out.reads = this.reads;
    return out;
  }

  /** Aufträge, auf die bisher keine Antwort und kein Fehler kam. */
  unanswered(): number {
    return Math.max(0, this.calls - this.answers - this.failures);
  }

  reset(): void {
    this.calls = 0;
    this.answers = 0;
    this.refusals = 0;
    this.failures = 0;
    this.waitedOut = 0;
    this.codes = [];
    this.tallies = [];
    this.notes = [];
    this.otherErrors = 0;
    this.silentOn = 0;
    this.silentJobs = 0;
    this.heldByLag = 0;
    this.heldByStep = 0;
    this.heldBySwitch = 0;
    this.reportsUsed = 0;
    this.reportsMixed = 0;
    this.reportsLate = 0;
    this.reportsUnasked = 0;
    this.externalMoves = 0;
    this.reads = 0;
  }
}

/** Auswertung der Zeiten eines Feldtyps: von der Taste bis die Antwort des Feldes da war, je Art der Eingabe, und die Antwortzeit selbst. */
export class FieldSummary {
  readonly text: MetricSummary;
  readonly space: MetricSummary;
  readonly correction: MetricSummary;
  readonly erase: MetricSummary;
  /** Dauer des Aufrufs: vom Abschicken bis zur Antwort des Feldes (ohne Wartezeit in der Warteschlange). */
  readonly answer: MetricSummary;
  /** Teil 51: Von der Taste bis zum Abschicken des Auftrags (Warteschlange und Zurückhalten), ohne Antwort des Feldes. */
  readonly sent: KindSummary;

  constructor(text: MetricSummary, space: MetricSummary, correction: MetricSummary, erase: MetricSummary,
    answer: MetricSummary, sent: KindSummary = KindSummary.empty()) {
    this.text = text;
    this.space = space;
    this.correction = correction;
    this.erase = erase;
    this.answer = answer;
    this.sent = sent;
  }

  static empty(): FieldSummary {
    return new FieldSummary(new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0),
      new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0));
  }

  total(): number {
    return this.text.count + this.space.count + this.correction.count + this.erase.count + this.answer.count +
      this.sent.total();
  }
}

/** Die Messreihen eines Feldtyps (normal oder träge); alle Zeiten in Millisekunden. */
export class FieldTimes {
  readonly text: Metric = new Metric();
  readonly space: Metric = new Metric();
  readonly correction: Metric = new Metric();
  readonly erase: Metric = new Metric();
  readonly answer: Metric = new Metric();
  /** Teil 51: Von der Taste bis zum Abschicken, je Art. */
  readonly sent: KindTimes = new KindTimes();

  /** Trägt die Zeit von der Taste bis zur Antwort des Feldes für diese Art der Eingabe ein. */
  add(kind: TypedKind, ms: number): void {
    switch (kind) {
      case TypedKind.SPACE:
        this.space.add(ms);
        break;
      case TypedKind.CORRECTION:
        this.correction.add(ms);
        break;
      case TypedKind.ERASE:
        this.erase.add(ms);
        break;
      default:
        this.text.add(ms);
        break;
    }
  }

  summary(): FieldSummary {
    return new FieldSummary(this.text.summary(), this.space.summary(), this.correction.summary(),
      this.erase.summary(), this.answer.summary(), this.sent.summary());
  }

  reset(): void {
    this.text.reset();
    this.space.reset();
    this.correction.reset();
    this.erase.reset();
    this.answer.reset();
    this.sent.reset();
  }
}

/** Momentaufnahme der Zeiten rund um Leertaste, Korrektur und Antwort des Feldes (Teil 50). */
export class TimingSnapshot {
  readonly spaceReaction: MetricSummary;
  readonly correctionLive: MetricSummary;
  /** Korrektursuchen im Tastendruck (Leertaste), mit und ohne fertiges Ergebnis. */
  readonly lookups: number;
  /** Davon Suchen, die im Tastendruck selbst rechnen mussten, weil das Ergebnis noch nicht vorlag. */
  readonly misses: number;
  readonly normal: FieldSummary;
  readonly slow: FieldSummary;
  /** Teil 51: Aufträge ans Feld und wie das Feld sie beantwortet hat. */
  readonly counts: CallCounts;
  /** Teil 52: Vom Abschicken bis zum Fehler eines Auftrags. */
  readonly failure: MetricSummary;
  /** Teil 53: Zeit vom Abschicken einer Eingabe bis das Feld die neue Cursorstelle meldet (jede Meldung einzeln). */
  readonly applyLag: MetricSummary;
  /** Teil 53: Der gleitende Wert daraus, nach dem die Tastatur entscheidet, ob ein Feld träge ist (ab 45 ms wird zurückgehalten). */
  readonly applyAvg: MetricSummary;
  /** Teil 56: Zeit, die das Feld für das Lesen des Textendes brauchte (Antwort auf getForward). */
  readonly readTime: MetricSummary;

  constructor(spaceReaction: MetricSummary, correctionLive: MetricSummary, lookups: number, misses: number,
    normal: FieldSummary, slow: FieldSummary, counts: CallCounts = new CallCounts(),
    failure: MetricSummary = new MetricSummary(0, 0, 0, 0), applyLag: MetricSummary = new MetricSummary(0, 0, 0, 0),
    applyAvg: MetricSummary = new MetricSummary(0, 0, 0, 0), readTime: MetricSummary = new MetricSummary(0, 0, 0, 0)) {
    this.spaceReaction = spaceReaction;
    this.correctionLive = correctionLive;
    this.lookups = lookups;
    this.misses = misses;
    this.normal = normal;
    this.slow = slow;
    this.counts = counts;
    this.failure = failure;
    this.applyLag = applyLag;
    this.applyAvg = applyAvg;
    this.readTime = readTime;
  }

  static empty(): TimingSnapshot {
    return new TimingSnapshot(new MetricSummary(0, 0, 0, 0), new MetricSummary(0, 0, 0, 0), 0, 0,
      FieldSummary.empty(), FieldSummary.empty());
  }

  /** Wurde schon etwas gemessen? */
  hasData(): boolean {
    return this.spaceReaction.count + this.correctionLive.count + this.lookups + this.normal.total() +
      this.slow.total() + this.counts.calls + this.failure.count + this.applyLag.count + this.readTime.count > 0;
  }
}

/** Momentaufnahme aller Messreihen für die Entwickleranzeige. */
export class MetricsSnapshot {
  readonly keyReaction: MetricSummary;
  readonly suggestionCompute: MetricSummary;
  readonly suggestionDelay: MetricSummary;
  readonly swipeFinish: MetricSummary;
  readonly swipeSearch: MetricSummary;
  readonly swipeCounts: SwipeCounts;
  /** Teil 50: Leertaste, Korrektursuche und Antwortzeiten der Felder. */
  readonly timing: TimingSnapshot;

  constructor(keyReaction: MetricSummary, suggestionCompute: MetricSummary, suggestionDelay: MetricSummary,
    swipeFinish: MetricSummary, swipeSearch: MetricSummary, swipeCounts: SwipeCounts,
    timing: TimingSnapshot = TimingSnapshot.empty()) {
    this.keyReaction = keyReaction;
    this.suggestionCompute = suggestionCompute;
    this.suggestionDelay = suggestionDelay;
    this.swipeFinish = swipeFinish;
    this.swipeSearch = swipeSearch;
    this.swipeCounts = swipeCounts;
    this.timing = timing;
  }
}

/**
 * Messwerte der Tastatur. Sie enthalten nur Zeiten, nie Text. Gemessen wird immer (zwei Uhrablesungen je
 * Ereignis); angezeigt werden sie nur in der Entwickleranzeige der Schnelleinstellungen.
 */
export class Metrics {
  private static instance: Metrics | undefined = undefined;

  /** Zeit im Tastencode von „Taste losgelassen“ bis zur Rückkehr (ohne Vorschläge, ohne Zeichnen). */
  readonly keyReaction: Metric = new Metric();
  /** Reine Rechenzeit für die drei Vorschläge. */
  readonly suggestionCompute: Metric = new Metric();
  /** Vom Tastendruck bis die Vorschläge in der Leiste stehen (Wartezeit plus Rechenzeit). */
  readonly suggestionDelay: Metric = new Metric();
  /**
   * Zeit vom Loslassen eines Wischens bis das Wort an das Eingabefeld übergeben ist: Pfad auswerten (Glätten, Abtasten,
   * Tasten entlang des Pfads), Wörter suchen und einfügen. Bis zum Zeichnen im Feld kommt die Zeit der App dazu.
   * (Bis Teil 12 war es nur die Auswertung des Pfads; die Suche zählte seit Teil 12 schon mit.)
   */
  readonly swipeFinish: Metric = new Metric();
  /** Zeit der Wortsuche zu einem Wischen (Kandidaten nach Form und Sprachmodell), ohne das Auswerten des Pfads. */
  readonly swipeSearch: Metric = new Metric();
  readonly swipeCounts: SwipeCounts = new SwipeCounts();
  /** Teil 50: Zeit im Tastencode für die Leertaste (mit der Korrektur, die dabei läuft), ohne Zeichnen. */
  readonly spaceReaction: Metric = new Metric();
  /** Teil 50: Dauer einer Korrektursuche, die im Tastendruck selbst rechnen musste (Ergebnis lag noch nicht vor). */
  readonly correctionLive: Metric = new Metric();
  /** Teil 50: Korrektursuchen im Tastendruck insgesamt. */
  lookups: number = 0;
  /** Teil 50: Davon ohne fertiges Ergebnis. */
  misses: number = 0;
  /** Teil 51: Aufträge ans Feld und ihre Antworten. */
  readonly calls: CallCounts = new CallCounts();
  /** Teil 52: Zeit vom Abschicken eines Auftrags bis das Feld mit einem Fehler antwortet. */
  readonly failure: Metric = new Metric();
  /** Teil 53: Verzögerung des Feldes je Meldung der Cursorstelle. */
  readonly applyLag: Metric = new Metric();
  /** Teil 53: Gleitender Wert der Verzögerung nach jeder Meldung. */
  readonly applyAvg: Metric = new Metric();
  /** Teil 56: Antwortzeit des Feldes auf das Lesen des Textendes. */
  readonly readTime: Metric = new Metric();
  /** Teil 50: Zeiten in Feldern, die Antworten zügig geben. */
  readonly normalField: FieldTimes = new FieldTimes();
  /** Teil 50: Zeiten in Feldern, die die Tastatur als träge behandelt (Text nicht lesbar, langsame Antworten oder Schalter „träge Apps“). */
  readonly slowField: FieldTimes = new FieldTimes();

  static get(): Metrics {
    const existing: Metrics | undefined = Metrics.instance;
    if (existing !== undefined) {
      return existing;
    }
    const created: Metrics = new Metrics();
    Metrics.instance = created;
    return created;
  }

  /** Die Messreihen für normale oder träge Felder. */
  field(slow: boolean): FieldTimes {
    return slow ? this.slowField : this.normalField;
  }

  snapshot(): MetricsSnapshot {
    const timing: TimingSnapshot = new TimingSnapshot(this.spaceReaction.summary(), this.correctionLive.summary(),
      this.lookups, this.misses, this.normalField.summary(), this.slowField.summary(), this.calls.copy(), this.failure.summary(),
      this.applyLag.summary(), this.applyAvg.summary(), this.readTime.summary());
    return new MetricsSnapshot(this.keyReaction.summary(), this.suggestionCompute.summary(),
      this.suggestionDelay.summary(), this.swipeFinish.summary(), this.swipeSearch.summary(), this.swipeCounts.copy(),
      timing);
  }

  resetAll(): void {
    this.keyReaction.reset();
    this.suggestionCompute.reset();
    this.suggestionDelay.reset();
    this.swipeFinish.reset();
    this.swipeSearch.reset();
    this.swipeCounts.reset();
    this.spaceReaction.reset();
    this.correctionLive.reset();
    this.lookups = 0;
    this.misses = 0;
    this.normalField.reset();
    this.slowField.reset();
    this.calls.reset();
    this.failure.reset();
    this.applyLag.reset();
    this.applyAvg.reset();
    this.readTime.reset();
  }
}
