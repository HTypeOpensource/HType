import { CrashNote } from '../keyboard/guard/CrashLog';
import { RunNote } from '../keyboard/guard/RunLog';
import { DevStats } from '../keyboard/DevStatsFile';
import { CallCounts, FieldSummary, MetricsSnapshot } from '../keyboard/Metrics';
import { describeErrors, describeMetric, formatStamp } from './DisplayText';

/** So viele Zeichen der Fehlermeldung kommen höchstens in den Bericht. */
const MAX_CRASH_CHARS: number = 600;

function appendField(lines: string[], title: string, field: FieldSummary): void {
  lines.push(`${title}, Zeichen, Taste bis Antwort: ${describeMetric(field.text)}`);
  lines.push(`${title}, Leerzeichen, Taste bis Antwort: ${describeMetric(field.space)}`);
  lines.push(`${title}, Wort ersetzen, Taste bis Antwort: ${describeMetric(field.correction)}`);
  lines.push(`${title}, Löschen, Taste bis Antwort: ${describeMetric(field.erase)}`);
  lines.push(`${title}, Antwortzeit des Feldes: ${describeMetric(field.answer)}`);
  lines.push(`${title}, Zeichen, Taste bis Abschicken: ${describeMetric(field.sent.text)}`);
  lines.push(`${title}, Leerzeichen, Taste bis Abschicken: ${describeMetric(field.sent.space)}`);
  lines.push(`${title}, Wort ersetzen, Taste bis Abschicken: ${describeMetric(field.sent.correction)}`);
  lines.push(`${title}, Löschen, Taste bis Abschicken: ${describeMetric(field.sent.erase)}`);
}

/** Teil 50: Die Messwerte der Tastatur (nur Zeiten und Zähler) und die Zeiten rund um Leertaste, Korrektur und Antwort des Feldes. */
function appendTimes(lines: string[], stats: DevStats): void {
  const snapshot: MetricsSnapshot = stats.snapshot;
  lines.push(`Messwerte (Stand ${formatStamp(stats.savedAt)})`);
  lines.push(`Tastenreaktion: ${describeMetric(snapshot.keyReaction)}`);
  lines.push(`Rechenzeit der Vorschläge: ${describeMetric(snapshot.suggestionCompute)}`);
  lines.push(`Vorschläge nach dem Tastendruck: ${describeMetric(snapshot.suggestionDelay)}`);
  lines.push(`Leertaste im Tastencode: ${describeMetric(snapshot.timing.spaceReaction)}`);
  lines.push(`Korrektursuche im Tastendruck: ${describeMetric(snapshot.timing.correctionLive)}, Suchen ${snapshot.timing.lookups}, davon ohne fertiges Ergebnis ${snapshot.timing.misses}`);
  const counts: CallCounts = snapshot.timing.counts;
  lines.push(`Aufträge ans Feld: ${counts.calls}, beantwortet ${counts.answers} (abgelehnt ${counts.refusals}), fehlgeschlagen ${counts.failures}, ohne Antwort ${counts.unanswered()}, Warteschlange ohne Antwort weitergegangen ${counts.waitedOut} Mal`);
  lines.push(`Fehler der Aufrufe: ${describeErrors(counts)}`);
  lines.push(`Zeit vom Abschicken bis zum Fehler: ${describeMetric(snapshot.timing.failure)}`);
  lines.push(`Stumme Felder (Aufträge ohne Antwort, Tastatur wartet nur kurz): ${counts.silentOn} Mal erkannt, ${counts.silentJobs} Aufträge mit kurzer Wartezeit`);
  lines.push(`Leerzeichen zurückgehalten: wegen Verzögerung des Feldes ${counts.heldByLag}, wegen Cursor-Schrittzeit ${counts.heldByStep}, wegen Schalter „träge Apps“ ${counts.heldBySwitch}`);
  lines.push(`Verzögerung des Feldes bis zur gemeldeten Cursorstelle (jede Meldung, auch unsichere Zuordnungen): ${describeMetric(snapshot.timing.applyLag)}`);
  lines.push(`Meldungen der Cursorstelle: gewertet ${counts.reportsUsed}, bei mehreren offenen Eingaben übergangen ${counts.reportsMixed}, über 500 ms übergangen ${counts.reportsLate}, ohne offene Eingabe ${counts.reportsUnasked}`);
  lines.push(`Textende lesen: ${counts.reads} Mal, Antwortzeit des Feldes: ${describeMetric(snapshot.timing.readTime)}; Cursormeldung als „von außen bewegt“ gedeutet: ${counts.externalMoves} Mal`);
  lines.push(`Wert, nach dem entschieden wird (Median der gewerteten Meldungen, ab 45 ms wird zurückgehalten): ${describeMetric(snapshot.timing.applyAvg)}`);
  appendField(lines, 'Normale Felder', snapshot.timing.normal);
  appendField(lines, 'Träge Felder', snapshot.timing.slow);
}

/**
 * Der Bericht für den Entwickler (Teil 38): Version, Gerät und alles, was die Entwickler-Seite zeigt, als ein Text, den ein Knopf
 * in die Zwischenablage legt. Er enthält nur Zahlen, feste Wörter und die Fehlermeldung der Tastatur, nie Text aus einem Feld.
 */
export function buildReport(version: string, device: string, run: RunNote | undefined, crash: CrashNote | undefined,
  stats: DevStats | undefined = undefined): string {
  const lines: string[] = [];
  lines.push('HType, Bericht');
  lines.push(`Version: ${version}`);
  lines.push(`Gerät: ${device}`);
  if (run === undefined) {
    lines.push('Lauf: noch kein Start vermerkt');
  } else {
    lines.push(`Starts der Tastatur: ${run.starts}, ohne sauberes Ende: ${run.unclean}, letzter Start: ${formatStamp(run.lastStart)}`);
    if (run.stalls > 0) {
      lines.push(`Blockaden über 1,5 s: ${run.stalls}, längste ${run.worstStall} ms (${formatStamp(run.worstStallAt)})`);
    }
    lines.push(run.cursor.length > 0 ? `Cursor im zuletzt bewegten Feld (${formatStamp(run.cursorAt)}): ${run.cursor}` :
      'Cursor im zuletzt bewegten Feld: noch nichts vermerkt');
    lines.push(run.edit.length > 0 ? `Eingaben im zuletzt benutzten Feld (${formatStamp(run.editAt)}): ${run.edit}` :
      'Eingaben im zuletzt benutzten Feld: noch nichts vermerkt');
    if (run.probe.length > 0) {
      lines.push(`Cursor-Test (${formatStamp(run.probeAt)}): ${run.probe}`);
    }
    if (run.sms.length > 0) {
      lines.push(`SMS-Ereignis (${formatStamp(run.smsAt)}): ${run.sms}`);
    }
  }
  if (stats !== undefined && stats.hasData()) {
    appendTimes(lines, stats);
  } else {
    lines.push('Messwerte: noch keine');
  }
  if (crash === undefined) {
    lines.push('Letzter abgefangener Fehler: keiner');
  } else {
    const message: string = crash.message.length > MAX_CRASH_CHARS ? crash.message.substring(0, MAX_CRASH_CHARS) + '…' : crash.message;
    lines.push(`Letzter abgefangener Fehler (${formatStamp(crash.at)}, insgesamt ${crash.count}): ${message}`);
  }
  return lines.join('\n');
}
