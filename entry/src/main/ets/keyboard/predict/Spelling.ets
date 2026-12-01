/** Aufschläge und Grenzen der Ersatzschreibungen („ue“ für „ü“). */
const MAX_SITES: number = 4;
/** Ersatzschreibung → Buchstabe: wer keine Umlaute tippen kann oder will, schreibt „fuer“, „schoen“, „strasse“. */
const PLAIN: string[] = ['ue', 'oe', 'ae', 'ss'];
const LETTER: string[] = ['ü', 'ö', 'ä', 'ß'];

/** Ein Wort, in dem Ersatzschreibungen durch ihre Buchstaben ersetzt sind. */
export class SpellingVariant {
  /** Der Schlüssel mit den ersetzten Stellen (kleingeschrieben, wie das Wörterbuch). */
  readonly text: string;
  /** Wie viele Stellen ersetzt wurden. */
  readonly count: number;

  constructor(text: string, count: number) {
    this.text = text;
    this.count = count;
  }
}

class Site {
  readonly index: number;
  readonly pair: number;

  constructor(index: number, pair: number) {
    this.index = index;
    this.pair = pair;
  }
}

function pairAt(key: string, index: number): number {
  for (let p: number = 0; p < PLAIN.length; p++) {
    if (key.substring(index, index + 2) === PLAIN[p]) {
      // „qu“ ist nie ein Umlaut („quelle“, „frequenz“).
      if (p === 0 && index > 0 && key.charAt(index - 1) === 'q') {
        return -1;
      }
      return p;
    }
  }
  return -1;
}

/**
 * Alle Schreibweisen, die entstehen, wenn man eine oder mehrere „ue“, „oe“, „ae“ oder „ss“ des Schlüssels durch „ü“,
 * „ö“, „ä“ oder „ß“ ersetzt (höchstens vier Stellen; das Original gehört nicht dazu). Ohne solche Stellen ist die Liste leer.
 */
export function spellingVariants(key: string): SpellingVariant[] {
  const sites: Site[] = [];
  let i: number = 0;
  while (i < key.length - 1 && sites.length < MAX_SITES) {
    const pair: number = pairAt(key, i);
    if (pair >= 0) {
      sites.push(new Site(i, pair));
      i += 2;
    } else {
      i++;
    }
  }
  const out: SpellingVariant[] = [];
  const total: number = Math.pow(2, sites.length);
  for (let mask: number = 1; mask < total; mask++) {
    let text: string = '';
    let from: number = 0;
    let count: number = 0;
    for (let s: number = 0; s < sites.length; s++) {
      if (Math.floor(mask / Math.pow(2, s)) % 2 === 1) {
        text += key.substring(from, sites[s].index) + LETTER[sites[s].pair];
        from = sites[s].index + 2;
        count++;
      }
    }
    text += key.substring(from);
    out.push(new SpellingVariant(text, count));
  }
  return out;
}
