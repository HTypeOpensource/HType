import { EditorProfile, LetterVariant, PadKind } from '../EditorProfile';
import {
  ARABIC_NUMBERS_LABEL, ARABIC_ROW_1, ARABIC_ROW_2, ARABIC_ROW_3, arabicPopup, HARAKAT, HARAKAT_KEY_LABEL, harakaLabel,
  indicDigitOf, translitPopup
} from '../lang/Arabic';
import {
  GermanLayout, isArabicScript, LANG_AR, LANG_AR_TR, languageLabelOf, languageTag, usesGermanKeys
} from '../lang/Languages';
import { KeyKind, KeyModel, KeyStyle } from './KeyModel';

export enum Layer {
  LETTERS = 0,
  SYMBOLS_1 = 1,
  SYMBOLS_2 = 2
}

/** Eine Reihe. „indent“ ist der Einzug links in Tasteneinheiten (eine Taste = 1). */
export class KeyRow {
  readonly keys: KeyModel[];
  readonly indent: number;

  constructor(keys: KeyModel[], indent: number) {
    this.keys = keys;
    this.indent = indent;
  }
}

export class KeyboardLayout {
  readonly id: string;
  readonly rows: KeyRow[];
  /** Breite jeder Reihe in Tasteneinheiten: 10 auf dem Handy, 12 oder 14 im Tablet-Layout. */
  readonly units: number;

  constructor(id: string, rows: KeyRow[], units: number = 10) {
    this.id = id;
    this.rows = rows;
    this.units = units;
  }
}

export function languageName(language: string): string {
  return languageLabelOf(language);
}

const DIGITS: string = '1234567890';
const COMMA_POPUP: string[] = ['!', '?', ';', ':', '-', '(', ')'];
const ARABIC_COMMA_POPUP: string[] = [',', '؛', '؟', '!', ':', '-', '(', ')'];
const ARABIC_COMMA: string = '،';
const DOT_POPUP: string[] = ['…', '!', '?', ':', ';', '-'];
const ARABIC_DOT_POPUP: string[] = ['…', '؟', '!', ':', '؛', '-'];
const DOMAIN_POPUP: string[] = ['.de', '.org', '.net', '.eu', '.at', '.ch'];

/** Baut eine Reihe Taste für Taste und vergibt eindeutige Kennungen. */
class RowBuilder {
  private readonly layoutId: string;
  private readonly rowIndex: number;
  private readonly keys: KeyModel[] = [];
  private indentUnits: number = 0;

  constructor(layoutId: string, rowIndex: number) {
    this.layoutId = layoutId;
    this.rowIndex = rowIndex;
  }

  indent(units: number): RowBuilder {
    this.indentUnits = units;
    return this;
  }

  /** Zeichen-Taste; die Ausgabe ist die Beschriftung. */
  ch(label: string, popup: string[], weight: number, small: boolean): RowBuilder {
    const key: KeyModel = new KeyModel(this.nextId(), KeyKind.CHAR, KeyStyle.LETTER, label, label, weight);
    key.popup = popup;
    key.smallLabel = small;
    this.keys.push(key);
    return this;
  }

  /** Zweitzeichen der zuletzt angelegten Taste (Tablet-Layout): Ein Wisch nach unten schreibt es. */
  hint(text: string): RowBuilder {
    if (text.length > 0 && this.keys.length > 0) {
      this.keys[this.keys.length - 1].hint = text;
    }
    return this;
  }

  /** Zeichen-Taste, deren Beschriftung von der Ausgabe abweicht (Harakat auf einem Tatweel). */
  chOut(label: string, output: string, popup: string[], weight: number, small: boolean): RowBuilder {
    const key: KeyModel = new KeyModel(this.nextId(), KeyKind.CHAR, KeyStyle.LETTER, label, output, weight);
    key.popup = popup;
    key.smallLabel = small;
    this.keys.push(key);
    return this;
  }

  /** Komma-Taste, deren langer Druck die Emoji-Ebene öffnet; die Alternativen bleiben für den Fall, dass sie nicht verfügbar ist. */
  emojiComma(comma: string, popup: string[]): RowBuilder {
    const key: KeyModel = new KeyModel(this.nextId(), KeyKind.CHAR, KeyStyle.LETTER, comma, comma, 1);
    key.popup = popup;
    key.opensEmoji = true;
    this.keys.push(key);
    return this;
  }

  /** Lässt rechts neben der zuletzt angelegten Taste Platz (Teil 70); sie bleibt gleich breit, ihre Trefferzelle wächst. */
  gap(units: number): RowBuilder {
    if (units > 0 && this.keys.length > 0) {
      this.keys[this.keys.length - 1].trailingGap = units;
    }
    return this;
  }

  fn(kind: KeyKind, style: KeyStyle, label: string, weight: number): RowBuilder {
    const key: KeyModel = new KeyModel(this.nextId(), kind, style, label, '', weight);
    key.smallLabel = true;
    this.keys.push(key);
    return this;
  }

  build(): KeyRow {
    return new KeyRow(this.keys, this.indentUnits);
  }

  private nextId(): string {
    return `${this.layoutId}#${this.rowIndex}#${this.keys.length}`;
  }
}

function letterPopup(letter: string, language: string, extended: boolean): string[] {
  if (language === LANG_AR_TR) {
    return translitPopup(letter);
  }
  const de: boolean = language !== 'en';
  switch (letter) {
    case 'a':
      if (extended) {
        return ['à', 'á', 'â', 'ã', 'å', 'æ'];
      }
      return de ? ['ä', 'à', 'á', 'â', 'ã', 'å', 'æ'] : ['à', 'á', 'â', 'ä', 'ã', 'å', 'æ'];
    case 'e':
      return ['é', 'è', 'ê', 'ë', 'ē', 'ė', 'ę'];
    case 'i':
      return ['í', 'ì', 'î', 'ï', 'ī', 'į'];
    case 'o':
      if (extended) {
        return ['ó', 'ò', 'ô', 'õ', 'ø', 'œ'];
      }
      return de ? ['ö', 'ó', 'ò', 'ô', 'õ', 'ø', 'œ'] : ['ó', 'ò', 'ô', 'ö', 'õ', 'ø', 'œ'];
    case 'u':
      if (extended) {
        return ['ú', 'ù', 'û', 'ū'];
      }
      return de ? ['ü', 'ú', 'ù', 'û', 'ū'] : ['ú', 'ù', 'û', 'ü', 'ū'];
    case 's':
      return extended ? ['ś', 'š'] : ['ß', 'ś', 'š'];
    case 'c':
      return ['ç', 'ć', 'č'];
    case 'n':
      return ['ñ', 'ń'];
    case 'y':
      return ['ý', 'ÿ'];
    case 'z':
      return ['ž', 'ź', 'ż'];
    case 'l':
      return ['ł'];
    case 'ä':
      return ['à', 'á', 'â', 'ã', 'å', 'æ'];
    case 'ö':
      return ['ó', 'ò', 'ô', 'õ', 'ø', 'œ'];
    case 'ü':
      return ['ú', 'ù', 'û', 'ū'];
    default:
      return [];
  }
}

