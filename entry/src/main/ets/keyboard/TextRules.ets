/** Ziffern: westliche, östlich-arabische (٠–٩) und persische (۰–۹). */
export function isDigitCode(c: number): boolean {
  return (c >= 48 && c <= 57) || (c >= 0x0660 && c <= 0x0669) || (c >= 0x06F0 && c <= 0x06F9);
}

/** Arabische Buchstaben (auch Zusatzbuchstaben wie پ چ گ), Vokalzeichen und der Dehnungsstrich. */
export function isArabicLetterCode(c: number): boolean {
  return (c >= 0x0621 && c <= 0x065F) || c === 0x0670 || c === 0x0671 || (c >= 0x066E && c <= 0x06D3) ||
    (c >= 0x06FA && c <= 0x06FF);
}

/** Buchstaben (inklusive Umlaute, lateinische Akzentbuchstaben und arabische Schrift) und Ziffern. */
export function isWordChar(c: number): boolean {
  if (isDigitCode(c) || isArabicLetterCode(c)) {
    return true;
  }
  if (c >= 65 && c <= 90) {
    return true;
  }
  if (c >= 97 && c <= 122) {
    return true;
  }
  if (c >= 0xC0 && c <= 0x24F) {
    return c !== 0xD7 && c !== 0xF7;
  }
  return false;
}

/** Anfang des Zeichens (Codepoint), das bei „end“ endet: ein Surrogatpaar zählt als ein Zeichen. */
function codePointStart(text: string, end: number): number {
  if (end >= 2) {
    const low: number = text.charCodeAt(end - 1);
    const high: number = text.charCodeAt(end - 2);
    if (low >= 0xDC00 && low <= 0xDFFF && high >= 0xD800 && high <= 0xDBFF) {
      return end - 2;
    }
  }
  return end - 1;
}

function codePointAt(text: string, start: number): number {
  const first: number = text.charCodeAt(start);
  if (first >= 0xD800 && first <= 0xDBFF && start + 1 < text.length) {
    const second: number = text.charCodeAt(start + 1);
    if (second >= 0xDC00 && second <= 0xDFFF) {
      return (first - 0xD800) * 1024 + (second - 0xDC00) + 0x10000;
    }
  }
  return first;
}

const ZERO_WIDTH_JOINER: number = 0x200D;

/** Zeichen, die sich an das Zeichen davor hängen: Variantenselektoren, Hauttöne, Tastenkappe, Tag-Zeichen. */
function isEmojiExtender(cp: number): boolean {
  return cp === 0xFE0F || cp === 0xFE0E || cp === 0x20E3 || cp === ZERO_WIDTH_JOINER ||
    (cp >= 0x1F3FB && cp <= 0x1F3FF) || (cp >= 0xE0020 && cp <= 0xE007F);
}

function isRegionalIndicator(cp: number): boolean {
  return cp >= 0x1F1E6 && cp <= 0x1F1FF;
}

/** Wie viele Länderzeichen liegen hintereinander, das bei „start“ mitgezählt und rückwärts gezählt? */
function regionalRun(text: string, start: number): number {
  let run: number = 1;
  let at: number = start;
  while (at > 0) {
    const previous: number = codePointStart(text, at);
    if (!isRegionalIndicator(codePointAt(text, previous))) {
      break;
    }
    run++;
    at = previous;
  }
  return run;
}

/**
 * Länge (in UTF-16-Einheiten) des letzten Zeichens am Textende, wie der Rückschritt es entfernt: ein einzelnes
 * Zeichen, ein Surrogatpaar oder ein ganzes zusammengesetztes Emoji (mit Hautton, Variantenselektor, Tastenkappe,
 * Tag-Folge, Flagge aus zwei Länderzeichen oder Folge mit Zero-Width-Joiner wie Wissenschaftlerin oder Familie).
 * Bei leerem Text 0.
 */
