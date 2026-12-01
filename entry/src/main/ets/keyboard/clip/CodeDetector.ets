/**
 * Erkennt einen Bestätigungscode (SMS-Code, TAN, Einmalpasswort) in kopiertem Text (Teil 34).
 *
 * Die Tastatur darf SMS nicht selbst lesen (das braucht eine Systemberechtigung, die Huawei nur an eigene Apps vergibt).
 * Sie sieht den Code erst, wenn der Nutzer ihn kopiert, etwa über den Kopieren-Knopf der Benachrichtigung oder durch langes
 * Drücken auf die SMS. Dann steht in der Zwischenablage entweder nur der Code oder die ganze Nachricht. Diese Datei holt den
 * Code aus beidem heraus. Sie arbeitet ohne reguläre Ausdrücke, damit nichts von der Regex-Maschine der Laufzeit abhängt.
 *
 * Die Erkennung ist bewusst vorsichtig: Ein Code ist eine Folge von 4 bis 8 Ziffern (auch als 3+3 mit Leerzeichen oder
 * Bindestrich, wie bei Google und Microsoft). In einer längeren Nachricht zählt sie nur, wenn ein Stichwort wie „Code“, „TAN“
 * oder „Passwort“ in der Nähe steht; Beträge, Uhrzeiten, Daten, Telefon- und Bestellnummern werden übergangen. Findet sich kein
 * Code, bleibt das normale Angebot mit dem ganzen Text. Wird doch einmal eine falsche Zahl angeboten, sieht der Nutzer sie in
 * der Leiste, bevor er tippt.
 */

/** Kürzester und längster Code in Ziffern. */
export const CODE_MIN_DIGITS: number = 4;
export const CODE_MAX_DIGITS: number = 8;
/** Längster Text, in dem nach einem Code gesucht wird (eine SMS hat wenige hundert Zeichen; längerer Text ist keine). */
export const CODE_MAX_TEXT: number = 600;
/** So weit (in Zeichen) darf ein Stichwort höchstens von der Ziffernfolge entfernt stehen. */
export const CODE_MAX_GAP: number = 60;

/** Stichwörter, die als Teil eines Wortes genügen („Bestätigungscode“, „Sicherheitscode“, „pushTAN“ …). */
const KEYS_PART: string[] = [
  'code', 'kennwort', 'passwort', 'password', 'verif', 'bestätig', 'bestaetig', 'sicherheit', 'security',
  'einmal', 'one-time', 'onetime', 'freigabe', 'freigeben', 'authentifi', 'anmeld', 'login', 'confirm',
  'pushtan', 'chiptan', 'mtan', 'smstan', 'token', 'kennung', 'aktivier'
];
/** Kurze Stichwörter zählen nur als ganzes Wort („tan“ steckt sonst in „Standard“). */
const KEYS_WORD: string[] = ['tan', 'pin', 'otp', '2fa', 'sms-tan'];
/** Folgt diese Angabe auf eine Zahl, ist es ein Betrag, eine Uhrzeit oder Ähnliches, kein Code. */
const UNITS: string[] = ['%', '€', 'eur', 'cent', 'uhr'];

/** Eine Folge von Ziffern im Text: Anfang (einschließlich), Ende (ausschließlich) und die Ziffern ohne Trennzeichen. */
class DigitRun {
  readonly start: number;
  readonly end: number;
  readonly digits: string;

  constructor(start: number, end: number, digits: string) {
    this.start = start;
    this.end = end;
    this.digits = digits;
  }
}

function isDigitCode(c: number): boolean {
  return c >= 48 && c <= 57;
}

function digitAt(text: string, index: number): boolean {
  return index >= 0 && index < text.length && isDigitCode(text.charCodeAt(index));
}

/** Ein Buchstabe (lateinisch mit Umlauten und Akzenten). */
function letterAt(text: string, index: number): boolean {
  if (index < 0 || index >= text.length) {
    return false;
  }
  const c: number = text.charCodeAt(index);
  if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122)) {
    return true;
  }
  return c >= 0xC0 && c <= 0x24F && c !== 0xD7 && c !== 0xF7;
}

function allDigits(text: string): boolean {
  if (text.length === 0) {
    return false;
  }
  for (let i = 0; i < text.length; i++) {
    if (!isDigitCode(text.charCodeAt(i))) {
      return false;
    }
  }
  return true;
}

/** Steht nur der Code selbst im Text? Auch „123 456“, „123-456“ und „G-123456“ (Google). Liefert die Ziffern, sonst ''. */
function pureCode(text: string): string {
  if (allDigits(text)) {
    return text.length >= CODE_MIN_DIGITS && text.length <= CODE_MAX_DIGITS ? text : '';
  }
  if (text.length === 7 && allDigits(text.substring(0, 3)) && allDigits(text.substring(4)) &&
    (text.charAt(3) === ' ' || text.charAt(3) === '-')) {
    return text.substring(0, 3) + text.substring(4);
  }
  if (text.length === 8 && text.startsWith('G-') && allDigits(text.substring(2))) {
    return text.substring(2);
  }
  return '';
}