/** Alternativen einer Buchstabentaste; in der obersten Reihe ohne Zahlenreihe kommt die Ziffer ans Ende. */
function popupFor(letter: string, language: string, digit: string, extended: boolean): string[] {
  const list: string[] = letterPopup(letter, language, extended);
  if (digit.length > 0) {
    list.push(digit);
  }
  return list;
}

/** Alternativen einer Ziffertaste: die Null kennt das Gradzeichen, im Arabischen kommt die östlich-arabische Ziffer dazu. */
function digitPopup(digit: string, language: string): string[] {
  const list: string[] = [];
  if (isArabicScript(language)) {
    list.push(indicDigitOf(digit));
  }
  if (digit === '0') {
    list.push('°');
  }
  return list;
}

function digitRow(layoutId: string, rowIndex: number, language: string): KeyRow {
  const digits: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < DIGITS.length; i++) {
    const digit: string = DIGITS.charAt(i);
    digits.ch(digit, digitPopup(digit, language), 1, false);
  }
  return digits.build();
}

/** Lücke vor und Breite der Löschtaste der arabischen Tastatur im Handy-Layout, in Breiten einer Buchstabentaste. */
const ARABIC_DELETE_GAP: number = 0.625;
const ARABIC_DELETE_WIDTH: number = 1.375;

/** Arabische Tastatur (Handy, Teil 70 nach der iPhone-Tastatur): elf Tasten oben und in der Mitte, unten neun Buchstaben, eine Lücke und die Löschtaste. */
function arabicLetterRows(layoutId: string, numberRow: boolean): KeyRow[] {
  const rows: KeyRow[] = [];
  let rowIndex: number = 0;
  if (numberRow) {
    rows.push(digitRow(layoutId, rowIndex, LANG_AR));
    rowIndex++;
  }
  const wide: number = 10 / 11;
  const top: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < ARABIC_ROW_1.length; i++) {
    const letter: string = ARABIC_ROW_1.charAt(i);
    const list: string[] = arabicPopup(letter);
    if (!numberRow && i < DIGITS.length) {
      list.push(indicDigitOf(DIGITS.charAt(i)));
      list.push(DIGITS.charAt(i));
    }
    top.ch(letter, list, wide, false);
  }
  rows.push(top.build());
  rowIndex++;

  const middle: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < ARABIC_ROW_2.length; i++) {
    const letter: string = ARABIC_ROW_2.charAt(i);
    middle.ch(letter, arabicPopup(letter), wide, false);
  }
  rows.push(middle.build());
  rowIndex++;

  // Teil 70, nach der iPhone-Tastatur: neun Buchstaben so breit wie die der Reihen darüber, dann eine Lücke und die Löschtaste
  // (elf Einheiten, mit 9 + 0,625 + 1,375 = 11 wie die Reihen darüber).
  const bottom: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < ARABIC_ROW_3.length; i++) {
    const letter: string = ARABIC_ROW_3.charAt(i);
    bottom.ch(letter, arabicPopup(letter), wide, false);
  }
  bottom.gap(ARABIC_DELETE_GAP * wide);
  bottom.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', ARABIC_DELETE_WIDTH * wide);
  rows.push(bottom.build());
  return rows;
}

/**
 * Untere Reihe der arabischen Buchstabenebene auf dem Handy (Teil 70, nach der iPhone-Tastatur): die Taste für die Zahlen (١٢٣),
 * Emoji, die Leertaste, die Harakat-Taste (Fathatan über einem gepunkteten Kreis) und die Eingabetaste. Komma und Punkt stehen
 * dort nicht mehr; sie liegen wie sonst auf der Zahlenebene. Nur für normale Textfelder, in Adress- und Passwortfeldern gilt
 * die Reihe von „spaceRow“.
 */
function arabicSpaceRow(layoutId: string, rowIndex: number, language: string): KeyRow {
  const wide: number = 10 / 11;
  const b: RowBuilder = new RowBuilder(layoutId, rowIndex);
  b.fn(KeyKind.SYMBOLS, KeyStyle.FUNCTION, ARABIC_NUMBERS_LABEL, 1.35 * wide);
  b.fn(KeyKind.EMOJI, KeyStyle.FUNCTION, '', 1.35 * wide);
  b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), 4.05 * wide);
  b.fn(KeyKind.SYMBOLS2, KeyStyle.FUNCTION, HARAKAT_KEY_LABEL, 1.35 * wide);
  b.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 2.9 * wide);
  return b.build();
}

/**
 * Buchstabenreihen der deutschen Tasten (Deutsch und Umschrift) und der englischen. Die erweiterte deutsche Belegung legt
 * Ü auf die obere, Ö und Ä auf die mittlere Reihe und ß neben das M, wie bei einer deutschen Tastatur am Computer; die
 * Reihen haben dann elf Tasten und sind schmaler.
 */