export function lastClusterLength(text: string): number {
  if (text.length === 0) {
    return 0;
  }
  let start: number = codePointStart(text, text.length);
  while (start > 0) {
    const cp: number = codePointAt(text, start);
    if (isEmojiExtender(cp)) {
      // Hängt sich an das Zeichen davor.
      start = codePointStart(text, start);
      continue;
    }
    if (text.charCodeAt(start - 1) === ZERO_WIDTH_JOINER) {
      // Vom Joiner mit dem Zeichen davor verbunden; liegt der Joiner am Anfang des Ausschnitts, geht er mit weg.
      start = start - 1 > 0 ? codePointStart(text, start - 1) : 0;
      continue;
    }
    if (isRegionalIndicator(cp) && regionalRun(text, start) % 2 === 0) {
      // Zwei Länderzeichen sind eine Flagge.
      start = codePointStart(text, start);
    }
    break;
  }
  return text.length - start;
}

/**
 * Beginnt an der Cursorstelle ein neuer Satz? „complete“ sagt, dass der Ausschnitt den ganzen Text
 * vor dem Cursor enthält; dann zählt auch ein leeres Feld als Satzanfang.
 */
export function startsSentence(tail: string, complete: boolean): boolean {
  let i: number = tail.length - 1;
  let sawSpace: boolean = false;
  let sawNewline: boolean = false;
  while (i >= 0) {
    const c: number = tail.charCodeAt(i);
    if (c === 10) {
      sawNewline = true;
      i--;
    } else if (c === 32 || c === 9 || c === 160) {
      sawSpace = true;
      i--;
    } else {
      break;
    }
  }
  if (i < 0) {
    return complete || sawNewline;
  }
  if (sawNewline) {
    return true;
  }
  if (!sawSpace) {
    return false;
  }
  const last: string = tail.charAt(i);
  return last === '.' || last === '!' || last === '?' || last === '…' || last === '\u061F' || last === '\u06D4';
}

/** Zwei Leerzeichen hintereinander ergeben „. “, wenn vor dem ersten Leerzeichen ein Wort steht. */
export function allowsDoubleSpace(tail: string): boolean {
  const n: number = tail.length;
  if (n < 2) {
    return false;
  }
  if (tail.charCodeAt(n - 1) !== 32) {
    return false;
  }
  return isWordChar(tail.charCodeAt(n - 2));
}

/** Was beim Ersetzen eines Textendes wirklich zu tun ist: drop Einheiten löschen, dann insert einfügen. */
export class ReplacePlan {
  readonly drop: number;
  readonly insert: string;

  constructor(drop: number, insert: string) {
    this.drop = drop;
    this.insert = insert;
  }
}

/** Hängt sich das Zeichen an das davor (Akzent, Variantenselektor, Joiner)? */
function attachesToPrevious(code: number): boolean {
  return (code >= 0x0300 && code <= 0x036F) || (code >= 0x1AB0 && code <= 0x1AFF) || (code >= 0x1DC0 && code <= 0x1DFF) ||
    (code >= 0x20D0 && code <= 0x20FF) || (code >= 0xFE00 && code <= 0xFE0F) || code === ZERO_WIDTH_JOINER;
}

/**
 * Plant das Ersetzen von original durch replacement am Textende. Der gemeinsame Anfang bleibt stehen; so ändert sich im
 * Feld nur, was sich ändern muss. Geschnitten wird nie mitten in einem Zeichen: nicht in einem Surrogatpaar und nicht vor
 * einem Zeichen, das sich an das davor hängt.
 */
export function planReplace(original: string, replacement: string): ReplacePlan {
  const limit: number = Math.min(original.length, replacement.length);
  let keep: number = 0;
  while (keep < limit && original.charCodeAt(keep) === replacement.charCodeAt(keep)) {
    keep++;
  }
  while (keep > 0) {
    const before: number = original.charCodeAt(keep - 1);
    const splitsPair: boolean = before >= 0xD800 && before <= 0xDBFF;
    const bindsOriginal: boolean = keep < original.length && attachesToPrevious(original.charCodeAt(keep));
    const bindsReplacement: boolean = keep < replacement.length && attachesToPrevious(replacement.charCodeAt(keep));
    if (!splitsPair && !bindsOriginal && !bindsReplacement && before !== ZERO_WIDTH_JOINER) {
      break;
    }
    keep--;
  }
  return new ReplacePlan(original.length - keep, replacement.substring(keep));
}
