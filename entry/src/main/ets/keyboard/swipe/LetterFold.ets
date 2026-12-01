import { MIN_KEYS } from './SwipeGate';

/** Die Tastatur hat 26 Buchstabentasten (a bis z); beim Wischen werden Umlaute und Akzente auf sie zurückgeführt. */
export const LETTER_COUNT: number = 26;
/** Ein Wort mit mehr Buchstaben (nach dem Zusammenfassen doppelter) wird nicht gewischt. */
export const MAX_WORD_LETTERS: number = 32;
/** Dieses Zeichen zählt beim Wischen nicht (Apostroph, Bindestrich). */
export const FOLD_SKIP: number = -1;
/** Dieses Zeichen kann nicht gewischt werden (Ziffern, Sonderzeichen). */
export const FOLD_INVALID: number = -2;

const CODE_LOWER_A: number = 97;
const CODE_LOWER_Z: number = 122;
const CODE_UPPER_A: number = 65;
const CODE_UPPER_Z: number = 90;
/** Wer über „a“ wischt, kann „ä“ meinen: Das Wörterbuch entscheidet. „ß“ liegt bei „s“. */
const FOLD_FROM: string = 'äöüßàáâãåçèéêëìíîïñòóôõøùúûý';
const FOLD_TO: string = 'aousaaaaaceeeeiiiinooooouuuy';

/**
 * Der Tastencode (0 für a bis 25 für z) eines Zeichens, wie er beim Wischen gilt. Groß- und Kleinschreibung sind
 * gleich, Umlaute und Akzente zählen als ihr Grundbuchstabe, „ß“ als „s“. Apostroph und Bindestrich ergeben
 * FOLD_SKIP, alles andere FOLD_INVALID.
 */
export function foldChar(code: number): number {
  if (code >= CODE_LOWER_A && code <= CODE_LOWER_Z) {
    return code - CODE_LOWER_A;
  }
  if (code >= CODE_UPPER_A && code <= CODE_UPPER_Z) {
    return code - CODE_UPPER_A;
  }
  if (code === 39 || code === 0x2019 || code === 45) {
    return FOLD_SKIP;
  }
  const at: number = FOLD_FROM.indexOf(String.fromCharCode(code));
  if (at >= 0) {
    return FOLD_TO.charCodeAt(at) - CODE_LOWER_A;
  }
  return FOLD_INVALID;
}

/**
 * Schreibt die Tastencodes eines Wortes nach out (ab Stelle at), doppelte Buchstaben hintereinander zusammengefasst
 * („heute“ → h e u t e, „kann“ → k a n). Gibt die Anzahl geschriebener Buchstaben zurück, -1 wenn das Wort sich nicht
 * wischen lässt (Sonderzeichen, zu lang) und 0 bis MIN_KEYS-1, wenn es zu kurz ist (dann gehört es nicht in den Index).
 * out muss ab at mindestens so viele Plätze haben wie das Wort Zeichen.
 */
export function foldInto(word: string, out: Uint8Array, at: number): number {
  let written: number = 0;
  for (let i: number = 0; i < word.length; i++) {
    const code: number = foldChar(word.charCodeAt(i));
    if (code === FOLD_SKIP) {
      continue;
    }
    if (code === FOLD_INVALID) {
      return -1;
    }
    if (written > 0 && out[at + written - 1] === code) {
      continue;
    }
    if (written >= MAX_WORD_LETTERS) {
      return -1;
    }
    out[at + written] = code;
    written++;
  }
  return written;
}

/** Die Tastencodes eines Wortes als Liste; undefined, wenn es sich nicht wischen lässt oder zu kurz ist. */
export function foldWord(word: string): number[] | undefined {
  const scratch: Uint8Array = new Uint8Array(word.length + 1);
  const n: number = foldInto(word, scratch, 0);
  if (n < MIN_KEYS) {
    return undefined;
  }
  const out: number[] = [];
  for (let i: number = 0; i < n; i++) {
    out.push(scratch[i]);
  }
  return out;
}

/** Der Buchstabe zu einem Tastencode („a“ bis „z“). */
export function letterOf(code: number): string {
  return String.fromCharCode(CODE_LOWER_A + code);
}