function letterRows(layoutId: string, language: string, numberRow: boolean, germanLayout: GermanLayout): KeyRow[] {
  if (language === LANG_AR) {
    return arabicLetterRows(layoutId, numberRow);
  }
  const german: boolean = usesGermanKeys(language);
  const extended: boolean = german && germanLayout === GermanLayout.EXTENDED;
  const top: string = (german ? 'qwertzuiop' : 'qwertyuiop') + (extended ? 'ü' : '');
  const middle: string = 'asdfghjkl' + (extended ? 'öä' : '');
  const bottom: string = (german ? 'yxcvbnm' : 'zxcvbnm') + (extended ? 'ß' : '');
  const wide: number = extended ? 10 / 11 : 1;
  const edge: number = extended ? 1.3 : 1.5;
  const bottomWidth: number = extended ? (10 - 2 * edge) / bottom.length : 1;
  const rows: KeyRow[] = [];
  let rowIndex: number = 0;

  if (numberRow) {
    rows.push(digitRow(layoutId, rowIndex, language));
    rowIndex++;
  }

  const topRow: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < top.length; i++) {
    const letter: string = top.charAt(i);
    topRow.ch(letter, popupFor(letter, language, numberRow ? '' : DIGITS.charAt(i), extended), wide, false);
  }
  rows.push(topRow.build());
  rowIndex++;

  const middleRow: RowBuilder = new RowBuilder(layoutId, rowIndex).indent(extended ? 0 : 0.5);
  for (let i = 0; i < middle.length; i++) {
    const letter: string = middle.charAt(i);
    middleRow.ch(letter, popupFor(letter, language, '', extended), wide, false);
  }
  rows.push(middleRow.build());
  rowIndex++;

  const bottomRow: RowBuilder = new RowBuilder(layoutId, rowIndex);
  bottomRow.fn(KeyKind.SHIFT, KeyStyle.FUNCTION, '', edge);
  for (let i = 0; i < bottom.length; i++) {
    const letter: string = bottom.charAt(i);
    bottomRow.ch(letter, popupFor(letter, language, '', extended), bottomWidth, false);
  }
  bottomRow.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', edge);
  rows.push(bottomRow.build());
  return rows;
}

/**
 * Untere Reihe mit Umschalter, Leertaste und Enter; die Mitte hängt vom Feldtyp ab. Es gibt weder Globus- noch
 * Emoji-Taste: Die Sprache wechselt ein langer Druck auf die Leertaste, die Emoji-Ebene öffnet ein langer Druck auf das
 * Komma (in normalen Textfeldern), und die Leertaste bekommt den frei gewordenen Platz. Die Breite der Reihe bleibt 10.
 */
function spaceRow(layoutId: string, rowIndex: number, language: string, variant: LetterVariant,
  firstKind: KeyKind, firstLabel: string, emoji: boolean): KeyRow {
  const b: RowBuilder = new RowBuilder(layoutId, rowIndex);
  const arabic: boolean = isArabicScript(language);
  const comma: string = arabic ? ARABIC_COMMA : ',';
  const commaPopup: string[] = arabic ? ARABIC_COMMA_POPUP : COMMA_POPUP;
  const dotPopup: string[] = arabic ? ARABIC_DOT_POPUP : DOT_POPUP;
  b.fn(firstKind, KeyStyle.FUNCTION, firstLabel, 1.5);
  if (emoji) {
    b.emojiComma(comma, commaPopup);
    b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), 5);
    b.ch('.', dotPopup, 1, false);
    b.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 1.5);
  } else if (variant === LetterVariant.EMAIL) {
    b.ch('@', ['_', '-'], 1, false);
    b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), 4.5);
    b.ch('.', DOMAIN_POPUP, 1, false);
    b.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 2);
  } else if (variant === LetterVariant.URL) {
    b.ch('/', ['\\'], 1, false);
    b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), 3.5);
    b.ch('.', DOMAIN_POPUP, 1, false);
    b.ch('.com', DOMAIN_POPUP, 1.5, true);
    b.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 1.5);
  } else {
    b.ch(comma, commaPopup, 1, false);
    b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), 5);
    b.ch('.', dotPopup, 1, false);
    b.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 1.5);
  }
  return b.build();
}

/** Reihenbreite des Tablet-Layouts (Teil 44): zwölf Tasteneinheiten, mit Ü, Ö, Ä auf eigenen Tasten vierzehn. */
const TABLET_UNITS: number = 12;
const TABLET_UNITS_EXTENDED: number = 14;
/**
 * Zweitzeichen der Tasten im Tablet-Layout (Teil 59, nach der iPad-Tastatur): Sie stehen klein über dem Buchstaben, und ein
 * Wisch nach unten schreibt sie. Die Reihen gelten von links nach rechts, unabhängig von der Belegung (QWERTZ oder QWERTY).
 */
const HINTS_TOP: string = '1234567890';
const HINTS_MIDDLE: string = '@#€&*()\'"';
const HINTS_BOTTOM: string = '%-+=/;:';
const HINT_COMMA: string = '!';
const HINT_DOT: string = '?';
/** Anteil der Restbreite der mittleren Reihe, den die Feststelltaste links bekommt (der Rest geht an die Eingabetaste). */
const TABLET_CAPS_SHARE: number = 0.48;
/** Anteil der Restbreite der unteren Buchstabenreihe, den die linke Umschalttaste bekommt (die rechte ist schmaler). */
const TABLET_SHIFT_SHARE: number = 0.63;
const TABLET_DOMAIN_KEY: number = 1.5;

/** Breiten der Tasten in der unteren Reihe des Tablet-Layouts, in Tasteneinheiten der jeweiligen Ebene. */
class BottomWidths {
  /** Ebenentaste links (Zahlen, Buchstaben, Symbole), ganz links in der Reihe. */
  readonly switchLeft: number;
  /** Emoji-Taste (in Adress- und Webfeldern „@“ oder „/“), rechts neben der Ebenentaste. */
  readonly extra: number;
  readonly language: number;
  readonly switchRight: number;
  readonly hide: number;

  constructor(switchLeft: number, extra: number, language: number, switchRight: number, hide: number) {
    this.switchLeft = switchLeft;
    this.extra = extra;
    this.language = language;
    this.switchRight = switchRight;
    this.hide = hide;
  }
}

/** Untere Reihe der Buchstaben- und der zweiten Symbolebene (zwölf oder vierzehn Einheiten). */
const BOTTOM_LETTERS: BottomWidths = new BottomWidths(1.2, 1, 1, 1.3, 1.3);
/** Untere Reihe der Zahlenansicht (Teil 69, nach dem iPad-Foto): fast gleich breite Tasten links, die Leertaste füllt den Rest. */
const BOTTOM_NUMBERS: BottomWidths = new BottomWidths(1.1, 1.1, 1.1, 1.5, 1.5);

/**
 * Zahlenansicht des Tablet-Layouts (Teil 69, nach dem iPad-Foto): Ihre Tasten sind schmaler als in der Buchstabenebene, jede
 * Reihe misst 13,6 Tasteneinheiten. Reihe 1: Tab, zehn Ziffern, „+“, Löschtaste; Reihe 2: Rückgängig, elf Zeichen,
 * Eingabetaste; Reihe 3: Wechsel zur zweiten Symbolebene, zehn Zeichen, Wechsel; unten die Leertastenreihe.
 */
