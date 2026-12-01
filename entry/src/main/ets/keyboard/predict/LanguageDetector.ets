import { isDigitCode, isWordChar } from '../TextRules';
import { Dictionary, IndexRange } from './Dictionary';
import { variantRange } from './Variants';
import { keyOf } from './WordContext';

/** So viele der letzten ganzen Wörter gehen in die Erkennung ein. */
const MAX_WORDS: number = 8;
/** Jedes ältere Wort zählt um diesen Faktor weniger als das Wort danach. */
const DECAY: number = 0.75;
/**
 * Um so viel muss die andere Sprache vorn liegen, bevor die Vorschläge ihr folgen. Ein einziges deutliches Wort
 * (Gewicht 1) genügt nicht, zwei aufeinanderfolgende schon.
 */
export const SWITCH_MARGIN: number = 1.2;
/** Bei diesem Häufigkeitsverhältnis (in Zehnerpotenzen) zählt ein Wort, das in beiden Wörterbüchern steht, voll. */
const FULL_DECADES: number = 2;
/** Kürzere Überschneidungen zwischen dem Text beim Sprachwechsel und dem heutigen Textende gelten als Zufall. */
const MIN_OVERLAP: number = 6;

/** Die Summen der Wörter je Sprache (größer heißt: mehr Hinweise für diese Sprache). */
export class LanguageScores {
  readonly de: number;
  readonly en: number;

  constructor(de: number, en: number) {
    this.de = de;
    this.en = en;
  }
}

/** Die erkannte Sprache und wie weit sie vorn liegt (0: kein Hinweis; je größer, desto sicherer). */
export class LanguageGuess {
  readonly language: string;
  readonly lead: number;

  constructor(language: string, lead: number) {
    this.language = language;
    this.lead = lead;
  }
}

/** Der Text, der nach dem Sprachwechsel entstanden ist, und ob er mitten in einem Wort beginnt. */
class FreshText {
  readonly text: string;
  readonly midWord: boolean;

  constructor(text: string, midWord: boolean) {
    this.text = text;
    this.midWord = midWord;
  }
}

function hasUmlaut(key: string): boolean {
  return key.includes('ä') || key.includes('ö') || key.includes('ü') || key.includes('ß');
}

/** Englische Verkürzungen (don't, we're, I'll, they've, I'm); 's und 'd kommen auch im Deutschen vor und zählen nicht. */
function isEnglishContraction(key: string): boolean {
  return key.endsWith('n\'t') || key.endsWith('\'re') || key.endsWith('\'ll') || key.endsWith('\'ve') ||
    key.endsWith('\'m');
}

/** Wahrscheinlichkeit eines Schlüssels im Wörterbuch (alle Schreibweisen zusammen); 0, wenn er fehlt. */
function probabilityOf(dict: Dictionary, key: string): number {
  const range: IndexRange = variantRange(dict, key);
  let sum: number = 0;
  for (let i: number = range.lo; i < range.hi; i++) {
    sum += dict.probability(i);
  }
  return sum;
}

/** Schlüssel mit Ziffer zählen nicht. */
function hasDigit(word: string): boolean {
  for (let i: number = 0; i < word.length; i++) {
    if (isDigitCode(word.charCodeAt(i))) {
      return true;
    }
  }
  return false;
}

/**
 * Die ganzen Wörter eines Textendes, ältestes zuerst. Das Wort, das gerade getippt wird (Text endet auf einen
 * Buchstaben), gehört nicht dazu; ebenso nicht das erste Wort, wenn der Text mitten in einem Wort beginnt.
 */
function completeWords(text: string, midWord: boolean): string[] {
  const words: string[] = [];
  const n: number = text.length;
  let start: number = -1;
  let first: boolean = true;
  for (let i: number = 0; i < n; i++) {
    const c: number = text.charCodeAt(i);
    const apostrophe: boolean = (c === 39 || c === 0x2019) && start >= 0 && i + 1 < n &&
      isWordChar(text.charCodeAt(i + 1));
    if (isWordChar(c) || apostrophe) {
      if (start < 0) {
        start = i;
      }
      continue;
    }
    if (start >= 0) {
      const word: string = text.substring(start, i);
      const cut: boolean = first && start === 0 && midWord;
      first = false;
      if (!cut && !hasDigit(word)) {
        words.push(word);
      }
      start = -1;
    }
  }
  return words;
}

/**
 * Wie deutlich ein Wort für eine Sprache spricht: +1 ganz deutsch, -1 ganz englisch, 0 unklar. Steht es nur in einem
 * Wörterbuch, zählt es voll; steht es in beiden, entscheidet das Verhältnis der Häufigkeiten. Umlaute und ß sprechen für
 * Deutsch, das große einzelne „I“ und englische Verkürzungen für Englisch.
 */
