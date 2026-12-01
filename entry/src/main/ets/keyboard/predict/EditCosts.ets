/** Umlaut statt Grundbuchstabe (oder umgekehrt): beim Tippen oft vergessen. */
export const COST_DIACRITIC: number = 0.3;
/** Benachbarte Taste getroffen. */
export const COST_NEIGHBOR: number = 0.6;
/** Beliebiger anderer Tausch, fehlender oder überzähliger Buchstabe. */
export const COST_OTHER: number = 1.0;
/** Zwei benachbarte Buchstaben vertauscht („dsa“ statt „das“). */
export const COST_TRANSPOSE: number = 0.6;
/** Doppelten Buchstaben vergessen oder einen zu viel getippt. */
export const COST_DOUBLE: number = 0.6;
/** Fehlender Apostroph („dont“ statt „don't“). */
export const COST_APOSTROPHE: number = 0.4;
/** Mehr einzelne Änderungen gelten nie als Tippfehler. */
export const MAX_EDITS: number = 2;
/** Arabisch: Buchstaben derselben Gruppe (ا أ إ آ, ي ى ئ, ه ة, و ؤ) werden oft verwechselt oder weggelassen. */
export const COST_ARABIC_VARIANT: number = 0.15;
/** Arabisch: das Hamza (ء) gegen einen Buchstaben mit Hamza. */
export const COST_ARABIC_HAMZA: number = 0.3;
/** Umschrift: ein geschriebener Vokalbuchstabe (ا و ي), der in der üblichen Schreibung fehlt. */
export const COST_TRANSLIT_VOWEL: number = 0.3;

const APOSTROPHE: number = 39;
const PAIR_SHIFT: number = 65536;

const GERMAN_ROWS: string[] = ['qwertzuiopü', 'asdfghjklöä', 'yxcvbnm'];
/** Die arabische Belegung (wie die Tastatur, ohne die Zusatztasten). */
const ARABIC_ROWS: string[] = ['ضصثقفغعهخحج', 'شسيبلاتنمكط', 'ءرذدزظوة'];
/** Gruppen leicht verwechselter Buchstaben. */
const ARABIC_GROUPS: string[] = ['\u0627\u0623\u0625\u0622\u0671', '\u064A\u0649\u0626', '\u0647\u0629', '\u0648\u0624'];
const HAMZA: number = 0x0621;
const ARABIC_HAMZA_CARRIERS: string = '\u0623\u0625\u0624\u0626';
const ARABIC_VOWEL_LETTERS: string = '\u0627\u0648\u064A';
const MODE_LATIN: number = 0;
const MODE_ARABIC: number = 1;
const MODE_TRANSLIT: number = 2;
const ENGLISH_ROWS: string[] = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
/** Versatz der Tastenreihen gegeneinander, in Tastenbreiten. */
const ROW_OFFSETS: number[] = [0, 0.25, 0.75];

/**
 * Tauschkosten, die von der Stelle im Wort abhängen. Die Berührungspunkte des Tippens liefern sie (TouchCosts);
 * ohne Berührungspunkte gelten die festen Kosten von EditCosts.
 */
export interface SubstitutionCosts {
  /** Tausch des Zeichens typed an Stelle position (ab 0) gegen das Zeichen word. */
  substitution(position: number, typed: number, word: number): number;
}

class KeyPosition {
  readonly code: number;
  readonly x: number;
  readonly y: number;

  constructor(code: number, x: number, y: number) {
    this.code = code;
    this.x = x;
    this.y = y;
  }
}

/** Nummer der Gruppe leicht verwechselter arabischer Buchstaben, -1 für andere Zeichen. */
function arabicGroup(code: number): number {
  for (let g: number = 0; g < ARABIC_GROUPS.length; g++) {
    if (ARABIC_GROUPS[g].includes(String.fromCharCode(code))) {
      return g;
    }
  }
  return -1;
}

/** Gegenstück mit Umlaut bzw. Grundbuchstabe, -1 wenn es keines gibt. */
function diacriticPartner(code: number): number {
  switch (code) {
    case 97:
      return 228;
    case 228:
      return 97;
    case 111:
      return 246;
    case 246:
      return 111;
    case 117:
      return 252;
    case 252:
      return 117;
    case 115:
      return 223;
    case 223:
      return 115;
    default:
      return -1;
  }
}

/**
 * Kosten einzelner Tippfehler für eine Sprache. Gerechnet wird mit kleingeschriebenen Zeichen. Je
 * nachdem, wie wahrscheinlich ein Fehler ist (Nachbartaste, Dreher, vergessener Umlaut), ist er billiger
 * als ein beliebiger Tausch.
 */
export class EditCosts {
  private static german: EditCosts | undefined = undefined;
  private static english: EditCosts | undefined = undefined;
  private static arabic: EditCosts | undefined = undefined;
  private static translit: EditCosts | undefined = undefined;