const TABLET_NUMBER_UNITS: number = 13.6;
const TABLET_NUMBER_TAB: number = 1;
const TABLET_NUMBER_DELETE: number = 1.6;
const TABLET_NUMBER_UNDO: number = 1.25;
const TABLET_NUMBER_ENTER: number = 1.35;
const TABLET_NUMBER_PAGE_LEFT: number = 1.7;
const TABLET_NUMBER_PAGE_RIGHT: number = 1.9;
/** Zeichen der zweiten Reihe der Zahlenansicht und ihre Zweitzeichen (Wisch nach unten), von links nach rechts. */
const NUMBER_SECOND_KEYS: string[] = ['"', '§', '€', '%', '&', '/', '(', ')', '=', '\'', '#'];
const NUMBER_SECOND_HINTS: string[] = ['$', '£', '¥', '¿', '–', '\\', '[', ']', '{', '}', '|'];
/** Zeichen links von Komma und Punkt in der dritten Reihe der Zahlenansicht und ihre Zweitzeichen. */
const NUMBER_THIRD_KEYS: string[] = ['—', '`', '´', '…', '@', ';', ':'];
const NUMBER_THIRD_HINTS: string[] = ['¡', '<', '>', '≠', '•', '^', '~'];

/** Reihenbreite der Buchstabenebene im Tablet-Layout: vierzehn nur bei den deutschen Tasten mit „QWERTZ erweitert“. */
export function tabletUnitsOf(language: string, germanLayout: GermanLayout): number {
  return usesGermanKeys(language) && germanLayout === GermanLayout.EXTENDED ? TABLET_UNITS_EXTENDED : TABLET_UNITS;
}

/**
 * Komma und Punkt rechts neben der unteren Buchstabenreihe des Tablet-Layouts. Mit „hinted“ tragen sie wie bei der
 * iPad-Tastatur „!“ und „?“ als Zweitzeichen (nur die lateinischen Buchstabenreihen).
 */
function tabletPunctuation(b: RowBuilder, language: string, variant: LetterVariant, emoji: boolean, hinted: boolean): void {
  const arabic: boolean = isArabicScript(language);
  const comma: string = arabic ? ARABIC_COMMA : ',';
  const commaPopup: string[] = arabic ? ARABIC_COMMA_POPUP : COMMA_POPUP;
  if (emoji) {
    b.emojiComma(comma, commaPopup);
  } else {
    b.ch(comma, commaPopup, 1, false);
  }
  if (hinted) {
    b.hint(HINT_COMMA);
  }
  const domain: boolean = variant === LetterVariant.EMAIL || variant === LetterVariant.URL;
  b.ch('.', domain ? DOMAIN_POPUP : (arabic ? ARABIC_DOT_POPUP : DOT_POPUP), 1, false);
  if (hinted) {
    b.hint(HINT_DOT);
  }
}

/**
 * Arabische Tastatur im Tablet-Layout (zwölf Einheiten): Löschtaste oben rechts, Eingabetaste rechts in der Mitte, unten links
 * die Harakat-Taste, rechts neben den acht Buchstaben Komma und Punkt. Arabisch kennt keine Groß- und Kleinschreibung,
 * darum gibt es weder Feststell- noch Umschalttaste.
 */
function tabletArabicRows(layoutId: string, numberRow: boolean, variant: LetterVariant, emoji: boolean): KeyRow[] {
  const rows: KeyRow[] = [];
  let rowIndex: number = 0;
  const letterWeight: number = 0.95;
  if (numberRow) {
    // Die Ziffern sind so breit wie die Buchstaben darunter; die Löschtaste rückt an das Ende der Zahlenreihe.
    rows.push(tabletEndedRow(layoutId, rowIndex, digitLabels(), digitPopups(LANG_AR), KeyKind.DELETE, KeyStyle.FUNCTION,
      false, TABLET_UNITS, letterWeight));
    rowIndex++;
  }
  const top: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < ARABIC_ROW_1.length; i++) {
    const letter: string = ARABIC_ROW_1.charAt(i);
    const list: string[] = arabicPopup(letter);
    if (!numberRow && i < DIGITS.length) {
      list.push(indicDigitOf(DIGITS.charAt(i)));
      list.push(DIGITS.charAt(i));
    }
    top.ch(letter, list, letterWeight, false);
  }
  const topEnd: number = TABLET_UNITS - ARABIC_ROW_1.length * letterWeight;
  if (numberRow) {
    top.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', topEnd);
  } else {
    top.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', topEnd);
  }
  rows.push(top.build());
  rowIndex++;

  const middle: RowBuilder = new RowBuilder(layoutId, rowIndex);
  // Mit Zahlenreihe sitzt die Eingabetaste schon in der Reihe darüber; die Buchstaben füllen dann die ganze Breite.
  const middleWeight: number = numberRow ? TABLET_UNITS / ARABIC_ROW_2.length : letterWeight;
  for (let i = 0; i < ARABIC_ROW_2.length; i++) {
    const letter: string = ARABIC_ROW_2.charAt(i);
    middle.ch(letter, arabicPopup(letter), middleWeight, false);
  }
  if (!numberRow) {
    middle.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', TABLET_UNITS - ARABIC_ROW_2.length * letterWeight);
  }
  rows.push(middle.build());
  rowIndex++;

  const bottom: RowBuilder = new RowBuilder(layoutId, rowIndex);
  bottom.fn(KeyKind.SYMBOLS2, KeyStyle.FUNCTION, harakaLabel(HARAKAT[0]),
    TABLET_UNITS - ARABIC_ROW_3.length - 2);
  for (let i = 0; i < ARABIC_ROW_3.length; i++) {
    const letter: string = ARABIC_ROW_3.charAt(i);
    bottom.ch(letter, arabicPopup(letter), 1, false);
  }
  tabletPunctuation(bottom, LANG_AR, variant, emoji, false);
  rows.push(bottom.build());
  return rows;
}