function weightOf(word: string, de: Dictionary, en: Dictionary): number {
  const key: string = keyOf(word);
  if (key.length === 1) {
    return word === 'I' ? -1 : 0;
  }
  if (hasUmlaut(key)) {
    return 1;
  }
  if (isEnglishContraction(key)) {
    return -1;
  }
  const pd: number = probabilityOf(de, key);
  const pe: number = probabilityOf(en, key);
  if (pd <= 0 && pe <= 0) {
    return 0;
  }
  if (pe <= 0) {
    return 1;
  }
  if (pd <= 0) {
    return -1;
  }
  const decades: number = Math.log(pd / pe) / Math.LN10;
  return Math.max(-1, Math.min(1, decades / FULL_DECADES));
}

/**
 * Einfache Erkennung der Sprache, in der gerade geschrieben wird: Sie sieht sich die letzten ganzen Wörter vor dem
 * Cursor an (neuere zählen mehr) und fragt beide Wörterbücher. Die Sprache der Tastatur ist der Normalfall; die
 * andere Sprache übernimmt erst, wenn sie um SWITCH_MARGIN vorn liegt. Wechselt der Nutzer selbst die Sprache der
 * Tastatur, zählt nur noch der Text, der danach entsteht (restart), damit die gerade geschriebenen Wörter der alten
 * Sprache die neue nicht sofort überstimmen.
 *
 * Die Erkennung liest nur das mitgeführte Textende und merkt sich davon nichts außer dem Stand beim Sprachwechsel; sie
 * schreibt nichts weg.
 */
export class LanguageDetector {
  private anchor: string = '';

  /** Der Nutzer hat die Sprache gewechselt: Wörter bis zu diesem Textende zählen nicht mehr. */
  restart(tail: string): void {
    this.anchor = tail;
  }

  /** Ein neues Feld beginnt: nichts gilt mehr als gemerkt. */
  clear(): void {
    this.anchor = '';
  }

  /**
   * Die Sprache der letzten Wörter ('de' oder 'en'); ohne deutliche Hinweise die der Tastatur. Der Vorsprung sagt, wie
   * eindeutig die Wörter für diese Sprache sprechen (negativ wird er nie, er beginnt bei 0).
   */
  detect(tail: string, complete: boolean, layout: string, de: Dictionary, en: Dictionary): LanguageGuess {
    const fresh: FreshText = this.freshText(tail, complete);
    const scores: LanguageScores = LanguageDetector.score(fresh.text, fresh.midWord, de, en);
    const own: number = layout === 'en' ? scores.en : scores.de;
    const other: number = layout === 'en' ? scores.de : scores.en;
    const home: string = layout === 'en' ? 'en' : 'de';
    if (other - own > SWITCH_MARGIN) {
      return new LanguageGuess(home === 'en' ? 'de' : 'en', other - own);
    }
    return new LanguageGuess(home, Math.max(0, own - other));
  }

  /** Die Summen der letzten Wörter eines Textes je Sprache (für Tests und die Entwickleranzeige). */
  static score(text: string, midWord: boolean, de: Dictionary, en: Dictionary): LanguageScores {
    const words: string[] = completeWords(text, midWord);
    let germanSum: number = 0;
    let englishSum: number = 0;
    let factor: number = 1;
    const oldest: number = Math.max(0, words.length - MAX_WORDS);
    for (let i: number = words.length - 1; i >= oldest; i--) {
      const weight: number = weightOf(words[i], de, en);
      if (weight > 0) {
        germanSum += weight * factor;
      } else if (weight < 0) {
        englishSum -= weight * factor;
      }
      factor *= DECAY;
    }
    return new LanguageScores(germanSum, englishSum);
  }

  /**
   * Der Teil des Textendes, der nach dem Sprachwechsel entstanden ist. Das mitgeführte Textende ist begrenzt und wird
   * vorn gekürzt; dann steht der gemerkte Text nur noch zum Teil darin, und die Überschneidung zeigt, wo das Neue beginnt.
   */
  private freshText(tail: string, complete: boolean): FreshText {
    const anchor: string = this.anchor;
    if (anchor.length === 0) {
      return new FreshText(tail, !complete);
    }
    if (tail.startsWith(anchor)) {
      return new FreshText(tail.substring(anchor.length), isWordChar(anchor.charCodeAt(anchor.length - 1)));
    }
    if (anchor.startsWith(tail)) {
      return new FreshText('', false);
    }
    const most: number = Math.min(anchor.length, tail.length);
    for (let k: number = most; k >= MIN_OVERLAP; k--) {
      if (tail.startsWith(anchor.substring(anchor.length - k))) {
        return new FreshText(tail.substring(k), isWordChar(tail.charCodeAt(k - 1)));
      }
    }
    // Der Text hat sich von außen geändert: Der gemerkte Stand sagt nichts mehr.
    this.anchor = '';
    return new FreshText(tail, !complete);
  }
}
