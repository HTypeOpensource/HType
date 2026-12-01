/**
 * Arabische Schrift (Teil 26): Tastenbelegung der arabischen Tastatur, Alternativen bei langem Druck, Harakat und die
 * Umschrift (deutsche Tasten, arabische Ausgabe). Reine Daten und Rechenfunktionen ohne Bezug zur Oberfläche.
 */

/** Obere Reihe der arabischen Tastatur, von links nach rechts (elf Tasten). */
export const ARABIC_ROW_1: string = 'ضصثقفغعهخحج';
/** Mittlere Reihe (elf Tasten; Teil 70: „ة“ am Ende, „ط“ steht unten). */
export const ARABIC_ROW_2: string = 'شسيبلاتنمكة';
/** Untere Reihe (neun Tasten; Teil 70 nach der iPhone-Tastatur: „ء ظ ط ذ د ز ر و ى“). */
export const ARABIC_ROW_3: string = 'ءظطذدزروى';
/** Beschriftung der Taste für die Zahlenebene auf der arabischen Buchstabenebene des Handys: die Ziffern 1 2 3 (Teil 70). */
export const ARABIC_NUMBERS_LABEL: string = '١٢٣';
/** Beschriftung der Harakat-Taste auf dem Handy (Teil 70): Fathatan über einem gepunkteten Kreis, wie bei der iPhone-Tastatur. */
export const HARAKAT_KEY_LABEL: string = '\u25CC\u064B';
/** Östlich-arabische Ziffern in der Reihenfolge der Tasten 1 bis 9 und 0. */
export const INDIC_DIGITS: string = '١٢٣٤٥٦٧٨٩٠';

/** Tatweel, Träger für freistehende Zeichen über oder unter dem Buchstaben. */
const TATWEEL: string = 'ـ';

/** Die Harakat (Vokalzeichen) in der Reihenfolge der Tasten auf der zweiten Symbolebene. */
export const HARAKAT: string[] = [
  'َ', 'ُ', 'ِ', 'ّ', 'ْ', 'ً', 'ٌ', 'ٍ', 'ٰ', TATWEEL
];

/** Beschriftung einer Harakat-Taste: das Zeichen auf einem Tatweel, damit es sichtbar auf der Taste steht. */
export function harakaLabel(mark: string): string {
  return mark === TATWEEL ? TATWEEL + TATWEEL : TATWEEL + mark;
}

/** Östlich-arabische Ziffer zu einer Ziffer 0 bis 9 (Alternative auf der Ziffertaste). */
export function indicDigitOf(digit: string): string {
  const at: number = '1234567890'.indexOf(digit);
  return at < 0 ? '' : INDIC_DIGITS.charAt(at);
}

/** Alternativen eines Buchstabens der arabischen Tastatur bei langem Druck (Hamza-Formen, Zusatzbuchstaben). */
export function arabicPopup(letter: string): string[] {
  switch (letter) {
    case 'ا':
      return ['أ', 'إ', 'آ', 'ء', 'ٱ'];
    case 'ب':
      return ['پ'];
    case 'ج':
      return ['چ'];
    case 'ز':
      return ['ژ'];
    case 'ف':
      return ['ڤ'];
    case 'ك':
      return ['گ', 'ک'];
    case 'ي':
      return ['ئ', 'ى'];
    case 'و':
      return ['ؤ'];
    case 'ه':
      return ['ة'];
    case 'ء':
      return ['أ', 'إ', 'ؤ', 'ئ'];
    case 'ة':
      return ['ه'];
    case 'ل':
      return ['لا', 'لأ', 'لإ', 'لآ'];
    default:
      return [];
  }
}