/**
 * Lateinische Tastatur im Tablet-Layout, nach der iPad-Tastatur (Teil 59): Reihe 1 mit Tab links und Löschtaste rechts,
 * Reihe 2 mit Feststelltaste links und Eingabetaste rechts, Reihe 3 mit einer breiten Umschalttaste links, den Tasten für
 * Komma und Punkt rechts neben dem M und einer schmaleren Umschalttaste rechts. Über den Buchstaben stehen klein die
 * Zweitzeichen (Ziffern, @ # € & * ( ) ' ", % - + = / ; :), die ein Wisch nach unten schreibt; Komma und Punkt tragen „!“
 * und „?“. Mit Zahlenreihe kommt oben eine Reihe Ziffern über die ganze Breite dazu, und die Buchstaben tragen dann keine
 * Ziffern mehr. Zwölf Einheiten breit; mit „QWERTZ erweitert“ (Ü, Ö, Ä, ß auf eigenen Tasten)
 * vierzehn.
 */
function tabletLetterRows(layoutId: string, language: string, numberRow: boolean, germanLayout: GermanLayout,
  variant: LetterVariant, emoji: boolean): KeyRow[] {
  if (language === LANG_AR) {
    return tabletArabicRows(layoutId, numberRow, variant, emoji);
  }
  const german: boolean = usesGermanKeys(language);
  const extended: boolean = german && germanLayout === GermanLayout.EXTENDED;
  const top: string = (german ? 'qwertzuiop' : 'qwertyuiop') + (extended ? 'ü' : '');
  const middle: string = 'asdfghjkl' + (extended ? 'öä' : '');
  const bottom: string = (german ? 'yxcvbnm' : 'zxcvbnm') + (extended ? 'ß' : '');
  const total: number = tabletUnitsOf(language, germanLayout);
  const edgeTop: number = (total - top.length) / 2;
  const restMiddle: number = total - middle.length;
  const capsWeight: number = restMiddle * TABLET_CAPS_SHARE;
  const restBottom: number = total - bottom.length - 2;
  const shiftLeft: number = restBottom * TABLET_SHIFT_SHARE;
  const rows: KeyRow[] = [];
  let rowIndex: number = 0;

  if (numberRow) {
    // Die Ziffern teilen sich die ganze Breite der Reihe (Tab- und Löschtaste sitzen in der Reihe darunter).
    const digits: RowBuilder = new RowBuilder(layoutId, rowIndex);
    for (let i = 0; i < DIGITS.length; i++) {
      digits.ch(DIGITS.charAt(i), digitPopup(DIGITS.charAt(i), language), total / DIGITS.length, false);
    }
    rows.push(digits.build());
    rowIndex++;
  }

  const topRow: RowBuilder = new RowBuilder(layoutId, rowIndex);
  topRow.fn(KeyKind.TAB, KeyStyle.FUNCTION, '', edgeTop);
  for (let i = 0; i < top.length; i++) {
    const letter: string = top.charAt(i);
    topRow.ch(letter, popupFor(letter, language, numberRow ? '' : DIGITS.charAt(i), extended), 1, false);
    if (!numberRow && i < HINTS_TOP.length) {
      topRow.hint(HINTS_TOP.charAt(i));
    }
  }
  topRow.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', edgeTop);
  rows.push(topRow.build());
  rowIndex++;

  const middleRow: RowBuilder = new RowBuilder(layoutId, rowIndex);
  middleRow.fn(KeyKind.CAPS, KeyStyle.FUNCTION, '', capsWeight);
  for (let i = 0; i < middle.length; i++) {
    const letter: string = middle.charAt(i);
    middleRow.ch(letter, popupFor(letter, language, '', extended), 1, false);
    if (i < HINTS_MIDDLE.length) {
      middleRow.hint(HINTS_MIDDLE.charAt(i));
    }
  }
  middleRow.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', restMiddle - capsWeight);
  rows.push(middleRow.build());
  rowIndex++;

  const bottomRow: RowBuilder = new RowBuilder(layoutId, rowIndex);
  bottomRow.fn(KeyKind.SHIFT, KeyStyle.FUNCTION, '', shiftLeft);
  for (let i = 0; i < bottom.length; i++) {
    const letter: string = bottom.charAt(i);
    bottomRow.ch(letter, popupFor(letter, language, '', extended), 1, false);
    if (i < HINTS_BOTTOM.length) {
      bottomRow.hint(HINTS_BOTTOM.charAt(i));
    }
  }
  tabletPunctuation(bottomRow, language, variant, emoji, true);
  bottomRow.fn(KeyKind.SHIFT, KeyStyle.FUNCTION, '', restBottom - shiftLeft);
  rows.push(bottomRow.build());
  return rows;
}

/**
 * Untere Reihe des Tablet-Layouts, nach der iPad-Tastatur, mit einer Abweichung (Teil 69): ganz links der Wechsel der Ebene,
 * rechts daneben die Emoji-Taste (nur in normalen Textfeldern; in E-Mail- und Adressfeldern stattdessen „@“ beziehungsweise
 * „/“), dann die Sprachtaste und die lange Leertaste, rechts derselbe Wechsel der Ebene und die Taste zum Ausblenden. Die Taste
 * für die Spracheingabe der iPad-Tastatur entfällt (HType hat keine Spracheingabe, Teil 18); an ihrer Stelle sitzt die
 * Sprachtaste. Die Leertaste füllt den Rest der Reihe.
 */
function tabletSpaceRow(layoutId: string, rowIndex: number, language: string, variant: LetterVariant,
  sideKind: KeyKind, sideLabel: string, total: number, emoji: boolean, widths: BottomWidths = BOTTOM_LETTERS): KeyRow {
  const b: RowBuilder = new RowBuilder(layoutId, rowIndex);
  let used: number = widths.switchLeft + widths.language + widths.switchRight + widths.hide;
  b.fn(sideKind, KeyStyle.FUNCTION, sideLabel, widths.switchLeft);
  if (variant === LetterVariant.EMAIL) {
    b.ch('@', ['_', '-'], widths.extra, false);
    used += widths.extra;
  } else if (variant === LetterVariant.URL) {
    b.ch('/', ['\\'], widths.extra, false);
    used += widths.extra;
  } else if (emoji) {
    b.fn(KeyKind.EMOJI, KeyStyle.FUNCTION, '', widths.extra);
    used += widths.extra;
  }
  b.fn(KeyKind.LANGUAGE, KeyStyle.FUNCTION, languageTag(language), widths.language);
  const domain: boolean = variant === LetterVariant.URL;
  if (domain) {
    used += TABLET_DOMAIN_KEY;
  }
  b.fn(KeyKind.SPACE, KeyStyle.LETTER, languageName(language), total - used);
  if (domain) {
    b.ch('.com', DOMAIN_POPUP, TABLET_DOMAIN_KEY, true);
  }
  b.fn(sideKind, KeyStyle.FUNCTION, sideLabel, widths.switchRight);
  b.fn(KeyKind.HIDE, KeyStyle.FUNCTION, '', widths.hide);
  return b.build();
}