/** Alle Ziffernfolgen des Textes; zwei Dreiergruppen, durch ein Leerzeichen oder einen Bindestrich getrennt, sind eine. */
function digitRuns(text: string): DigitRun[] {
  const raw: DigitRun[] = [];
  let i: number = 0;
  while (i < text.length) {
    if (!digitAt(text, i)) {
      i++;
      continue;
    }
    let j: number = i;
    while (digitAt(text, j)) {
      j++;
    }
    raw.push(new DigitRun(i, j, text.substring(i, j)));
    i = j;
  }
  const runs: DigitRun[] = [];
  let k: number = 0;
  while (k < raw.length) {
    const a: DigitRun = raw[k];
    const b: DigitRun | undefined = k + 1 < raw.length ? raw[k + 1] : undefined;
    const sep: string = a.end < text.length ? text.charAt(a.end) : '';
    if (b !== undefined && a.digits.length === 3 && b.digits.length === 3 && b.start === a.end + 1 &&
      (sep === ' ' || sep === '-')) {
      runs.push(new DigitRun(a.start, b.end, a.digits + b.digits));
      k += 2;
      continue;
    }
    runs.push(a);
    k++;
  }
  return runs;
}

/** Ein Trennzeichen, das in Zahlen vorkommt: Tausenderpunkt, Komma, Uhrzeit, Datum, Telefon- und Bestellnummern. */
function numberGlue(c: string): boolean {
  return c === '.' || c === ',' || c === ':' || c === '/' || c === '+' || c === '-';
}

/** Gehört die Ziffernfolge zu etwas anderem als einem Code (Betrag, Uhrzeit, Datum, Telefon-, Bestell-, Kartennummer)? */
function looksLikeOther(text: string, run: DigitRun): boolean {
  const before: string = run.start > 0 ? text.charAt(run.start - 1) : '';
  const after: string = run.end < text.length ? text.charAt(run.end) : '';
  if (before.length > 0 && numberGlue(before) && digitAt(text, run.start - 2)) {
    return true;
  }
  if (after.length > 0 && numberGlue(after) && digitAt(text, run.end + 1)) {
    return true;
  }
  if (before === '+' || before === '€' || before === '$' || before === '£') {
    return true;
  }
  // Ziffern, ein Leerzeichen, dann die Folge: eine in Gruppen geschriebene Telefon- oder Kartennummer.
  if (before === ' ' && digitAt(text, run.start - 2)) {
    return true;
  }
  if (letterAt(text, run.start - 1) || letterAt(text, run.end)) {
    return true;
  }
  // Eine Vierergruppe, auf die gleich die nächste folgt: Kartennummer oder IBAN-Block.
  if (run.digits.length === 4 && after === ' ' && digitAt(text, run.end + 1) && digitAt(text, run.end + 2) &&
    digitAt(text, run.end + 3) && digitAt(text, run.end + 4)) {
    return true;
  }
  let p: number = run.end;
  while (p < text.length && text.charAt(p) === ' ') {
    p++;
  }
  const rest: string = text.substring(p, p + 4).toLowerCase();
  for (const unit of UNITS) {
    if (rest.startsWith(unit)) {
      return true;
    }
  }
  return false;
}

/** Stellen, an denen ein Stichwort beginnt (Anfang) und endet (Ende, ausschließlich). */
class KeyHit {
  readonly start: number;
  readonly end: number;

  constructor(start: number, end: number) {
    this.start = start;
    this.end = end;
  }
}

function keyHits(lower: string): KeyHit[] {
  const hits: KeyHit[] = [];
  for (const key of KEYS_PART) {
    let at: number = lower.indexOf(key);
    while (at >= 0) {
      hits.push(new KeyHit(at, at + key.length));
      at = lower.indexOf(key, at + key.length);
    }
  }
  for (const key of KEYS_WORD) {
    let at: number = lower.indexOf(key);
    while (at >= 0) {
      const end: number = at + key.length;
      if (!letterAt(lower, at - 1) && !letterAt(lower, end)) {
        hits.push(new KeyHit(at, end));
      }
      at = lower.indexOf(key, end);
    }
  }
  return hits;
}

/** Abstand einer Ziffernfolge zum nächsten Stichwort in Zeichen; sehr groß, wenn keines in Reichweite steht. */
function gapTo(run: DigitRun, hits: KeyHit[]): number {
  let best: number = CODE_MAX_TEXT * 10;
  for (const hit of hits) {
    let gap: number = 0;
    if (hit.end <= run.start) {
      gap = run.start - hit.end;
    } else if (hit.start >= run.end) {
      gap = hit.start - run.end;
    }
    if (gap < best) {
      best = gap;
    }
  }
  return best;
}

/**
 * Der Bestätigungscode im Text, nur die Ziffern; leer, wenn der Text keinen enthält. Steht nur der Code da, ist er es.
 * Sonst gilt die Ziffernfolge, die dem nächsten Stichwort am nächsten steht (bei gleichem Abstand die frühere).
 */
export function findCode(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0 || trimmed.length > CODE_MAX_TEXT) {
    return '';
  }
  const pure: string = pureCode(trimmed);
  if (pure.length > 0) {
    return pure;
  }
  const lower: string = trimmed.toLowerCase();
  const hits: KeyHit[] = keyHits(lower);
  if (hits.length === 0) {
    return '';
  }
  let found: string = '';
  let foundGap: number = CODE_MAX_GAP + 1;
  for (const run of digitRuns(trimmed)) {
    if (run.digits.length < CODE_MIN_DIGITS || run.digits.length > CODE_MAX_DIGITS) {
      continue;
    }
    if (looksLikeOther(trimmed, run)) {
      continue;
    }
    const gap: number = gapTo(run, hits);
    if (gap < foundGap) {
      found = run.digits;
      foundGap = gap;
    }
  }
  return found;
}
