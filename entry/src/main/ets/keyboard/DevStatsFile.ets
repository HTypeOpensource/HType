import { Log } from '../common/Log';
import { CallCounts, FieldSummary, KindSummary, MAX_ERROR_KINDS, MAX_ERROR_NOTE, MetricsSnapshot, MetricSummary, SwipeCounts, TimingSnapshot } from './Metrics';
import { PersonalFileIo } from './predict/PersonalDictionary';

/** Name der Datei mit den zuletzt gesicherten Messwerten (nur Zeiten und Zähler, nie Text). */
export const DEVSTATS_FILE: string = 'devstats.json';

const FORMAT_NAME: string = 'tasta-devstats';
const FORMAT_VERSION: number = 7;
const TAG: string = 'Messwerte';

class SeriesJson {
  n: number = 0;
  mean: number = 0;
  p95: number = 0;
  max: number = 0;
}

/** Teil 51: Zeiten je Art der Eingabe. */
class KindJson {
  text: SeriesJson = new SeriesJson();
  space: SeriesJson = new SeriesJson();
  correction: SeriesJson = new SeriesJson();
  erase: SeriesJson = new SeriesJson();
}

/** Teil 52: Ein Fehlercode mit Anzahl und der ersten Meldung dazu. */
class ErrorJson {
  code: number = -1;
  n: number = 0;
  note: string = '';
}

/** Teil 51: Zähler der Aufträge ans Feld. */
class CallsJson {
  calls: number = 0;
  answers: number = 0;
  refusals: number = 0;
  failures: number = 0;
  waitedOut: number = 0;
  errors: ErrorJson[] = [];
  otherErrors: number = 0;
  silentOn: number = 0;
  silentJobs: number = 0;
  heldByLag: number = 0;
  heldByStep: number = 0;
  heldBySwitch: number = 0;
  reportsUsed: number = 0;
  reportsMixed: number = 0;
  reportsLate: number = 0;
  reportsUnasked: number = 0;
  externalMoves: number = 0;
  reads: number = 0;
}

/** Teil 50: die Zeiten eines Feldtyps. */
class FieldJson {
  text: SeriesJson = new SeriesJson();
  space: SeriesJson = new SeriesJson();
  correction: SeriesJson = new SeriesJson();
  erase: SeriesJson = new SeriesJson();
  answer: SeriesJson = new SeriesJson();
  sent: KindJson = new KindJson();
}

/** Teil 50: Leertaste, Korrektursuche und Antwortzeiten der Felder. */
class TimingJson {
  spaceReaction: SeriesJson = new SeriesJson();
  correctionLive: SeriesJson = new SeriesJson();
  lookups: number = 0;
  misses: number = 0;
  normal: FieldJson = new FieldJson();
  slow: FieldJson = new FieldJson();
  counts: CallsJson = new CallsJson();
  failure: SeriesJson = new SeriesJson();
  applyLag: SeriesJson = new SeriesJson();
  applyAvg: SeriesJson = new SeriesJson();
  readTime: SeriesJson = new SeriesJson();
}

class StatsJson {
  format: string = '';
  version: number = 0;
  savedAt: number = 0;
  keyReaction: SeriesJson = new SeriesJson();
  suggestionCompute: SeriesJson = new SeriesJson();
  suggestionDelay: SeriesJson = new SeriesJson();
  swipeFinish: SeriesJson = new SeriesJson();
  swipeSearch: SeriesJson = new SeriesJson();
  taps: number = 0;
  slides: number = 0;
  swipes: number = 0;
  aborted: number = 0;
  timing: TimingJson = new TimingJson();
}

/** Die Messwerte, wie die App sie anzeigt: das Gelesene samt Zeitpunkt des Sicherns (Millisekunden seit 1970). */
export class DevStats {
  readonly savedAt: number;
  readonly snapshot: MetricsSnapshot;

  constructor(savedAt: number, snapshot: MetricsSnapshot) {
    this.savedAt = savedAt;
    this.snapshot = snapshot;
  }

  /** Hat die Tastatur schon etwas gemessen? */
  hasData(): boolean {
    const s: MetricsSnapshot = this.snapshot;
    return s.keyReaction.count + s.suggestionCompute.count + s.suggestionDelay.count + s.swipeFinish.count +
      s.swipeSearch.count + s.swipeCounts.taps + s.swipeCounts.swipes > 0 || s.timing.hasData();
  }
}

function seriesOf(summary: MetricSummary): SeriesJson {
  const out: SeriesJson = new SeriesJson();
  out.n = summary.count;
  out.mean = summary.mean;
  out.p95 = summary.p95;
  out.max = summary.max;
  return out;
}

