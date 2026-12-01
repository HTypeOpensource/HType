/**
 * Vereinfachung von Text für die Emoji-Suche: klein geschrieben, ohne Umlaute und Akzente (ä wird a, ß wird ss).
 * Dieselbe Regel hat tools/build_emoji.py für die Suchwörter der Datei angewendet; Eingabe und Datei müssen
 * gleich vereinfacht sein, damit „schön“, „schon“ und „schoen“-ähnliche Eingaben dieselben Wörter treffen.
 */
const FOLD_GROUPS: string[][] = [
  ['àáâãäåāăą', 'a'], ['çćč', 'c'], ['ďđð', 'd'], ['èéêëēėęě', 'e'], ['ğ', 'g'], ['ìíîïīįı', 'i'], ['ł', 'l'],
  ['ńñň', 'n'], ['òóôõöøōő', 'o'], ['ŕř', 'r'], ['śšş', 's'], ['ť', 't'], ['ùúûüūůűų', 'u'], ['ýÿ', 'y'],
  ['źżž', 'z'], ['ß', 'ss'], ['æ', 'ae'], ['œ', 'oe'], ['þ', 'th']
];

function buildFoldMap(): Map<string, string> {
  const map: Map<string, string> = new Map<string, string>();
  for (let g: number = 0; g < FOLD_GROUPS.length; g++) {
    const chars: string = FOLD_GROUPS[g][0];
    const target: string = FOLD_GROUPS[g][1];
    for (let i: number = 0; i < chars.length; i++) {
      map.set(chars.charAt(i), target);
    }
  }
  return map;
}

const FOLD_MAP: Map<string, string> = buildFoldMap();

/** Klein geschrieben und ohne Umlaute und Akzente. */
export function fold(text: string): string {
  const lower: string = text.toLowerCase();
  let out: string = '';
  for (let i: number = 0; i < lower.length; i++) {
    const ch: string = lower.charAt(i);
    const mapped: string | undefined = FOLD_MAP.get(ch);
    out += mapped === undefined ? ch : mapped;
  }
  return out;
}

function isWordCode(c: number): boolean {
  return (c >= 97 && c <= 122) || (c >= 48 && c <= 57);
}

/** Die Wörter eines Textes (nach fold), Trennzeichen sind alle Zeichen außer a–z und 0–9. */
export function foldWords(text: string): string[] {
  const folded: string = fold(text);
  const out: string[] = [];
  let start: number = -1;
  for (let i: number = 0; i <= folded.length; i++) {
    const inWord: boolean = i < folded.length && isWordCode(folded.charCodeAt(i));
    if (inWord && start < 0) {
      start = i;
    } else if (!inWord && start >= 0) {
      out.push(folded.substring(start, i));
      start = -1;
    }
  }
  return out;
}
