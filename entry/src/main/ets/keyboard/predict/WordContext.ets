import { isDigitCode, isWordChar, startsSentence } from '../TextRules';

/** Schlüssel des Satzanfangs in den Wortpaaren (Wörterbuch und persönliches Wörterbuch). */
export const SENTENCE_KEY: string = '^';

/** Was vor dem aktuellen Wort steht. */
export enum ContextKind {
  /** Kein brauchbarer Vorgänger (Satzzeichen, Zahl oder abgeschnitten). */
  NONE = 0,
  /** Ein Wort, nur durch Leerzeichen getrennt. */
  WORD = 1,
  /** Satzanfang oder leeres Feld. */
  SENTENCE_START = 2
}

/** Wie das angefangene Wort geschrieben ist. */
export enum CaseStyle {
  NORMAL = 0,
  /** Erster Buchstabe groß. */
  INITIAL = 1,
  /** Alles groß (mindestens zwei Buchstaben). */
  ALL_CAPS = 2
}

function isApostrophe(c: number): boolean {
  return c === 39 || c === 0x2019;
}

function isSpace(c: number): boolean {
  return c === 32 || c === 9 || c === 10 || c === 160;
}

/** Davor darf ein Wort noch eigenständig beginnen: öffnende Klammern und Anführungszeichen. */
export const OPENING_CHARS: string = '([{"\'\u201E\u201C\u201D\u00BB\u00AB\u201A\u2018';

function isLetter(c: number): boolean {
  return isWordChar(c) && !isDigitCode(c);
}

/** Beginnt das Wort bei from eigenständig (Textanfang, nach Leerzeichen, Klammer oder Anführungszeichen)? */
function standsAlone(text: string, from: number): boolean {
  if (from === 0) {
    return true;
  }
  return isSpace(text.charCodeAt(from - 1)) || OPENING_CHARS.includes(text.charAt(from - 1));
}

function isUpperLetter(text: string): boolean {
  return text.toLowerCase() !== text;
}

/** Linke Grenze eines Wortes, das bei end aufhört; Apostroph zählt nur zwischen Buchstaben und Ziffern. */
function wordStart(text: string, end: number): number {
  let start: number = end;
  while (start > 0) {
    const c: number = text.charCodeAt(start - 1);
    if (isWordChar(c)) {
      start--;
    } else if (isApostrophe(c) && start >= 2 && isWordChar(text.charCodeAt(start - 2))) {
      start--;
    } else {
      break;
    }
  }
  return start;
}

function hasDigit(text: string): boolean {
  for (let i: number = 0; i < text.length; i++) {
    if (isDigitCode(text.charCodeAt(i))) {
      return true;
    }
  }
  return false;
}

/** Schlüssel zum Nachschlagen: klein geschrieben, typografischer Apostroph durch den geraden ersetzt. */
export function keyOf(word: string): string {
  return word.split('\u2019').join('\'').toLowerCase();
}

/**
 * Das Wort vor dem Cursor und sein Umfeld, aus dem mitgeführten Textende. Entscheidet auch, ob an dieser
 * Stelle überhaupt vorhergesagt wird: nicht in Zahlen und nicht direkt nach einem Satzzeichen.
 */
export class WordContext {
  /** An dieser Stelle wird vorhergesagt. */
  readonly active: boolean;
  /** Das angefangene Wort (leer: nächstes Wort vorhersagen). */
  readonly prefix: string;
  /** Schlüssel des Vorgängerwortes (nur bei kind WORD). */
  readonly prev: string;
  /** Schlüssel des Wortes vor dem Vorgänger, SENTENCE_KEY wenn der Vorgänger das erste Wort des Satzes ist; sonst leer. */
  readonly prev2: string;
  readonly kind: ContextKind;
  readonly style: CaseStyle;
  /** Vorschläge beginnen mit einem Großbuchstaben. */
  readonly capitalize: boolean;