/**
 * Eine Reihe aus gleich breiten Zeichentasten (je „weight“ breit) und einer Funktionstaste am rechten Ende, die den Rest der
 * Reihenbreite „total“ füllt; mit „marks“ sind die Zeichen Harakat, die auf einem Tatweel beschriftet werden.
 */
function tabletEndedRow(layoutId: string, rowIndex: number, labels: string[], popups: string[][], endKind: KeyKind,
  endStyle: KeyStyle, marks: boolean, total: number = TABLET_UNITS, weight: number = 1): KeyRow {
  const b: RowBuilder = new RowBuilder(layoutId, rowIndex);
  for (let i = 0; i < labels.length; i++) {
    if (marks) {
      b.chOut(harakaLabel(labels[i]), labels[i], popups[i], weight, false);
    } else {
      b.ch(labels[i], popups[i], weight, false);
    }
  }
  b.fn(endKind, endStyle, '', total - labels.length * weight);
  return b.build();
}

function digitLabels(): string[] {
  const labels: string[] = [];
  for (let i = 0; i < DIGITS.length; i++) {
    labels.push(DIGITS.charAt(i));
  }
  return labels;
}

function digitPopups(language: string): string[][] {
  const popups: string[][] = [];
  for (let i = 0; i < DIGITS.length; i++) {
    popups.push(digitPopup(DIGITS.charAt(i), language));
  }
  return popups;
}

function noPopups(count: number): string[][] {
  const list: string[][] = [];
  for (let i = 0; i < count; i++) {
    list.push([]);
  }
  return list;
}

/**
 * Zahlenansicht im Tablet-Layout (Teil 69), nach dem iPad-Foto des Nutzers: Über den Zeichen stehen klein die Zweitzeichen,
 * die ein Wisch nach unten schreibt. Alles, was vorher auf der Zahlenebene lag (Alternativen bei langem Druck), bleibt
 * über langen Druck erreichbar. Die Rückgängig-Taste links in der zweiten Reihe ist ohne Funktion (siehe KeyKind.UNDO).
 */
function tabletNumberRows(layoutId: string, language: string, variant: LetterVariant, emoji: boolean): KeyRow[] {
  const arabic: boolean = isArabicScript(language);
  const rows: KeyRow[] = [];

  const first: RowBuilder = new RowBuilder(layoutId, 0);
  first.fn(KeyKind.TAB, KeyStyle.FUNCTION, '', TABLET_NUMBER_TAB);
  const digitPopupLists: string[][] = digitPopups(language);
  for (let i = 0; i < DIGITS.length; i++) {
    first.ch(DIGITS.charAt(i), digitPopupLists[i], 1, false);
  }
  first.ch('+', ['±', '†', '‡'], 1, false).hint('*');
  first.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', TABLET_NUMBER_DELETE);
  rows.push(first.build());

  const second: RowBuilder = new RowBuilder(layoutId, 1);
  second.fn(KeyKind.UNDO, KeyStyle.FUNCTION, '', TABLET_NUMBER_UNDO);
  for (let i = 0; i < NUMBER_SECOND_KEYS.length; i++) {
    second.ch(NUMBER_SECOND_KEYS[i], numberSecondPopup(NUMBER_SECOND_KEYS[i], language), 1, false);
    second.hint(NUMBER_SECOND_HINTS[i]);
  }
  second.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', TABLET_NUMBER_ENTER);
  rows.push(second.build());

  const third: RowBuilder = new RowBuilder(layoutId, 2);
  third.fn(KeyKind.SYMBOLS2, KeyStyle.FUNCTION, '#+=', TABLET_NUMBER_PAGE_LEFT);
  for (let i = 0; i < NUMBER_THIRD_KEYS.length; i++) {
    third.ch(NUMBER_THIRD_KEYS[i], NUMBER_THIRD_KEYS[i] === ';' && arabic ? ['؛'] : [], 1, false);
    third.hint(NUMBER_THIRD_HINTS[i]);
  }
  tabletPunctuation(third, language, variant, emoji, true);
  // Im Arabischen fehlt der Unterstrich auf der zweiten Symbolebene; er bleibt hier beim Bindestrich erreichbar.
  third.ch('-', arabic ? ['–', '—', '·', '_'] : ['–', '—', '·'], 1, false).hint('–');
  third.fn(KeyKind.SYMBOLS2, KeyStyle.FUNCTION, '#+=', TABLET_NUMBER_PAGE_RIGHT);
  rows.push(third.build());

  rows.push(tabletSpaceRow(layoutId, 3, language, variant, KeyKind.LETTERS, 'ABC', TABLET_NUMBER_UNITS, emoji,
    BOTTOM_NUMBERS));
  return rows;
}

/** Alternativen bei langem Druck für die Zeichen der zweiten Reihe der Zahlenansicht. */
function numberSecondPopup(key: string, language: string): string[] {
  switch (key) {
    case '"':
      return quotePopup(language);
    case '€':
      return ['$', '£', '¥', '¢'];
    case '/':
      return ['\\'];
    case '(':
      return ['[', '{', '<'];
    case ')':
      return [']', '}', '>'];
    case '\'':
      return ['‘', '’', '‚', '‹', '›'];
    default:
      return [];
  }
}

/**
 * Zweite Symbolebene im Tablet-Layout (zwölf Einheiten): Löschtaste oben rechts, Eingabetaste rechts in der zweiten Reihe, in
 * der dritten der Wechsel zurück zu den Zahlen auf beiden Seiten und rechts neben den Zeichen Komma und Punkt, unten ABC.
 * Die erste Symbolebene ist die Zahlenansicht („tabletNumberRows“).
 */
