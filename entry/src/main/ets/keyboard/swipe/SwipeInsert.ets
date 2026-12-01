import { ShiftMode } from '../KeyboardState';
import { capitalizeFirst } from '../predict/Dictionary';
import { Suggestion, SuggestionKind } from '../predict/Suggester';
import { isWordChar } from '../TextRules';
import { SwipeCandidate, SwipeMatches } from './SwipeMatcher';

/** So viele Wörter stehen nach einem Wischen in der Leiste: das eingefügte (Mitte) und zwei Alternativen. */
export const SWIPE_CHOICES: number = 3;

/**
 * Hinter diesen Zeichen steht ein gewischtes Wort mit einem Leerzeichen Abstand: Satzzeichen, die ein Wort oder
 * einen Satz beenden, schließende Klammern und das Prozentzeichen. Hinter Anführungszeichen bleibt der Abstand weg,
 * weil sich öffnende und schließende nicht unterscheiden lassen (ein Leerzeichen zu wenig tippt man schneller nach
 * als eines zu viel zu löschen).
 */
const SEPARATING_CHARS: string = '.,!?;:)]}…%';

/** Was vor dem gewischten Wort stehen muss, damit es nicht am Wort davor klebt. */
export class SwipeLead {
  /** Das einzufügende Zeichen: leer oder ein Leerzeichen. */
  readonly text: string;
  /** Der Text endet in einem Wort (auch angefangen, auch eine Zahl): das wird vor dem Einfügen abgeschlossen. */
  readonly afterWord: boolean;

  constructor(text: string, afterWord: boolean) {
    this.text = text;
    this.afterWord = afterWord;
  }
}

const NO_LEAD: SwipeLead = new SwipeLead('', false);
const SPACE_LEAD: SwipeLead = new SwipeLead(' ', false);
const WORD_LEAD: SwipeLead = new SwipeLead(' ', true);

/**
 * Entscheidet nach dem Textende vor dem Cursor, ob dem gewischten Wort ein Leerzeichen vorangeht:
 * - leeres Feld, Leerzeichen, Tabulator oder Zeilenumbruch davor: nichts (der Abstand ist schon da),
 * - öffnende Klammer oder Anführungszeichen, Bindestrich, Schrägstrich, @, # und Ähnliches: nichts,
 * - ein Wort (auch ein angefangenes) oder eine Zahl davor: Leerzeichen, vorher wird das Wort abgeschlossen,
 * - ein Satzzeichen, das ein Wort oder einen Satz beendet: Leerzeichen.
 */
export function leadFor(tail: string): SwipeLead {
  if (tail.length === 0) {
    return NO_LEAD;
  }
  const code: number = tail.charCodeAt(tail.length - 1);
  if (code === 32 || code === 9 || code === 10 || code === 160) {
    return NO_LEAD;
  }
  if (isWordChar(code) || code === 39 || code === 0x2019) {
    return WORD_LEAD;
  }
  return SEPARATING_CHARS.includes(tail.charAt(tail.length - 1)) ? SPACE_LEAD : NO_LEAD;
}

/**
 * Die Schreibweise des gewischten Wortes: so wie im Wörterbuch („Haus“, „heute“); mit der Umschalttaste (auch
 * der automatischen am Satzanfang) mit großem Anfangsbuchstaben, mit Feststelltaste ganz in Großbuchstaben.
 */
export function casedWord(form: string, shift: ShiftMode): string {
  if (shift === ShiftMode.LOCK) {
    return form.toUpperCase();
  }
  return shift === ShiftMode.ONCE ? capitalizeFirst(form) : form;
}

/**
 * Die Wörter für die Leiste: der beste Kandidat zuerst (er wird eingefügt), dann die nächsten. Wörter, die nach der
 * Schreibweise gleich sind, zählen einmal. Ohne Kandidaten ist die Liste leer.
 */
export function buildChoices(matches: SwipeMatches, shift: ShiftMode): Suggestion[] {
  const out: Suggestion[] = [];
  const seen: Set<string> = new Set<string>();
  for (let i: number = 0; i < matches.list.length && out.length < SWIPE_CHOICES; i++) {
    const candidate: SwipeCandidate = matches.list[i];
    const text: string = casedWord(candidate.form, shift);
    if (text.length === 0 || seen.has(text)) {
      continue;
    }
    seen.add(text);
    out.push(new Suggestion(text, SuggestionKind.SWIPE, text.length, candidate.share));
  }
  return out;
}

/**
 * Das zuletzt gewischte Wort, solange es am Textende steht: Der Rückschritt nimmt es samt Leerzeichen zurück,
 * ein Tipp auf eine Alternative ersetzt es. Gelernt wird es erst, wenn der Nutzer weiterschreibt oder die
 * Alternative wählt, nicht schon beim Einfügen.
 */
export class SwipeRecord {
  /** Das eingefügte Wort, wie es im Feld steht (ohne Leerzeichen). */
  readonly text: string;
  /** Was vor dem Wort eingefügt wurde: leer oder ein Leerzeichen. */
  readonly lead: string;
  /** Schlüssel des Vorgängerwortes für die Wortpaare (leer, wenn es keines gibt; siehe WordContext.prevKey). */
  readonly prevKey: string;
  /** Das Wort steht nicht am Satzanfang (für das persönliche Wörterbuch). */
  readonly midSentence: boolean;
  /** Das eingefügte Wort an erster Stelle, danach die Alternativen. */
  readonly choices: Suggestion[];

  constructor(text: string, lead: string, prevKey: string, midSentence: boolean, choices: Suggestion[]) {
    this.text = text;
    this.lead = lead;
    this.prevKey = prevKey;
    this.midSentence = midSentence;
    this.choices = choices;
  }

  /** So muss das Textende aussehen, solange das Wort noch das zuletzt gewischte ist. */
  get tailText(): string {
    return this.lead + this.text + ' ';
  }
}