  private readonly near: Set<number> = new Set<number>();
  private readonly neighbors: Map<number, number[]> = new Map<number, number[]>();
  private readonly mode: number;

  private constructor(rows: string[], mode: number = MODE_LATIN) {
    this.mode = mode;
    const keys: KeyPosition[] = [];
    for (let r: number = 0; r < rows.length; r++) {
      for (let c: number = 0; c < rows[r].length; c++) {
        keys.push(new KeyPosition(rows[r].charCodeAt(c), c + ROW_OFFSETS[r], r));
      }
    }
    for (let i: number = 0; i < keys.length; i++) {
      for (let j: number = 0; j < keys.length; j++) {
        if (i === j) {
          continue;
        }
        const dx: number = Math.abs(keys[i].x - keys[j].x);
        const dy: number = Math.abs(keys[i].y - keys[j].y);
        const adjacent: boolean = (dy === 0 && dx <= 1.01) || (dy === 1 && dx <= 0.9);
        if (!adjacent) {
          continue;
        }
        this.near.add(keys[i].code * PAIR_SHIFT + keys[j].code);
        const known: number[] | undefined = this.neighbors.get(keys[i].code);
        if (known === undefined) {
          this.neighbors.set(keys[i].code, [keys[j].code]);
        } else {
          known.push(keys[j].code);
        }
      }
    }
  }

  static forLanguage(language: string): EditCosts {
    if (language === 'en') {
      const existing: EditCosts | undefined = EditCosts.english;
      if (existing !== undefined) {
        return existing;
      }
      const created: EditCosts = new EditCosts(ENGLISH_ROWS);
      EditCosts.english = created;
      return created;
    }
    const existing: EditCosts | undefined = EditCosts.german;
    if (existing !== undefined) {
      return existing;
    }
    const created: EditCosts = new EditCosts(GERMAN_ROWS);
    EditCosts.german = created;
    return created;
  }

  /**
   * Kosten für arabische Schrift: mit der arabischen Tastenbelegung (translit falsch) oder für Text, den die Umschrift
   * aus deutschen Tasten geschrieben hat (translit wahr; dort gibt es keine Nachbartasten).
   */
  static forArabic(translit: boolean): EditCosts {
    const existing: EditCosts | undefined = translit ? EditCosts.translit : EditCosts.arabic;
    if (existing !== undefined) {
      return existing;
    }
    const created: EditCosts = translit ? new EditCosts([], MODE_TRANSLIT) : new EditCosts(ARABIC_ROWS, MODE_ARABIC);
    if (translit) {
      EditCosts.translit = created;
    } else {
      EditCosts.arabic = created;
    }
    return created;
  }

  /** Die Kosten, die zu Wörterbuch und Tastatur passen: language ist die Sprache des Wörterbuchs. */
  static forProfile(language: string, translit: boolean): EditCosts {
    return language === 'ar' ? EditCosts.forArabic(translit) : EditCosts.forLanguage(language);
  }

  /** Tausch des getippten Zeichens gegen das Zeichen des Wortes. */
  substitution(typed: number, word: number): number {
    if (typed === word) {
      return 0;
    }
    if (this.mode !== MODE_LATIN) {
      const group: number = arabicGroup(typed);
      if (group >= 0 && group === arabicGroup(word)) {
        return COST_ARABIC_VARIANT;
      }
      if ((typed === HAMZA && ARABIC_HAMZA_CARRIERS.includes(String.fromCharCode(word))) ||
        (word === HAMZA && ARABIC_HAMZA_CARRIERS.includes(String.fromCharCode(typed)))) {
        return COST_ARABIC_HAMZA;
      }
      if (this.mode === MODE_TRANSLIT && ARABIC_VOWEL_LETTERS.includes(String.fromCharCode(typed)) &&
        ARABIC_VOWEL_LETTERS.includes(String.fromCharCode(word))) {
        return COST_NEIGHBOR;
      }
    } else if (diacriticPartner(typed) === word) {
      return COST_DIACRITIC;
    }
    if (this.near.has(typed * PAIR_SHIFT + word)) {
      return COST_NEIGHBOR;
    }
    return COST_OTHER;
  }

  /** Ein getipptes Zeichen ist überzählig; before ist das davor getippte (-1: keines). */
  deletion(typed: number, before: number): number {
    if (typed === before) {
      return COST_DOUBLE;
    }
    if (this.mode === MODE_TRANSLIT && ARABIC_VOWEL_LETTERS.includes(String.fromCharCode(typed))) {
      return COST_TRANSLIT_VOWEL;
    }
    return COST_OTHER;
  }

  /** Dem Wort fehlt ein getipptes Zeichen; before ist das davor stehende Zeichen des Wortes (-1: keines). */
  insertion(word: number, before: number): number {
    if (word === APOSTROPHE) {
      return COST_APOSTROPHE;
    }
    return word === before ? COST_DOUBLE : COST_OTHER;
  }