function tabletSymbolRows(layoutId: string, language: string, variant: LetterVariant, emoji: boolean): KeyRow[] {
  const rows: KeyRow[] = [];
  const arabic: boolean = isArabicScript(language);
  let thirdKind: KeyKind;
  let thirdLabel: string;
  let thirdKeys: string[];
  let thirdPopups: string[][];

  if (arabic) {
    rows.push(tabletEndedRow(layoutId, 0, HARAKAT, noPopups(HARAKAT.length), KeyKind.DELETE, KeyStyle.FUNCTION, true));
    const secondKeys: string[] = ['[', ']', '{', '}', '%', '^', '=', '\\', '|', '~'];
    const secondPopups: string[][] = noPopups(secondKeys.length);
    secondPopups[4] = ['‰'];
    rows.push(tabletEndedRow(layoutId, 1, secondKeys, secondPopups, KeyKind.ENTER, KeyStyle.ACCENT, false));
    thirdKind = KeyKind.SYMBOLS;
    thirdLabel = '123';
    thirdKeys = ['<', '>', '$', '£', '°', '§', '©'];
    thirdPopups = noPopups(thirdKeys.length);
  } else {
    const firstKeys: string[] = ['[', ']', '{', '}', '#', '%', '^', '*', '+', '='];
    const firstPopups: string[][] = noPopups(firstKeys.length);
    firstPopups[5] = ['‰'];
    rows.push(tabletEndedRow(layoutId, 0, firstKeys, firstPopups, KeyKind.DELETE, KeyStyle.FUNCTION, false));
    const secondKeys: string[] = ['_', '\\', '|', '~', '<', '>', '$', '£', '¥', '•'];
    rows.push(tabletEndedRow(layoutId, 1, secondKeys, noPopups(secondKeys.length), KeyKind.ENTER, KeyStyle.ACCENT,
      false));
    thirdKind = KeyKind.SYMBOLS;
    thirdLabel = '123';
    thirdKeys = ['°', '§', '©', '®', '™', '¿', '¡'];
    thirdPopups = noPopups(thirdKeys.length);
  }

  const side: number = (TABLET_UNITS - thirdKeys.length - 2) / 2;
  const third: RowBuilder = new RowBuilder(layoutId, 2);
  third.fn(thirdKind, KeyStyle.FUNCTION, thirdLabel, side);
  for (let i = 0; i < thirdKeys.length; i++) {
    third.ch(thirdKeys[i], thirdPopups[i], 1, false);
  }
  tabletPunctuation(third, language, variant, emoji, false);
  third.fn(thirdKind, KeyStyle.FUNCTION, thirdLabel, side);
  rows.push(third.build());
  rows.push(tabletSpaceRow(layoutId, 3, language, variant, KeyKind.LETTERS, 'ABC', TABLET_UNITS, emoji));
  return rows;
}

function quotePopup(language: string): string[] {
  return language === 'en' ? ['“', '”', '«', '»', '„'] : ['„', '“', '”', '«', '»'];
}

/** Zweite Symbolebene der arabischen Schrift: oben die Harakat, darunter die Zeichen, die sonst oben stehen. */
function arabicMarkRows(layoutId: string): KeyRow[] {
  const rows: KeyRow[] = [];
  const first: RowBuilder = new RowBuilder(layoutId, 0);
  for (let i = 0; i < HARAKAT.length; i++) {
    first.chOut(harakaLabel(HARAKAT[i]), HARAKAT[i], [], 1, false);
  }
  rows.push(first.build());

  const second: RowBuilder = new RowBuilder(layoutId, 1);
  const secondKeys: string[] = ['[', ']', '{', '}', '%', '^', '=', '\\', '|', '~'];
  for (let i = 0; i < secondKeys.length; i++) {
    second.ch(secondKeys[i], secondKeys[i] === '%' ? ['‰'] : [], 1, false);
  }
  rows.push(second.build());

  const third: RowBuilder = new RowBuilder(layoutId, 2);
  third.fn(KeyKind.SYMBOLS, KeyStyle.FUNCTION, '123', 1.5);
  const thirdKeys: string[] = ['<', '>', '$', '£', '°', '§', '©'];
  for (let i = 0; i < thirdKeys.length; i++) {
    third.ch(thirdKeys[i], [], 1, false);
  }
  third.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', 1.5);
  rows.push(third.build());
  return rows;
}

function symbolRows(layoutId: string, language: string, variant: LetterVariant, page: number,
  emoji: boolean): KeyRow[] {
  const rows: KeyRow[] = [];
  if (page === 1) {
    rows.push(digitRow(layoutId, 0, language));

    const second: RowBuilder = new RowBuilder(layoutId, 1);
    second.ch('@', [], 1, false);
    second.ch('#', [], 1, false);
    second.ch('€', ['$', '£', '¥', '¢'], 1, false);
    second.ch('_', [], 1, false);
    second.ch('&', ['§'], 1, false);
    second.ch('-', ['–', '—', '·'], 1, false);
    second.ch('+', ['±'], 1, false);
    second.ch('(', ['[', '{', '<'], 1, false);
    second.ch(')', [']', '}', '>'], 1, false);
    second.ch('/', ['\\'], 1, false);
    rows.push(second.build());

    const third: RowBuilder = new RowBuilder(layoutId, 2);
    third.fn(KeyKind.SYMBOLS2, KeyStyle.FUNCTION, '=\\<', 1.5);
    third.ch('*', ['†', '‡'], 1, false);
    third.ch('"', quotePopup(language), 1, false);
    third.ch('\'', ['‘', '’', '‚', '‹', '›'], 1, false);
    third.ch(':', [], 1, false);
    third.ch(';', isArabicScript(language) ? ['؛'] : [], 1, false);
    third.ch('!', ['¡'], 1, false);
    third.ch('?', isArabicScript(language) ? ['؟'] : ['¿'], 1, false);
    third.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', 1.5);
    rows.push(third.build());
  } else if (isArabicScript(language)) {
    const marks: KeyRow[] = arabicMarkRows(layoutId);
    for (let i = 0; i < marks.length; i++) {
      rows.push(marks[i]);
    }
  } else {
    const first: RowBuilder = new RowBuilder(layoutId, 0);
    const firstKeys: string[] = ['[', ']', '{', '}', '#', '%', '^', '*', '+', '='];
    for (let i = 0; i < firstKeys.length; i++) {
      first.ch(firstKeys[i], firstKeys[i] === '%' ? ['‰'] : [], 1, false);
    }
    rows.push(first.build());

    const second: RowBuilder = new RowBuilder(layoutId, 1);
    const secondKeys: string[] = ['_', '\\', '|', '~', '<', '>', '$', '£', '¥', '•'];
    for (let i = 0; i < secondKeys.length; i++) {
      second.ch(secondKeys[i], [], 1, false);
    }
    rows.push(second.build());

    const third: RowBuilder = new RowBuilder(layoutId, 2);
    third.fn(KeyKind.SYMBOLS, KeyStyle.FUNCTION, '123', 1.5);
    const thirdKeys: string[] = ['°', '§', '©', '®', '™', '¿', '¡'];
    for (let i = 0; i < thirdKeys.length; i++) {
      third.ch(thirdKeys[i], [], 1, false);
    }
    third.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', 1.5);
    rows.push(third.build());
  }
  rows.push(spaceRow(layoutId, 3, language, variant, KeyKind.LETTERS, 'ABC', emoji));
  return rows;
}