  private constructor(active: boolean, prefix: string, prev: string, prev2: string, kind: ContextKind,
    style: CaseStyle, capitalize: boolean) {
    this.active = active;
    this.prefix = prefix;
    this.prev = prev;
    this.prev2 = prev2;
    this.kind = kind;
    this.style = style;
    this.capitalize = capitalize;
  }

  get prefixKey(): string {
    return keyOf(this.prefix);
  }

  /** Schlüssel des Vorgängers für die Wortpaare: das Vorgängerwort, SENTENCE_KEY am Satzanfang, sonst leer. */
  get prevKey(): string {
    if (this.kind === ContextKind.WORD) {
      return this.prev;
    }
    return this.kind === ContextKind.SENTENCE_START ? SENTENCE_KEY : '';
  }

  static parse(tail: string, complete: boolean): WordContext {
    const n: number = tail.length;
    const start: number = wordStart(tail, n);
    const prefix: string = tail.substring(start);
    if (hasDigit(prefix)) {
      return WordContext.inactive();
    }
    if (prefix.length === 0) {
      const afterSpace: boolean = n > 0 && isSpace(tail.charCodeAt(n - 1));
      const emptyField: boolean = n === 0 && complete;
      if (!afterSpace && !emptyField) {
        return WordContext.inactive();
      }
    }

    // Was kommt vor dem Wort?
    const head: string = tail.substring(0, start);
    let kind: ContextKind = ContextKind.NONE;
    let prev: string = '';
    let prev2: string = '';
    if (startsSentence(head, complete)) {
      kind = ContextKind.SENTENCE_START;
    } else {
      let end: number = head.length;
      while (end > 0 && isSpace(head.charCodeAt(end - 1))) {
        end--;
      }
      if (end > 0 && end < head.length) {
        const from: number = wordStart(head, end);
        const word: string = head.substring(from, end);
        const lastIsLetter: boolean = isLetter(head.charCodeAt(end - 1));
        if (lastIsLetter && !hasDigit(word) && (from > 0 || complete) && standsAlone(head, from)) {
          kind = ContextKind.WORD;
          prev = keyOf(word);
          prev2 = WordContext.wordBefore(head, from, complete);
        }
      }
    }

    // Schreibweise des angefangenen Wortes
    let style: CaseStyle = CaseStyle.NORMAL;
    if (prefix.length > 0) {
      let letters: number = 0;
      let upper: number = 0;
      for (let i: number = 0; i < prefix.length; i++) {
        const ch: string = prefix.charAt(i);
        if (isLetter(prefix.charCodeAt(i))) {
          letters++;
          if (isUpperLetter(ch)) {
            upper++;
          }
        }
      }
      if (letters >= 2 && upper === letters) {
        style = CaseStyle.ALL_CAPS;
      } else if (isUpperLetter(prefix.charAt(0))) {
        style = CaseStyle.INITIAL;
      }
    }
    const capitalize: boolean = prefix.length > 0 ? style === CaseStyle.INITIAL : kind === ContextKind.SENTENCE_START;
    return new WordContext(true, prefix, prev, prev2, kind, style, capitalize);
  }

  /**
   * Das Wort vor dem Wort, das bei from beginnt: sein Schlüssel, SENTENCE_KEY, wenn bei from ein Satz beginnt
   * (das Wort bei from ist das erste des Satzes), sonst leer (Satzzeichen oder Zahl dazwischen).
   */
  private static wordBefore(head: string, from: number, complete: boolean): string {
    let end: number = from;
    while (end > 0 && isSpace(head.charCodeAt(end - 1))) {
      end--;
    }
    if (end > 0 && end < from && isLetter(head.charCodeAt(end - 1))) {
      const start: number = wordStart(head, end);
      const word: string = head.substring(start, end);
      if (!hasDigit(word) && (start > 0 || complete) && standsAlone(head, start)) {
        return keyOf(word);
      }
      return '';
    }
    return startsSentence(head.substring(0, from), complete) ? SENTENCE_KEY : '';
  }

  private static inactive(): WordContext {
    return new WordContext(false, '', '', '', ContextKind.NONE, CaseStyle.NORMAL, false);
  }
}