/** Alternativen einer deutschen Taste in der Umschrift: die arabischen Buchstaben, die zu ihr passen. */
export function translitPopup(letter: string): string[] {
  switch (letter) {
    case 'a':
      return ['ع', 'أ', 'إ', 'آ', 'ء'];
    case 'b':
      return ['پ'];
    case 'c':
      return ['ث', 'ص', 'ق'];
    case 'd':
      return ['ض', 'ذ', 'ظ'];
    case 'e':
      return ['ع', 'ئ', 'ء', 'ة'];
    case 'f':
      return ['ڤ'];
    case 'g':
      return ['ج', 'گ', 'ق'];
    case 'h':
      return ['ح', 'خ', 'ة'];
    case 'i':
      return ['ى', 'ئ'];
    case 'j':
      return ['ژ', 'چ'];
    case 'k':
      return ['ق', 'خ', 'گ'];
    case 'l':
      return ['لا'];
    case 'o':
      return ['ؤ', 'ع'];
    case 'p':
      return ['پ'];
    case 'q':
      return ['ك'];
    case 's':
      return ['ص', 'ش', 'ث'];
    case 't':
      return ['ط', 'ث', 'ة'];
    case 'u':
      return ['ؤ'];
    case 'v':
      return ['ف'];
    case 'w':
      return ['ؤ'];
    case 'x':
      return ['خ'];
    case 'y':
      return ['ى', 'ئ'];
    case 'z':
      return ['ظ', 'ذ', 'ژ'];
    case 'ä':
      return ['أ', 'إ', 'آ'];
    case 'ö':
      return ['ؤ'];
    case 'ü':
      return ['ؤ'];
    case 'ß':
      return ['ش', 'ث'];
    default:
      return [];
  }
}

/** Ein Schritt der Umschrift: die getippten lateinischen Buchstaben und das, was dafür im Feld steht. */
export class TranslitPart {
  /** Kleingeschriebene Buchstaben; bei einer ausdrücklichen Variante (Umschalttaste) ein „^“ davor, damit nichts verschmilzt. */
  readonly latin: string;
  readonly arabic: string;
  /** Aus mehreren Buchstaben zu einem arabischen Buchstaben zusammengezogen (sch, ch, th …); der Rückschritt trennt wieder. */
  readonly merged: boolean;

  constructor(latin: string, arabic: string, merged: boolean) {
    this.latin = latin;
    this.arabic = arabic;
    this.merged = merged;
  }
}

/** Was eine Taste der Umschrift im Feld bewirkt: erst drop Zeichen vor dem Cursor löschen, dann text schreiben. */
export class TranslitResult {
  readonly drop: number;
  readonly text: string;
  /** Die Kette nach dem Schritt (die letzten drei). */
  readonly parts: TranslitPart[];

  constructor(drop: number, text: string, parts: TranslitPart[]) {
    this.drop = drop;
    this.text = text;
    this.parts = parts;
  }
}

/** Wie weit zurück die Kette reicht: das längste Muster („tsch“) hat vier Buchstaben, also drei davor. */
const CHAIN_LENGTH: number = 3;

function buildMap(pairs: string[]): Map<string, string> {
  const map: Map<string, string> = new Map<string, string>();
  for (let i: number = 0; i + 1 < pairs.length; i += 2) {
    map.set(pairs[i], pairs[i + 1]);
  }
  return map;
}

/**
 * Ein Buchstabe, eine Entsprechung. Die Zuordnung folgt der üblichen arabischen Umschrift mit lateinischen Buchstaben
 * (j = ج, w = و, y = ي, q = ق, v = ڤ); die Umlaute und ß tragen die Laute, für die es keinen eigenen Buchstaben gibt.
 * Vokale werden immer geschrieben (a = ا, e und i = ي, o und u = و); ein doppelter Vokal ergibt den einen langen.
 */
const SINGLE: Map<string, string> = buildMap([
  'a', 'ا', 'b', 'ب', 'c', 'ك', 'd', 'د', 'e', 'ي', 'f', 'ف', 'g', 'غ', 'h', 'ه', 'i', 'ي', 'j', 'ج', 'k', 'ك',
  'l', 'ل', 'm', 'م', 'n', 'ن', 'o', 'و', 'p', 'ب', 'q', 'ق', 'r', 'ر', 's', 'س', 't', 'ت', 'u', 'و', 'v', 'ڤ',
  'w', 'و', 'x', 'كس', 'y', 'ي', 'z', 'ز', 'ä', 'ع', 'ö', 'غ', 'ü', 'خ', 'ß', 'ص'
]);

/** Mit gedrückter Umschalttaste: die emphatischen und seltenen Buchstaben (S = ص, D = ض, T = ط, Z = ظ, H = ح …). */
const SHIFTED: Map<string, string> = buildMap([
  'a', 'أ', 'd', 'ض', 'e', 'ء', 'h', 'ح', 'i', 'ئ', 'k', 'ق', 'o', 'ؤ', 's', 'ص', 't', 'ط', 'y', 'ى', 'z', 'ظ'
]);