function numberPadRows(layoutId: string): KeyRow[] {
  const rows: KeyRow[] = [];
  const grid: string[][] = [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']];
  const last: string[] = [',', '.', '-'];
  for (let r = 0; r < grid.length; r++) {
    const b: RowBuilder = new RowBuilder(layoutId, r);
    for (let c = 0; c < grid[r].length; c++) {
      b.ch(grid[r][c], [], 2.5, false);
    }
    if (r === 0) {
      b.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', 2.5);
    } else {
      b.ch(last[r - 1], [], 2.5, false);
    }
    rows.push(b.build());
  }
  const bottom: RowBuilder = new RowBuilder(layoutId, 3);
  bottom.ch('-', [], 2.5, false);
  bottom.ch('0', [], 2.5, false);
  bottom.fn(KeyKind.SPACE, KeyStyle.LETTER, '', 2.5);
  bottom.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 2.5);
  rows.push(bottom.build());
  return rows;
}

function phonePadRows(layoutId: string): KeyRow[] {
  const rows: KeyRow[] = [];
  const grid: string[][] = [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']];
  const side: string[] = ['+', '-'];
  for (let r = 0; r < grid.length; r++) {
    const b: RowBuilder = new RowBuilder(layoutId, r);
    for (let c = 0; c < grid[r].length; c++) {
      b.ch(grid[r][c], [], 2.5, false);
    }
    if (r === 0) {
      b.fn(KeyKind.DELETE, KeyStyle.FUNCTION, '', 2.5);
    } else {
      b.ch(side[r - 1], [], 2.5, false);
    }
    rows.push(b.build());
  }
  const bottom: RowBuilder = new RowBuilder(layoutId, 3);
  bottom.ch('*', [], 2.5, false);
  bottom.ch('0', ['+'], 2.5, false);
  bottom.ch('#', [], 2.5, false);
  bottom.fn(KeyKind.ENTER, KeyStyle.ACCENT, '', 2.5);
  rows.push(bottom.build());
  return rows;
}

export class LayoutProvider {
  /** Zahlenreihe oben: durch die Einstellung oder weil das Feld sie braucht (Passwort, Benutzername). */
  static hasNumberRow(profile: EditorProfile, numberRow: boolean): boolean {
    return profile.pad === PadKind.LETTERS && (numberRow || profile.forceNumberRow);
  }

  /** Reihenzahl der Buchstabenebene; alle Ebenen teilen sich dieselbe Panelhöhe. */
  static rowCount(profile: EditorProfile, numberRow: boolean): number {
    return LayoutProvider.hasNumberRow(profile, numberRow) ? 5 : 4;
  }

  /** Gibt es im Feld die Emoji-Taste (und die Emoji-Ebene)? Nur in normalen Textfeldern. */
  static emojiKey(profile: EditorProfile): boolean {
    return profile.pad === PadKind.LETTERS && profile.variant === LetterVariant.PLAIN && !profile.privateInput;
  }

  /**
   * Das Layout für Sprache, Ebene und Feldart. „tablet“ (Teil 44) wählt die iPad-artige Anordnung für Buchstaben- und
   * Symbolebenen; die Ziffern- und Telefonblöcke sind auf allen Geräten gleich.
   */
  static get(language: string, layer: Layer, profile: EditorProfile, numberRow: boolean,
    germanLayout: GermanLayout = GermanLayout.STANDARD, tablet: boolean = false): KeyboardLayout {
    if (profile.pad === PadKind.NUMBER) {
      const id: string = 'num';
      return new KeyboardLayout(id, numberPadRows(id));
    }
    if (profile.pad === PadKind.PHONE) {
      const id: string = 'tel';
      return new KeyboardLayout(id, phonePadRows(id));
    }
    const withRow: boolean = LayoutProvider.hasNumberRow(profile, numberRow);
    const emoji: boolean = LayoutProvider.emojiKey(profile);
    const keysLayout: number = usesGermanKeys(language) ? germanLayout : GermanLayout.STANDARD;
    const id: string = `${language}|${layer}|${profile.variant}|${withRow ? 1 : 0}|${emoji ? 1 : 0}|${keysLayout}` +
      (tablet ? '|T' : '');
    if (tablet) {
      if (layer === Layer.SYMBOLS_1) {
        return new KeyboardLayout(id, tabletNumberRows(id, language, profile.variant, emoji), TABLET_NUMBER_UNITS);
      }
      if (layer === Layer.SYMBOLS_2) {
        return new KeyboardLayout(id, tabletSymbolRows(id, language, profile.variant, emoji), TABLET_UNITS);
      }
      const total: number = tabletUnitsOf(language, germanLayout);
      const tabletRows: KeyRow[] = tabletLetterRows(id, language, withRow, germanLayout, profile.variant, emoji);
      tabletRows.push(tabletSpaceRow(id, tabletRows.length, language, profile.variant, KeyKind.SYMBOLS, '.?123', total, emoji));
      return new KeyboardLayout(id, tabletRows, total);
    }
    if (layer === Layer.SYMBOLS_1) {
      return new KeyboardLayout(id, symbolRows(id, language, profile.variant, 1, emoji));
    }
    if (layer === Layer.SYMBOLS_2) {
      return new KeyboardLayout(id, symbolRows(id, language, profile.variant, 2, emoji));
    }
    const rows: KeyRow[] = letterRows(id, language, withRow, germanLayout);
    rows.push(language === LANG_AR && emoji ? arabicSpaceRow(id, rows.length, language) :
      spaceRow(id, rows.length, language, profile.variant, KeyKind.SYMBOLS, '?123', emoji));
    return new KeyboardLayout(id, rows);
  }
}
