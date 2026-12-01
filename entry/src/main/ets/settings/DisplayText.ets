import { CallCounts, MetricsSnapshot, MetricSummary } from '../keyboard/Metrics';

/** Ziel für die Vorschläge: 95 % standen nach höchstens so vielen Millisekunden in der Leiste. */
export const SUGGESTION_GOAL_MS: number = 30;
/** Ziel für das Wischen: 95 % der Wörter waren höchstens so viele Millisekunden nach dem Loslassen übergeben. */
export const SWIPE_GOAL_MS: number = 50;

/** Ausgang einer Zielprüfung. */
export enum Goal {
  NONE = 0,
  OK = 1,
  MISS = 2
}

/** Millisekunden mit Komma: zwei Nachkommastellen unter 10 ms, sonst eine. */
export function formatMs(value: number): string {
  const digits: number = value < 10 ? 2 : 1;
  return `${value.toFixed(digits).replace('.', ',')} ms`;
}

/** Eine Zeile für eine Messreihe: Mittelwert, 95-%-Wert, Maximum und Anzahl; „–“, solange nichts gemessen wurde. */
export function describeMetric(summary: MetricSummary): string {
  if (summary.count === 0) {
    return '–';
  }
  return `Ø ${formatMs(summary.mean)}  ·  95 % ${formatMs(summary.p95)}  ·  max ${formatMs(summary.max)}  ·  n = ${summary.count}`;
}

/** Teil 52: Die Fehlercodes der Aufrufe als eine Zeile: „Code 12800003: 514 Mal (Meldung)“; „keine“, wenn nichts fehlschlug. */
export function describeErrors(counts: CallCounts): string {
  if (counts.codes.length === 0 && counts.otherErrors === 0) {
    return 'keine';
  }
  const parts: string[] = [];
  for (let i: number = 0; i < counts.codes.length; i++) {
    const note: string = counts.notes[i].length > 0 ? ` (${counts.notes[i]})` : '';
    parts.push(`Code ${counts.codes[i]}: ${counts.tallies[i]} Mal${note}`);
  }
  if (counts.otherErrors > 0) {
    parts.push(`weitere Codes: ${counts.otherErrors} Mal`);
  }
  return parts.join('; ');
}

export function suggestionGoal(snapshot: MetricsSnapshot): Goal {
  const delay: MetricSummary = snapshot.suggestionDelay;
  if (delay.count === 0) {
    return Goal.NONE;
  }
  return delay.p95 > SUGGESTION_GOAL_MS ? Goal.MISS : Goal.OK;
}

export function swipeGoal(snapshot: MetricsSnapshot): Goal {
  const finish: MetricSummary = snapshot.swipeFinish;
  if (finish.count === 0) {
    return Goal.NONE;
  }
  return finish.p95 > SWIPE_GOAL_MS ? Goal.MISS : Goal.OK;
}

function two(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

/** Zeitpunkt als „09.11.2026, 19:06“ (24-Stunden-Uhr, Ortszeit des Geräts). */
export function formatStamp(millis: number): string {
  if (!Number.isFinite(millis) || millis <= 0) {
    return '–';
  }
  const d: Date = new Date(millis);
  return `${two(d.getDate())}.${two(d.getMonth() + 1)}.${d.getFullYear()}, ${two(d.getHours())}:${two(d.getMinutes())}`;
}

/** Uhrzeit mit Sekunden als „14:03:21“ (24-Stunden-Uhr); „–“ bei ungültigen Werten. */
export function formatClock(millis: number): string {
  if (!Number.isFinite(millis) || millis <= 0) {
    return '–';
  }
  const d: Date = new Date(millis);
  return `${two(d.getHours())}:${two(d.getMinutes())}:${two(d.getSeconds())}`;
}

/** Größe als „812 Byte“, „3,4 KB“ oder „1,2 MB“ (Komma, 1024er-Schritte). */
export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes < 0) {
    return '–';
  }
  if (bytes < 1024) {
    return `${Math.round(bytes)} Byte`;
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1).replace('.', ',')} KB`;
  }
  return `${(bytes / (1024 * 1024)).toFixed(1).replace('.', ',')} MB`;
}

/** „Nicht vorhanden“ ist Sache der Oberfläche; hier nur Anzahl und Größe: „1 Eintrag · 812 Byte“, „24 Einträge · 3,4 KB“. */
export function describeStored(count: number, bytes: number): string {
  const noun: string = count === 1 ? 'Eintrag' : 'Einträge';
  return `${count} ${noun} · ${formatBytes(bytes)}`;
}