function kindJsonOf(summary: KindSummary): KindJson {
  const out: KindJson = new KindJson();
  out.text = seriesOf(summary.text);
  out.space = seriesOf(summary.space);
  out.correction = seriesOf(summary.correction);
  out.erase = seriesOf(summary.erase);
  return out;
}

function callsJsonOf(counts: CallCounts): CallsJson {
  const out: CallsJson = new CallsJson();
  out.calls = counts.calls;
  out.answers = counts.answers;
  out.refusals = counts.refusals;
  out.failures = counts.failures;
  out.waitedOut = counts.waitedOut;
  for (let i: number = 0; i < counts.codes.length; i++) {
    const entry: ErrorJson = new ErrorJson();
    entry.code = counts.codes[i];
    entry.n = counts.tallies[i];
    entry.note = counts.notes[i];
    out.errors.push(entry);
  }
  out.otherErrors = counts.otherErrors;
  out.silentOn = counts.silentOn;
  out.silentJobs = counts.silentJobs;
  out.heldByLag = counts.heldByLag;
  out.heldByStep = counts.heldByStep;
  out.heldBySwitch = counts.heldBySwitch;
  out.reportsUsed = counts.reportsUsed;
  out.reportsMixed = counts.reportsMixed;
  out.reportsLate = counts.reportsLate;
  out.reportsUnasked = counts.reportsUnasked;
  out.externalMoves = counts.externalMoves;
  out.reads = counts.reads;
  return out;
}

function fieldJsonOf(summary: FieldSummary): FieldJson {
  const out: FieldJson = new FieldJson();
  out.text = seriesOf(summary.text);
  out.space = seriesOf(summary.space);
  out.correction = seriesOf(summary.correction);
  out.erase = seriesOf(summary.erase);
  out.answer = seriesOf(summary.answer);
  out.sent = kindJsonOf(summary.sent);
  return out;
}

function timingJsonOf(timing: TimingSnapshot): TimingJson {
  const out: TimingJson = new TimingJson();
  out.spaceReaction = seriesOf(timing.spaceReaction);
  out.correctionLive = seriesOf(timing.correctionLive);
  out.lookups = timing.lookups;
  out.misses = timing.misses;
  out.normal = fieldJsonOf(timing.normal);
  out.slow = fieldJsonOf(timing.slow);
  out.counts = callsJsonOf(timing.counts);
  out.failure = seriesOf(timing.failure);
  out.applyLag = seriesOf(timing.applyLag);
  out.applyAvg = seriesOf(timing.applyAvg);
  out.readTime = seriesOf(timing.readTime);
  return out;
}

function numberOf(value: number | undefined, fallback: number): number {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 ? value : fallback;
}

function summaryOf(series: SeriesJson | undefined): MetricSummary {
  if (series === undefined || series === null || typeof series !== 'object') {
    return new MetricSummary(0, 0, 0, 0);
  }
  return new MetricSummary(numberOf(series.n, 0), numberOf(series.mean, 0), numberOf(series.p95, 0),
    numberOf(series.max, 0));
}

/** Dateien bis Version 2 haben keine Abschickzeiten (Teil 51): Dann sind die Reihen leer. */
function kindSummaryOf(json: KindJson | undefined): KindSummary {
  if (json === undefined || json === null || typeof json !== 'object') {
    return KindSummary.empty();
  }
  return new KindSummary(summaryOf(json.text), summaryOf(json.space), summaryOf(json.correction), summaryOf(json.erase));
}

function countsOf(json: CallsJson | undefined): CallCounts {
  const out: CallCounts = new CallCounts();
  if (json === undefined || json === null || typeof json !== 'object') {
    return out;
  }
  out.calls = numberOf(json.calls, 0);
  out.answers = numberOf(json.answers, 0);
  out.refusals = numberOf(json.refusals, 0);
  out.failures = numberOf(json.failures, 0);
  out.waitedOut = numberOf(json.waitedOut, 0);
  out.otherErrors = numberOf(json.otherErrors, 0);
  out.silentOn = numberOf(json.silentOn, 0);
  out.silentJobs = numberOf(json.silentJobs, 0);
  out.heldByLag = numberOf(json.heldByLag, 0);
  out.heldByStep = numberOf(json.heldByStep, 0);
  out.heldBySwitch = numberOf(json.heldBySwitch, 0);
  out.reportsUsed = numberOf(json.reportsUsed, 0);
  out.reportsMixed = numberOf(json.reportsMixed, 0);
  out.reportsLate = numberOf(json.reportsLate, 0);
  out.reportsUnasked = numberOf(json.reportsUnasked, 0);
  out.externalMoves = numberOf(json.externalMoves, 0);
  out.reads = numberOf(json.reads, 0);
  // Teil 52: Fehlercodes; Dateien bis Version 3 haben keine. Ungültige Einträge fallen weg.
  if (Array.isArray(json.errors)) {
    for (let i: number = 0; i < json.errors.length && out.codes.length < MAX_ERROR_KINDS; i++) {
      const entry: ErrorJson | undefined = json.errors[i];
      if (entry === undefined || entry === null || typeof entry !== 'object' || typeof entry.code !== 'number' ||
        !Number.isFinite(entry.code)) {
        continue;
      }
      out.codes.push(entry.code);
      out.tallies.push(numberOf(entry.n, 0));
      out.notes.push(typeof entry.note === 'string' ? entry.note.substring(0, MAX_ERROR_NOTE) : '');
    }
  }
  return out;
}

