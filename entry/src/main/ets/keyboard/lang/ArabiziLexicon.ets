import { ARABIZI_WORDS } from './ArabiziWords';

/** Ein Wort der eingebauten Liste: die arabische Schreibung und ihr Rang (kleiner = häufiger/wichtiger). */
export class LexiconEntry {
  readonly arabic: string;
  readonly rank: number;

  constructor(arabic: string, rank: number) {
    this.arabic = arabic;
    this.rank = rank;
  }
}

function replaceAll(text: string, from: string, to: string): string {
  return text.split(from).join(to);
}

function isVowelMark(c: string): boolean {
  return c === 'a' || c === 'e' || c === 'i' || c === 'o' || c === 'u';
}

/** Hängt c an, wenn es nicht schon das letzte Zeichen ist (gleiche Buchstaben hintereinander gelten als einer). */
function pushDistinct(out: string[], c: string): void {
  if (out.length === 0 || out[out.length - 1] !== c) {
    out.push(c);
  }
}

/**
 * Normalform einer getippten Schreibweise für den genauen Vergleich: Kleinbuchstaben, deutsche Schreibung (sch, ch, ck, ph)
 * auf die übliche Umschrift (sh, kh, k, f) gebracht, Diphthonge (ay, aw), lange Vokale als Großbuchstaben (A, I, U), e wie i,
 * o wie u. Verdoppelte Konsonanten bleiben verdoppelt (alla ist nicht ala), das „3“ (ع) bleibt erhalten.
 */
export function foldTyped(typed: string): string {
  let s: string = typed.toLowerCase();
  s = replaceAll(s, 'dsch', 'j');
  s = replaceAll(s, 'tsch', 'j');
  s = replaceAll(s, 'sch', 'sh');
  s = replaceAll(s, 'ch', 'kh');
  s = replaceAll(s, 'ph', 'f');
  s = replaceAll(s, 'ck', 'k');
  s = replaceAll(s, 'ä', '3');
  s = replaceAll(s, 'ö', 'gh');
  s = replaceAll(s, 'ü', 'kh');
  s = replaceAll(s, 'ß', 's');
  s = replaceAll(s, 'x', 'kh');
  s = replaceAll(s, 'v', 'f');
  s = replaceAll(s, 'p', 'b');
  s = replaceAll(s, 'c', 'k');
  s = replaceAll(s, '7', 'h');
  s = replaceAll(s, '5', 'kh');
  s = replaceAll(s, '2', '');
  s = replaceAll(s, '\'', '');
  s = replaceAll(s, 'ei', 'ay');
  s = replaceAll(s, 'ey', 'ay');
  s = replaceAll(s, 'ai', 'ay');
  s = replaceAll(s, 'au', 'aw');
  s = replaceAll(s, 'ou', 'oo');
  s = replaceAll(s, 'ie', 'ee');
  const out: string[] = [];
  let i: number = 0;
  while (i < s.length) {
    const c: string = s.charAt(i);
    if (!isVowelMark(c)) {
      out.push(c);
      i++;
      continue;
    }
    // Eine Folge gleichartiger Vokale: einer ist kurz, mehrere sind lang.
    const group: string = c === 'a' ? 'a' : (c === 'e' || c === 'i') ? 'i' : 'u';
    let run: number = 0;
    while (i < s.length && isVowelMark(s.charAt(i)) &&
      ((s.charAt(i) === 'a' ? 'a' : (s.charAt(i) === 'e' || s.charAt(i) === 'i') ? 'i' : 'u') === group)) {
      run++;
      i++;
    }
    out.push(run > 1 ? group.toUpperCase() : group);
  }
  return out.join('');
}

/**
 * Grobe Normalform: Vokale gelten alle als ein „a“, q wie k, Verdopplungen als einfacher Buchstabe, ein h am Ende nach Vokal
 * entfällt. Damit finden sich Schreibweisen, die sich nur in Vokalen und Verdopplung unterscheiden (kifak, kefek, keefak).
 */
export function foldBlind(key: string): string {
  const out: string[] = [];
  for (let i: number = 0; i < key.length; i++) {
    let c: string = key.charAt(i);
    if (c === 'A' || c === 'I' || c === 'U' || c === 'i' || c === 'u' || c === '3') {
      c = 'a';
    } else if (c === 'q') {
      c = 'k';
    }
    pushDistinct(out, c);
  }
  if (out.length > 2 && out[out.length - 1] === 'h' && out[out.length - 2] === 'a') {
    out.pop();
  }
  return out.join('');
}