/** Buchstabenfolgen, die zu einem arabischen Buchstaben zusammenfallen. */
const GROUPS: Map<string, string> = buildMap([
  'dsch', 'ج', 'tsch', 'چ', 'sch', 'ش', 'sh', 'ش', 'ch', 'خ', 'kh', 'خ', 'gh', 'غ', 'th', 'ث', 'dh', 'ذ', 'ph', 'ف',
  'ck', 'ك', 'qu', 'كو', 'aa', 'ا', 'ee', 'ي', 'ii', 'ي', 'oo', 'و', 'uu', 'و'
]);

/** Gehört das Zeichen einer Taste zur Umschrift (ein Buchstabe a bis z oder ä, ö, ü, ß)? */
export function isTranslitInput(text: string): boolean {
  return text.length === 1 && SINGLE.has(text.toLowerCase());
}

/** Der Text, den eine Kette im Feld hinterlassen hat. */
export function chainText(parts: TranslitPart[]): string {
  let text: string = '';
  for (let i: number = 0; i < parts.length; i++) {
    text += parts[i].arabic;
  }
  return text;
}

function trimChain(parts: TranslitPart[], keep: number): TranslitPart[] {
  if (parts.length <= keep) {
    return parts;
  }
  return parts.slice(parts.length - keep);
}

/** So viele Schritte behält die Kette eines ganzen Wortes höchstens (mehr Buchstaben hat kein Wort). */
const WORD_LENGTH: number = 64;

/**
 * Eine Taste der Umschrift. parts ist die gültige Kette der letzten Schritte (leer, wenn davor etwas anderes geschrieben
 * wurde), key der Buchstabe der Taste, upper die Umschalttaste. Das Ergebnis sagt, wie das Feld zu ändern ist: Folgen wie
 * „s“ „c“ „h“ werden zu einem Buchstaben (ش) zusammengezogen, indem die vorigen Buchstaben ersetzt werden.
 */
export function transliterate(parts: TranslitPart[], key: string, upper: boolean): TranslitResult {
  return transliterateStep(parts, key, upper, CHAIN_LENGTH);
}

/** Wie transliterate, aber die Kette bleibt für das ganze Wort erhalten (für die Worterkennung der Umschrift). */
export function transliterateWord(parts: TranslitPart[], key: string, upper: boolean): TranslitResult {
  return transliterateStep(parts, key, upper, WORD_LENGTH);
}

function transliterateStep(parts: TranslitPart[], key: string, upper: boolean, keep: number): TranslitResult {
  const letter: string = key.toLowerCase();
  if (upper) {
    const variant: string | undefined = SHIFTED.get(letter);
    if (variant !== undefined) {
      const next: TranslitPart[] = parts.slice();
      next.push(new TranslitPart(`^${letter}`, variant, false));
      return new TranslitResult(0, variant, trimChain(next, keep));
    }
  }
  const back: number = Math.min(CHAIN_LENGTH, parts.length);
  for (let n: number = back; n >= 1; n--) {
    let latin: string = '';
    let old: string = '';
    for (let i: number = parts.length - n; i < parts.length; i++) {
      latin += parts[i].latin;
      old += parts[i].arabic;
    }
    latin += letter;
    const group: string | undefined = GROUPS.get(latin);
    if (group !== undefined) {
      const same: boolean = group === old;
      const kept: TranslitPart[] = parts.slice(0, parts.length - n);
      kept.push(new TranslitPart(latin, group, !same));
      return new TranslitResult(same ? 0 : old.length, same ? '' : group, trimChain(kept, keep));
    }
  }
  const single: string | undefined = SINGLE.get(letter);
  if (single === undefined) {
    return new TranslitResult(0, key, []);
  }
  const next: TranslitPart[] = parts.slice();
  next.push(new TranslitPart(letter, single, false));
  return new TranslitResult(0, single, trimChain(next, keep));
}

/** Die einzelnen Buchstaben eines zusammengezogenen Schrittes (zum Trennen per Rückschritt): „sch“ ergibt سكه. */
export function splitMerged(part: TranslitPart): string {
  let text: string = '';
  for (let i: number = 0; i < part.latin.length; i++) {
    const single: string | undefined = SINGLE.get(part.latin.charAt(i));
    text += single !== undefined ? single : part.latin.charAt(i);
  }
  return text;
}