function fieldSummaryOf(json: FieldJson | undefined): FieldSummary {
  if (json === undefined || json === null || typeof json !== 'object') {
    return FieldSummary.empty();
  }
  return new FieldSummary(summaryOf(json.text), summaryOf(json.space), summaryOf(json.correction), summaryOf(json.erase),
    summaryOf(json.answer), kindSummaryOf(json.sent));
}

/** Dateien bis Version 1 haben keine Zeiten (Teil 50): Dann ist alles leer. */
function timingOf(json: TimingJson | undefined): TimingSnapshot {
  if (json === undefined || json === null || typeof json !== 'object') {
    return TimingSnapshot.empty();
  }
  return new TimingSnapshot(summaryOf(json.spaceReaction), summaryOf(json.correctionLive), numberOf(json.lookups, 0),
    numberOf(json.misses, 0), fieldSummaryOf(json.normal), fieldSummaryOf(json.slow), countsOf(json.counts),
    summaryOf(json.failure), summaryOf(json.applyLag), summaryOf(json.applyAvg), summaryOf(json.readTime));
}

/**
 * Die Tastatur sichert ihre Messwerte, wenn ein Eingabefeld endet (und nur mit eingeschalteter Entwickleranzeige);
 * die Einstellungs-App liest die Datei und zeigt sie an. Die Datei enthält nur Zeiten und Zähler.
 */
export class DevStatsFile {
  /** Schreibt die Messwerte. Wahr, wenn es geklappt hat. */
  static save(io: PersonalFileIo, snapshot: MetricsSnapshot, now: number): boolean {
    const data: StatsJson = new StatsJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    data.savedAt = now;
    data.keyReaction = seriesOf(snapshot.keyReaction);
    data.suggestionCompute = seriesOf(snapshot.suggestionCompute);
    data.suggestionDelay = seriesOf(snapshot.suggestionDelay);
    data.swipeFinish = seriesOf(snapshot.swipeFinish);
    data.swipeSearch = seriesOf(snapshot.swipeSearch);
    data.taps = snapshot.swipeCounts.taps;
    data.slides = snapshot.swipeCounts.slides;
    data.swipes = snapshot.swipeCounts.swipes;
    data.aborted = snapshot.swipeCounts.aborted;
    data.timing = timingJsonOf(snapshot.timing);
    const ok: boolean = io.write(JSON.stringify(data));
    if (!ok) {
      Log.warn(TAG, 'Messwerte nicht gesichert');
    }
    return ok;
  }

  /** Liest die Datei; undefined, wenn es sie nicht gibt oder sie nicht gültig ist. */
  static load(io: PersonalFileIo): DevStats | undefined {
    const text: string | undefined = io.read();
    if (text === undefined) {
      return undefined;
    }
    try {
      const data: StatsJson | null = JSON.parse(text) as StatsJson | null;
      if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME || typeof data.version !== 'number' ||
        data.version < 1 || data.version > FORMAT_VERSION) {
        return undefined;
      }
      const counts: SwipeCounts = new SwipeCounts();
      counts.taps = numberOf(data.taps, 0);
      counts.slides = numberOf(data.slides, 0);
      counts.swipes = numberOf(data.swipes, 0);
      counts.aborted = numberOf(data.aborted, 0);
      const snapshot: MetricsSnapshot = new MetricsSnapshot(summaryOf(data.keyReaction), summaryOf(data.suggestionCompute),
        summaryOf(data.suggestionDelay), summaryOf(data.swipeFinish), summaryOf(data.swipeSearch), counts,
        timingOf(data.timing));
      return new DevStats(numberOf(data.savedAt, 0), snapshot);
    } catch (e) {
      Log.warn(TAG, `Datei nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }
}