  /**
   * Zeichen, mit denen ein Wort beginnen darf, wenn der Tipper richtig liegt oder sich am ersten Zeichen
   * höchstens vertippt hat: dasselbe, eine Nachbartaste, der Umlaut, oder das zweite Zeichen (Dreher oder
   * ein überzähliger erster Buchstabe). Ein fehlender erster Buchstabe wird nicht gesucht.
   */
  firstLetters(typedKey: string): Set<number> {
    const result: Set<number> = new Set<number>();
    if (typedKey.length === 0) {
      return result;
    }
    const first: number = typedKey.charCodeAt(0);
    result.add(first);
    const partner: number = this.mode === MODE_LATIN ? diacriticPartner(first) : -1;
    if (partner >= 0) {
      result.add(partner);
    }
    const group: number = this.mode === MODE_LATIN ? -1 : arabicGroup(first);
    if (group >= 0) {
      const members: string = ARABIC_GROUPS[group];
      for (let i: number = 0; i < members.length; i++) {
        result.add(members.charCodeAt(i));
      }
    }
    const around: number[] | undefined = this.neighbors.get(first);
    if (around !== undefined) {
      for (let i: number = 0; i < around.length; i++) {
        result.add(around[i]);
      }
    }
    if (typedKey.length > 1) {
      result.add(typedKey.charCodeAt(1));
    }
    return result;
  }
}

/**
 * Gewichteter Editierabstand (Damerau-Levenshtein in der Variante „optimal string alignment“) zwischen
 * dem Getippten und einem Wort. Liegt er über limit, kommt POSITIVE_INFINITY zurück. Mit touch gelten für
 * Tauschungen die Kosten aus den Berührungspunkten statt der festen Kosten.
 */
export function editCost(costs: EditCosts, typed: string, word: string, limit: number,
  touch: SubstitutionCosts | undefined = undefined): number {
  const m: number = typed.length;
  const n: number = word.length;
  if (Math.abs(m - n) > MAX_EDITS) {
    return Number.POSITIVE_INFINITY;
  }
  const d: number[][] = [];
  for (let i: number = 0; i <= m; i++) {
    d.push(new Array<number>(n + 1).fill(0));
  }
  for (let j: number = 1; j <= n; j++) {
    d[0][j] = d[0][j - 1] + costs.insertion(word.charCodeAt(j - 1), j >= 2 ? word.charCodeAt(j - 2) : -1);
  }
  for (let i: number = 1; i <= m; i++) {
    const a: number = typed.charCodeAt(i - 1);
    const aBefore: number = i >= 2 ? typed.charCodeAt(i - 2) : -1;
    d[i][0] = d[i - 1][0] + costs.deletion(a, aBefore);
    for (let j: number = 1; j <= n; j++) {
      const b: number = word.charCodeAt(j - 1);
      const bBefore: number = j >= 2 ? word.charCodeAt(j - 2) : -1;
      const swap: number = touch !== undefined ? touch.substitution(i - 1, a, b) : costs.substitution(a, b);
      let value: number = d[i - 1][j - 1] + swap;
      value = Math.min(value, d[i][j - 1] + costs.insertion(b, bBefore));
      value = Math.min(value, d[i - 1][j] + costs.deletion(a, aBefore));
      if (i >= 2 && j >= 2 && a === bBefore && aBefore === b) {
        value = Math.min(value, d[i - 2][j - 2] + COST_TRANSPOSE);
      }
      d[i][j] = value;
    }
  }
  const total: number = d[m][n];
  return total > limit ? Number.POSITIVE_INFINITY : total;
}

/** Ungewichteter Abstand (Anzahl der Änderungen) mit Buchstabendreher als eine Änderung. */
export function editCount(typed: string, word: string): number {
  const m: number = typed.length;
  const n: number = word.length;
  const d: number[][] = [];
  for (let i: number = 0; i <= m; i++) {
    d.push(new Array<number>(n + 1).fill(0));
    d[i][0] = i;
  }
  for (let j: number = 0; j <= n; j++) {
    d[0][j] = j;
  }
  for (let i: number = 1; i <= m; i++) {
    for (let j: number = 1; j <= n; j++) {
      const same: boolean = typed.charCodeAt(i - 1) === word.charCodeAt(j - 1);
      let value: number = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (same ? 0 : 1));
      if (i >= 2 && j >= 2 && typed.charCodeAt(i - 1) === word.charCodeAt(j - 2) &&
        typed.charCodeAt(i - 2) === word.charCodeAt(j - 1)) {
        value = Math.min(value, d[i - 2][j - 2] + 1);
      }
      d[i][j] = value;
    }
  }
  return d[m][n];
}