function addTo(map: Map<string, LexiconEntry[]>, key: string, entry: LexiconEntry): void {
  const list: LexiconEntry[] | undefined = map.get(key);
  if (list === undefined) {
    map.set(key, [entry]);
    return;
  }
  for (let i: number = 0; i < list.length; i++) {
    if (list[i].arabic === entry.arabic) {
      return;
    }
  }
  list.push(entry);
}

/** Die eingebaute Wortliste der Umschrift, aufgebaut beim ersten Zugriff. */
export class ArabiziLexicon {
  private static built: boolean = false;
  private static exact: Map<string, LexiconEntry[]> = new Map<string, LexiconEntry[]>();
  private static blind: Map<string, LexiconEntry[]> = new Map<string, LexiconEntry[]>();
  private static prefixKeys: string[] = [];
  private static prefixEntries: LexiconEntry[] = [];
  private static count: number = 0;

  private static build(): void {
    if (ArabiziLexicon.built) {
      return;
    }
    ArabiziLexicon.built = true;
    for (let row: number = 0; row < ARABIZI_WORDS.length; row++) {
      const line: string = ARABIZI_WORDS[row];
      const bar: number = line.indexOf('|');
      if (bar <= 0 || bar === line.length - 1) {
        continue;
      }
      const entry: LexiconEntry = new LexiconEntry(line.substring(0, bar), row);
      const variants: string[] = line.substring(bar + 1).split(',');
      const seen: string[] = [];
      for (let i: number = 0; i < variants.length; i++) {
        if (variants[i].length === 0) {
          continue;
        }
        const key: string = foldTyped(variants[i]);
        if (key.length === 0 || seen.includes(key)) {
          continue;
        }
        seen.push(key);
        addTo(ArabiziLexicon.exact, key, entry);
        addTo(ArabiziLexicon.blind, foldBlind(key), entry);
        ArabiziLexicon.prefixKeys.push(key);
        ArabiziLexicon.prefixEntries.push(entry);
      }
      ArabiziLexicon.count++;
    }
  }

  /** Zahl der Wörter der Liste. */
  static size(): number {
    ArabiziLexicon.build();
    return ArabiziLexicon.count;
  }

  /** Wörter, deren Schreibweise genau so getippt wird (Rangfolge); leer, wenn es keines gibt. */
  static exactOf(typed: string): LexiconEntry[] {
    ArabiziLexicon.build();
    const list: LexiconEntry[] | undefined = ArabiziLexicon.exact.get(foldTyped(typed));
    return list === undefined ? [] : list;
  }

  /** Wörter, die sich nur in den Vokalen von der Eingabe unterscheiden. */
  static blindOf(typed: string): LexiconEntry[] {
    ArabiziLexicon.build();
    const list: LexiconEntry[] | undefined = ArabiziLexicon.blind.get(foldBlind(foldTyped(typed)));
    return list === undefined ? [] : list;
  }

  /** Wörter, deren Schreibweise mit der Eingabe anfängt und länger ist (für die Vorschlagsleiste). */
  static completionsOf(typed: string, limit: number): LexiconEntry[] {
    ArabiziLexicon.build();
    const key: string = foldTyped(typed);
    const out: LexiconEntry[] = [];
    if (key.length < 2) {
      return out;
    }
    for (let i: number = 0; i < ArabiziLexicon.prefixKeys.length; i++) {
      const candidate: string = ArabiziLexicon.prefixKeys[i];
      if (candidate.length > key.length && candidate.startsWith(key)) {
        const entry: LexiconEntry = ArabiziLexicon.prefixEntries[i];
        let known: boolean = false;
        for (let k: number = 0; k < out.length; k++) {
          if (out[k].arabic === entry.arabic) {
            known = true;
            break;
          }
        }
        if (!known) {
          out.push(entry);
        }
      }
    }
    out.sort((a: LexiconEntry, b: LexiconEntry): number => a.rank - b.rank);
    return out.length > limit ? out.slice(0, limit) : out;
  }
}
