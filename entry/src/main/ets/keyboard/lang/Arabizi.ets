import { Safe } from '../guard/Safe';
import { AutocorrectLevel } from '../predict/AutocorrectLevel';
import { Dictionary } from '../predict/Dictionary';
import { TranslitPart } from './Arabic';
import { ArabiziLexicon, LexiconEntry } from './ArabiziLexicon';

/**
 * Worterkennung der Umschrift (Teil 58). Wer „shukran“ tippt, meint شكرا. Die Buchstabenumschrift allein liefert شوكران; hier
 * wird aus dem getippten Wort das gemeinte arabische Wort gesucht:
 *  1. in der eingebauten Wortliste (häufige Wörter samt Umgangssprache), erst genau, dann nur nach den Konsonanten;
 *  2. im arabischen Wörterbuch: Es wird nach dem Gerüst der Konsonanten gesucht (Vokale und schwache Buchstaben zählen
 *     nicht) und jeder Treffer nach der Passung der getippten Buchstaben und der Häufigkeit des Wortes bewertet.
 */

const INF: number = 1000;
/** Gewicht der Wortfrequenz (Logarithmus) gegenüber den Kosten der Schreibung. */
const FREQUENCY_WEIGHT: number = 0.7;
/** Höchste Kosten, bei denen ein Wörterbuchwort noch als Schreibung des getippten Wortes gilt. */
const MAX_COST: number = 3.5;
/**
 * Wann ein Wort des Wörterbuchs das getippte ersetzt, ohne dass der Nutzer wählt: Die Kosten der Schreibung müssen klein sein
 * und die Bewertung muss deutlich vor dem zweitbesten Wort und vor der reinen Umschrift liegen (ist diese schon ein Wort,
 * muss der Abstand größer sein). Bei „stark“ gelten die lockeren Werte, bei „mild“ ersetzt das Wörterbuch nie.
 */
const AUTO_COST_UNKNOWN: number = 1.3;
const AUTO_COST_KNOWN: number = 0.8;
const AUTO_MARGIN_UNKNOWN: number = 0.8;
const AUTO_MARGIN_KNOWN: number = 2.5;
const EAGER_RELIEF: number = 0.4;
/** So viele Treffer eines Gerüsts werden höchstens bewertet (die häufigsten). */
const MAX_CANDIDATES: number = 800;
const MAX_HITS: number = 6;
const MAX_SKELETONS: number = 48;
const ENTRY_SCALE: number = 262144;
/**
 * Der Index wird in Zeitscheiben aufgebaut: Jede Scheibe arbeitet höchstens so viele Millisekunden und lässt danach die
 * Eingabe zu Wort kommen. Wörter je Scheibe zu zählen genügte nicht: Auf dem Telefon dauert dasselbe Stück ein Vielfaches
 * der Zeit am Rechner, und ein Block von mehreren Sekunden lässt das System die Tastatur beenden.
 */
const INDEX_SLICE_MS: number = 10;
const INDEX_PAUSE_MS: number = 8;
const INDEX_WORDS_PER_CHECK: number = 40;
/** So lange darf die Suche im Wörterbuch für ein getipptes Wort höchstens dauern; danach zählt, was gefunden ist. */
const SEARCH_BUDGET_MS: number = 40;

export const SOURCE_EXACT: number = 0;
export const SOURCE_BLIND: number = 1;
export const SOURCE_DICTIONARY: number = 2;
export const SOURCE_PREFIX: number = 3;

/** Ein Vorschlag: das arabische Wort, seine Bewertung und woher es stammt. */
export class ArabiziHit {
  readonly text: string;
  readonly score: number;
  readonly cost: number;
  readonly source: number;

  constructor(text: string, score: number, cost: number, source: number) {
    this.text = text;
    this.score = score;
    this.cost = cost;
    this.source = source;
  }
}

/** Die Vorschläge zu einem getippten Wort, der beste zuerst; applies: Das Wort darf ohne Rückfrage ersetzt werden. */
export class ArabiziResult {
  readonly hits: ArabiziHit[];
  readonly applies: boolean;

  constructor(hits: ArabiziHit[], applies: boolean) {
    this.hits = hits;
    this.applies = applies;
  }
}

// --- Die getippten Buchstaben ---------------------------------------------------------------------------------------

/**
 * Welche arabischen Buchstaben ein getipptes Zeichen (oder Zeichenfolge) darstellen kann, mit den Kosten in Zehnteln:
 * Erst die Bezeichnung, dann die Buchstaben, jeweils mit den Kosten dahinter (ohne Zahl: 0). Kleine Kosten sind die übliche
 * Schreibung, große die seltene. Ein „^“ steht für die Umschalttaste (emphatische Buchstaben, Hamza).
 */
const TOKEN_SPEC: string[] = [
  'b', 'ب',
  'p', 'ب3',
  't', 'ت ط2 ث9',
  '^t', 'ط ت7',
  'th', 'ث ذ8 ظ12 ت12',
  'j', 'ج',
  'g', 'غ3 ج5 ق8 ك12',
  'h', 'ه ح2 ة2',
  '^h', 'ح ه9',
  'kh', 'خ',
  'x', 'خ2',
  'd', 'د ض2 ذ8',
  '^d', 'ض د7',
  'dh', 'ذ ظ4 د10 ض14 ز12',
  'r', 'ر',
  'z', 'ز ظ3 ذ7',
  '^z', 'ظ ز6 ذ9',
  's', 'س ص2 ث10',
  '^s', 'ص س7',
  'sh', 'ش',
  'gh', 'غ',
  'f', 'ف',
  'q', 'ق ك12',
  'k', 'ك ق8',
  '^k', 'ق ك6',
  'c', 'ك3 ق10 س10',
  'l', 'ل',
  'm', 'م',
  'n', 'ن',
  'w', 'و ؤ3',
  'y', 'ي ى1 ئ3',
  'a', 'ا أ1 آ4 ع4 ى1 ة ه4 ء4 إ5 ئ8 ؤ8',
  'e', 'ي2 ة ع4 ا5 إ4 ئ3 ه4 ء4 ى3',
  'i', 'ي إ1 ع4 ئ3 ى3 ا9',
  'o', 'و ع4 ؤ3',
  'u', 'و ع4 ؤ3',
  'aa', 'ا آ1 ع3 أ3 ى2',
  'ee', 'ي ى3',
  'ii', 'ي',
  'oo', 'و',
  'uu', 'و',
  '3', 'ع ء6',
  '^a', 'أ إ3 ا5 آ4 ء6',
  '^e', 'ء ئ3 أ8',
  '^i', 'ئ إ3 ي5',
  '^o', 'ؤ و6',
  '^y', 'ى ي3'
];

/** Bezeichnungen, die keinen festen Konsonanten tragen (Vokale, w, y, ع): Sie fehlen im Gerüst. */
const WEAK_TOKENS: string[] = ['a', 'e', 'i', 'o', 'u', 'aa', 'ee', 'ii', 'oo', 'uu', 'w', 'y', '3', '^a', '^e', '^i', '^o', '^y'];
const SHORT_VOWELS: string[] = ['a', 'e', 'i', 'o', 'u'];
const LONG_VOWELS: string[] = ['aa', 'ee', 'ii', 'oo', 'uu'];
/** Konsonanten, die sich an ein vorangehendes „al“ angleichen (Sonnenbuchstaben); getippt als Doppelbuchstabe. */
const SUN_TOKENS: string[] = ['t', '^t', 'th', 'd', '^d', 'dh', 'r', 'z', '^z', 's', '^s', 'sh', 'n', 'l'];

/** Zeichen des Wörterbuchs und das Konsonantengerüst, zu dem sie gehören (kein Eintrag: schwach). */
const SKELETON_CLASS: string[] = [
  'ب', 'b', 'ت', 't', 'ط', 't', 'ث', 'c', 'ج', 'j', 'ح', 'h', 'ه', 'h', 'خ', 'x', 'د', 'd', 'ض', 'd', 'ذ', 'd',
  'ر', 'r', 'ز', 'z', 'ظ', 'z', 'س', 's', 'ص', 's', 'ش', 'S', 'غ', 'g', 'ف', 'f', 'ق', 'k', 'ك', 'k', 'ل', 'l',
  'م', 'm', 'ن', 'n'
];
const WEAK_LETTERS: string = 'اأإآٱوؤيىئءعة';

function classOf(letter: string): string {
  for (let i: number = 0; i + 1 < SKELETON_CLASS.length; i += 2) {
    if (SKELETON_CLASS[i] === letter) {
      return SKELETON_CLASS[i + 1];
    }
  }
  return '';
}

/** Eine getippte Taste (oder Tastenfolge wie „sh“): ihre möglichen arabischen Buchstaben und deren Kosten. */
class Tok {
  readonly name: string;
  readonly letters: string[];
  readonly costs: number[];
  readonly weak: boolean;
  readonly skip: number;
  /** Der Buchstabe wurde doppelt getippt (Verdopplung): für den Artikel vor Sonnenbuchstaben. */
  doubled: boolean = false;

  constructor(name: string, letters: string[], costs: number[]) {
    this.name = name;
    this.letters = letters;
    this.costs = costs;
    this.weak = WEAK_TOKENS.includes(name);
    this.skip = Tok.skipOf(name);
  }

  private static skipOf(name: string): number {
    if (name === 'a') {
      return 0.3;
    }
    if (SHORT_VOWELS.includes(name)) {
      return 0.5;
    }
    if (LONG_VOWELS.includes(name)) {
      return 0.7;
    }
    if (name === 'w' || name === 'y') {
      return 0.9;
    }
    if (name === '3') {
      return 0.8;
    }
    if (WEAK_TOKENS.includes(name)) {
      return 0.6;
    }
    return 3.0;
  }

  copy(): Tok {
    return new Tok(this.name, this.letters, this.costs);
  }

  cost(letter: string): number {
    for (let i: number = 0; i < this.letters.length; i++) {
      if (this.letters[i] === letter) {
        return this.costs[i];
      }
    }
    return INF;
  }

  /** Die Konsonantengerüste, für die dieses Zeichen stehen kann (nur die nicht allzu seltenen Buchstaben). */
  classes(): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < this.letters.length; i++) {
      if (this.costs[i] <= 1.2) {
        const c: string = classOf(this.letters[i]);
        if (c.length > 0 && !out.includes(c)) {
          out.push(c);
        }
      }
    }
    return out;
  }
}

class TokenTable {
  private static table: Map<string, Tok> = new Map<string, Tok>();
  private static ready: boolean = false;

  static get(name: string): Tok | undefined {
    if (!TokenTable.ready) {
      TokenTable.ready = true;
      for (let i: number = 0; i + 1 < TOKEN_SPEC.length; i += 2) {
        TokenTable.table.set(TOKEN_SPEC[i], TokenTable.parse(TOKEN_SPEC[i], TOKEN_SPEC[i + 1]));
      }
    }
    const tok: Tok | undefined = TokenTable.table.get(name);
    return tok === undefined ? undefined : tok.copy();
  }

  private static parse(name: string, spec: string): Tok {
    const letters: string[] = [];
    const costs: number[] = [];
    const items: string[] = spec.split(' ');
    for (let i: number = 0; i < items.length; i++) {
      const item: string = items[i];
      let end: number = item.length;
      while (end > 0 && item.charCodeAt(end - 1) >= 48 && item.charCodeAt(end - 1) <= 57) {
        end--;
      }
      letters.push(item.substring(0, end));
      costs.push(end === item.length ? 0 : parseInt(item.substring(end), 10) / 10);
    }
    return new Tok(name, letters, costs);
  }
}

/** Die Bezeichnungen der Tasten eines getippten Wortes (aus den Schritten der Umschrift). */
function tokenNames(parts: TranslitPart[]): string[] {
  const names: string[] = [];
  for (let i: number = 0; i < parts.length; i++) {
    const latin: string = parts[i].latin;
    if (latin.length === 2 && latin.charAt(0) === '^') {
      names.push(latin);
      continue;
    }
    switch (latin) {
      case 'sch':
        names.push('sh');
        break;
      case 'ch':
        names.push('kh');
        break;
      case 'ph':
        names.push('f');
        break;
      case 'ck':
        names.push('k');
        break;
      case 'qu':
        names.push('q');
        names.push('u');
        break;
      case 'dsch':
      case 'tsch':
        names.push('j');
        break;
      case 'ä':
        names.push('3');
        break;
      case 'ö':
        names.push('gh');
        break;
      case 'ü':
        names.push('kh');
        break;
      case 'ß':
        names.push('^s');
        break;
      case 'v':
        names.push('f');
        break;
      default:
        names.push(latin);
        break;
    }
  }
  return names;
}

function tokensOf(parts: TranslitPart[]): Tok[] {
  const names: string[] = tokenNames(parts);
  const out: Tok[] = [];
  for (let i: number = 0; i < names.length; i++) {
    const tok: Tok | undefined = TokenTable.get(names[i]);
    if (tok === undefined) {
      continue;
    }
    const last: Tok | undefined = out.length > 0 ? out[out.length - 1] : undefined;
    if (last !== undefined && last.name === tok.name && !tok.weak) {
      // Derselbe Konsonant noch einmal: eine Verdopplung, kein zweiter Buchstabe.
      last.doubled = true;
      continue;
    }
    out.push(tok);
  }
  return out;
}

// --- Das Gerüst -------------------------------------------------------------------------------------------------------

function pushClass(out: string[], c: string): void {
  if (out.length === 0 || out[out.length - 1] !== c) {
    out.push(c);
  }
}

/** Das Konsonantengerüst eines arabischen Wortes; leer, wenn es Zeichen enthält, die nicht zu einem Wort gehören. */
export function skeletonOf(word: string): string {
  const out: string[] = [];
  const last: number = word.length - 1;
  for (let i: number = 0; i <= last; i++) {
    const c: string = word.charAt(i);
    if (WEAK_LETTERS.includes(c)) {
      continue;
    }
    const cls: string = classOf(c);
    if (cls.length === 0) {
      return '';
    }
    // Ein ه am Ende ist meist stumm (مدرسه, الله) und fehlt im Gerüst.
    if (c === 'ه' && i === last && i > 0) {
      continue;
    }
    pushClass(out, cls);
  }
  return out.join('');
}

/** Alle Gerüste, die zu den getippten Zeichen passen können (mehrdeutige Buchstaben, stummes h, Tanwin, Artikel). */
function typedSkeletons(tokens: Tok[]): string[] {
  const strong: Tok[] = [];
  for (let i: number = 0; i < tokens.length; i++) {
    if (!tokens[i].weak) {
      strong.push(tokens[i]);
    }
  }
  const variants: Tok[][] = [strong];
  if (strong.length > 1 && strong[strong.length - 1].name === 'h') {
    variants.push(strong.slice(0, strong.length - 1));
  }
  if (tokens.length >= 3 && tokens[tokens.length - 1].name === 'n' &&
    (tokens[tokens.length - 2].name === 'a' || tokens[tokens.length - 2].name === 'aa')) {
    // „shukran“: Das n ist das Tanwin (شكرا).
    variants.push(strong.slice(0, strong.length - 1));
  }
  const withArticle: boolean = tokens.length >= 3 && (tokens[0].name === 'a' || tokens[0].name === 'e' ||
    tokens[0].name === 'i') && tokens[1].doubled && SUN_TOKENS.includes(tokens[1].name);
  let out: string[] = [];
  for (let v: number = 0; v < variants.length; v++) {
    out = expand(variants[v], out, '');
    if (withArticle) {
      out = expand(variants[v], out, 'l');
    }
  }
  return out;
}

function expand(strong: Tok[], out: string[], prefix: string): string[] {
  let current: string[] = [prefix];
  for (let i: number = 0; i < strong.length; i++) {
    const classes: string[] = strong[i].classes();
    if (classes.length === 0) {
      continue;
    }
    const next: string[] = [];
    for (let a: number = 0; a < current.length; a++) {
      for (let b: number = 0; b < classes.length; b++) {
        const base: string = current[a];
        // Gleiche Gerüstbuchstaben hintereinander gelten als einer.
        const joined: string = base.length > 0 && base.charAt(base.length - 1) === classes[b] ? base : base + classes[b];
        if (!next.includes(joined) && next.length < MAX_SKELETONS) {
          next.push(joined);
        }
      }
    }
    current = next;
  }
  for (let i: number = 0; i < current.length; i++) {
    if (current[i].length > 0 && !out.includes(current[i])) {
      out.push(current[i]);
    }
  }
  return out;
}

// --- Passung eines getippten Wortes zu einem arabischen Wort ----------------------------------------------------------------

/** Kosten, einen arabischen Buchstaben nicht getippt zu haben. */
function skipLetter(word: string, j: number): number {
  const c: string = word.charAt(j);
  if (j > 0 && word.charAt(j - 1) === c) {
    return 0.2;
  }
  const atEnd: boolean = j === word.length - 1;
  switch (c) {
    case 'ا':
      return j === 0 ? 0.5 : (atEnd ? 0.7 : 0.9);
    case 'أ':
    case 'إ':
    case 'آ':
    case 'ء':
    case 'ٱ':
      return 0.3;
    case 'ؤ':
    case 'ئ':
    case 'ى':
      return 0.5;
    case 'ع':
      return 0.45;
    case 'و':
    case 'ي':
      return 0.9;
    case 'ة':
      return 0.5;
    case 'ه':
      return atEnd ? 0.6 : 3.0;
    default:
      return 3.0;
  }
}

/** Kosten, wenn die Taste tok keinen Buchstaben ergibt (kurze Vokale schreibt das Arabische nicht). */
function skipToken(tokens: Tok[], index: number, word: string, atCorner: boolean): number {
  const tok: Tok = tokens[index];
  if (atCorner && index === tokens.length - 1) {
    const last: string = word.charAt(word.length - 1);
    if (tok.name === 'n' && index > 0 && (tokens[index - 1].name === 'a' || tokens[index - 1].name === 'aa') &&
      (last === 'ا' || last === 'ى')) {
      return 0.5;
    }
    if (tok.name === 'h' && index > 0) {
      return 0.6;
    }
  }
  return tok.skip;
}

function letterCost(tok: Tok, letter: string, atEnd: boolean): number {
  const base: number = tok.cost(letter);
  if (base >= INF) {
    return INF;
  }
  if ((letter === 'ة' || letter === 'ى') && !atEnd) {
    return INF;
  }
  if (letter === 'ه' && tok.weak && !atEnd) {
    return INF;
  }
  return base;
}

/** Zwei Zeilen für die Rechnung, damit nicht für jedes Wort neue Felder entstehen. */
class AlignRows {
  a: number[] = [];
  b: number[] = [];

  constructor() {
    for (let i: number = 0; i < 40; i++) {
      this.a.push(0);
      this.b.push(0);
    }
  }
}

/** Geringste Kosten, mit denen die getippten Tasten das arabische Wort schreiben (Editierabstand mit eigenen Kosten). */
function alignCost(tokens: Tok[], word: string, rows: AlignRows): number {
  const n: number = tokens.length;
  const m: number = word.length;
  if (m + 1 > rows.a.length) {
    return INF;
  }
  let prev: number[] = rows.a;
  let cur: number[] = rows.b;
  prev[0] = 0;
  for (let j: number = 1; j <= m; j++) {
    prev[j] = prev[j - 1] + skipLetter(word, j - 1);
  }
  for (let i: number = 1; i <= n; i++) {
    const tok: Tok = tokens[i - 1];
    cur[0] = prev[0] + skipToken(tokens, i - 1, word, i === n && m === 0);
    for (let j: number = 1; j <= m; j++) {
      let best: number = prev[j] + skipToken(tokens, i - 1, word, i === n && j === m);
      const left: number = cur[j - 1] + skipLetter(word, j - 1);
      if (left < best) {
        best = left;
      }
      const c: number = letterCost(tok, word.charAt(j - 1), j === m);
      if (c < INF) {
        const diagonal: number = prev[j - 1] + c;
        if (diagonal < best) {
          best = diagonal;
        }
      }
      cur[j] = best;
    }
    const swap: number[] = prev;
    prev = cur;
    cur = swap;
  }
  return prev[m];
}

// --- Index über das arabische Wörterbuch ---------------------------------------------------------------------------------------

function hashOf(text: string): number {
  let h: number = 2166136261;
  for (let i: number = 0; i < text.length; i++) {
    h = Math.imul(h ^ text.charCodeAt(i), 16777619) >>> 0;
  }
  return h;
}

/**
 * Sortierte Liste (Prüfsumme des Gerüsts, Wortnummer) über alle Wörter des Wörterbuchs. Aufgebaut in Stücken, damit
 * die Tastatur dabei nicht stockt.
 */
export class ArabiziIndex {
  readonly dict: Dictionary;
  private entries: Float64Array;
  private count: number = 0;
  private next: number = 0;
  private done: boolean = false;

  constructor(dict: Dictionary) {
    this.dict = dict;
    this.entries = new Float64Array(Math.min(dict.size, ENTRY_SCALE - 1));
  }

  isReady(): boolean {
    return this.done;
  }

  /** Verarbeitet bis zu budget weitere Wörter; Ergebnis: wahr, wenn der Index fertig ist. */
  build(budget: number): boolean {
    if (this.done) {
      return true;
    }
    const limit: number = Math.min(this.dict.size, ENTRY_SCALE - 1);
    const stop: number = Math.min(limit, this.next + budget);
    while (this.next < stop) {
      this.addNext();
    }
    return this.finish(limit);
  }

  /** Verarbeitet Wörter, bis ms Millisekunden verbraucht sind; Ergebnis: wahr, wenn der Index fertig ist. */
  buildFor(ms: number): boolean {
    if (this.done) {
      return true;
    }
    const limit: number = Math.min(this.dict.size, ENTRY_SCALE - 1);
    const started: number = Date.now();
    while (this.next < limit) {
      const stop: number = Math.min(limit, this.next + INDEX_WORDS_PER_CHECK);
      while (this.next < stop) {
        this.addNext();
      }
      if (Date.now() - started >= ms) {
        break;
      }
    }
    return this.finish(limit);
  }

  private addNext(): void {
    const skeleton: string = skeletonOf(this.dict.form(this.next));
    if (skeleton.length > 0) {
      this.entries[this.count] = hashOf(skeleton) * ENTRY_SCALE + this.next;
      this.count++;
    }
    this.next++;
  }

  /** Ist alles verarbeitet, wird sortiert (ohne Vergleichsfunktion: die Standardordnung der Zahlenfelder ist aufsteigend und läuft im System). */
  private finish(limit: number): boolean {
    if (this.next >= limit) {
      const sorted: Float64Array = this.entries.slice(0, this.count);
      sorted.sort();
      this.entries = sorted;
      this.done = true;
    }
    return this.done;
  }

  /** Hängt die Nummern aller Wörter mit diesem Gerüst an out an. */
  collect(skeleton: string, out: number[]): void {
    if (!this.done) {
      return;
    }
    const h: number = hashOf(skeleton);
    const from: number = h * ENTRY_SCALE;
    let low: number = 0;
    let high: number = this.entries.length;
    while (low < high) {
      const mid: number = (low + high) >> 1;
      if (this.entries[mid] < from) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    for (let i: number = low; i < this.entries.length && this.entries[i] < from + ENTRY_SCALE; i++) {
      const index: number = this.entries[i] - from;
      if (skeletonOf(this.dict.form(index)) === skeleton && !out.includes(index)) {
        out.push(index);
      }
    }
  }
}

// --- Umwandlung ---------------------------------------------------------------------------------------------------------------

function latinOf(parts: TranslitPart[]): string {
  let typed: string = '';
  for (let i: number = 0; i < parts.length; i++) {
    const latin: string = parts[i].latin;
    typed += latin.charAt(0) === '^' ? latin.substring(1) : latin;
  }
  return typed;
}

const REVERSE: string[] = [
  'ا', 'a', 'ب', 'b', 'ت', 't', 'ث', 'th', 'ج', 'j', 'ح', '^h', 'خ', 'kh', 'د', 'd', 'ذ', 'dh', 'ر', 'r', 'ز', 'z',
  'س', 's', 'ش', 'sh', 'ص', '^s', 'ض', '^d', 'ط', '^t', 'ظ', '^z', 'ع', '3', 'غ', 'gh', 'ف', 'f', 'ق', 'q', 'ك', 'k',
  'ل', 'l', 'م', 'm', 'ن', 'n', 'ه', 'h', 'و', 'w', 'ي', 'y', 'ء', '^e', 'أ', '^a', 'إ', '^a', 'آ', 'aa', 'ؤ', '^o',
  'ئ', '^i', 'ى', '^y', 'ة', 'a'
];

/**
 * Die Tasten, die zu einem arabischen Text gehören könnten: für Wörter, deren Tippen nicht mitgeschrieben ist (der Cursor
 * wurde gesetzt, das Wort stammt aus einer Alternativenleiste). Ohne Vokale, aber mit dem Gerüst.
 */
export function partsFromArabic(text: string): TranslitPart[] {
  const parts: TranslitPart[] = [];
  for (let i: number = 0; i < text.length; i++) {
    const c: string = text.charAt(i);
    let latin: string = '';
    for (let k: number = 0; k + 1 < REVERSE.length; k += 2) {
      if (REVERSE[k] === c) {
        latin = REVERSE[k + 1];
        break;
      }
    }
    if (latin.length === 0) {
      return [];
    }
    parts.push(new TranslitPart(latin, c, false));
  }
  return parts;
}

/** Die Umwandlung eines getippten Wortes und der Index, auf dem sie beruht. */
export class ArabiziSession {
  private index: ArabiziIndex | undefined = undefined;
  private slicing: boolean = false;

  /** Startet (falls nötig) den Aufbau des Index für dieses Wörterbuch in kleinen Stücken. */
  prepare(dict: Dictionary | undefined): void {
    if (dict === undefined) {
      return;
    }
    if (this.index === undefined || this.index.dict !== dict) {
      this.index = new ArabiziIndex(dict);
      this.slicing = false;
    }
    if (!this.index.isReady() && !this.slicing) {
      this.slicing = true;
      this.slice(this.index);
    }
  }

  private slice(index: ArabiziIndex): void {
    Safe.later('Umschrift-Index', (): void => {
      if (this.index !== index) {
        return;
      }
      if (index.buildFor(INDEX_SLICE_MS)) {
        this.slicing = false;
      } else {
        this.slice(index);
      }
    }, INDEX_PAUSE_MS);
  }

  /** Baut den Index ohne Pause fertig (für Tests und Werkzeuge). */
  buildNow(dict: Dictionary): void {
    this.index = new ArabiziIndex(dict);
    this.index.build(dict.size + 1);
  }

  isReady(dict: Dictionary | undefined): boolean {
    return dict !== undefined && this.index !== undefined && this.index.dict === dict && this.index.isReady();
  }

  /**
   * Die Vorschläge für ein getipptes Wort, der beste zuerst: genaue Treffer der Wortliste, dann Wörter des Wörterbuchs nach
   * Bewertung, dann Wörter der Wortliste, die sich nur in den Vokalen unterscheiden, dann Ergänzungen. dict kann fehlen
   * (dann gibt es nur die Wortliste). rawFrequency: Häufigkeit der reinen Umschrift Buchstabe für Buchstabe als Wort (0:
   * kein Wort); ist sie selbst ein Wort, ersetzt das Wörterbuch sie nur bei deutlichem Abstand.
   */
  convert(parts: TranslitPart[], dict: Dictionary | undefined, level: AutocorrectLevel, rawFrequency: number):
    ArabiziResult {
    const typed: string = latinOf(parts);
    const hits: ArabiziHit[] = [];
    if (typed.length === 0) {
      return new ArabiziResult(hits, false);
    }
    const exact: LexiconEntry[] = ArabiziLexicon.exactOf(typed);
    for (let i: number = 0; i < exact.length && hits.length < MAX_HITS; i++) {
      hits.push(new ArabiziHit(exact[i].arabic, 100 - i, 0, SOURCE_EXACT));
    }
    const found: ArabiziHit[] = this.fromDictionary(parts, dict);
    for (let i: number = 0; i < found.length && hits.length < MAX_HITS; i++) {
      if (!ArabiziSession.has(hits, found[i].text)) {
        hits.push(found[i]);
      }
    }
    const blind: LexiconEntry[] = ArabiziLexicon.blindOf(typed);
    for (let i: number = 0; i < blind.length && hits.length < MAX_HITS; i++) {
      if (!ArabiziSession.has(hits, blind[i].arabic)) {
        hits.push(new ArabiziHit(blind[i].arabic, 0, 0.5, SOURCE_BLIND));
      }
    }
    if (hits.length < 3) {
      const more: LexiconEntry[] = ArabiziLexicon.completionsOf(typed, 3);
      for (let i: number = 0; i < more.length && hits.length < 3; i++) {
        if (!ArabiziSession.has(hits, more[i].arabic)) {
          hits.push(new ArabiziHit(more[i].arabic, 0, 0, SOURCE_PREFIX));
        }
      }
    }
    return new ArabiziResult(hits, ArabiziSession.decide(hits, level, rawFrequency));
  }

  private static has(hits: ArabiziHit[], text: string): boolean {
    for (let i: number = 0; i < hits.length; i++) {
      if (hits[i].text === text) {
        return true;
      }
    }
    return false;
  }

  /** Darf das beste Wort das getippte ersetzen, ohne dass der Nutzer wählt? */
  private static decide(hits: ArabiziHit[], level: AutocorrectLevel, rawFrequency: number): boolean {
    if (hits.length === 0 || level === AutocorrectLevel.OFF) {
      return false;
    }
    const best: ArabiziHit = hits[0];
    if (best.source === SOURCE_EXACT) {
      return true;
    }
    if (best.source !== SOURCE_DICTIONARY || level === AutocorrectLevel.MILD) {
      return false;
    }
    const known: boolean = rawFrequency > 0;
    const relief: number = level === AutocorrectLevel.STRONG ? EAGER_RELIEF : 0;
    if (best.cost > (known ? AUTO_COST_KNOWN : AUTO_COST_UNKNOWN)) {
      return false;
    }
    let rival: number = known ? FREQUENCY_WEIGHT * Math.log(1 + rawFrequency) : -INF;
    if (hits.length > 1 && hits[1].source === SOURCE_DICTIONARY && hits[1].score > rival) {
      rival = hits[1].score;
    }
    return best.score - rival >= (known ? AUTO_MARGIN_KNOWN : AUTO_MARGIN_UNKNOWN) - relief;
  }

  /** Wörter des Wörterbuchs, deren Konsonanten zu den getippten passen, nach Bewertung geordnet (höchstens drei). */
  private fromDictionary(parts: TranslitPart[], dict: Dictionary | undefined): ArabiziHit[] {
    const out: ArabiziHit[] = [];
    if (dict === undefined || this.index === undefined || this.index.dict !== dict || !this.index.isReady()) {
      return out;
    }
    const tokens: Tok[] = tokensOf(parts);
    if (tokens.length === 0) {
      return out;
    }
    const started: number = Date.now();
    const skeletons: string[] = typedSkeletons(tokens);
    const candidates: number[] = [];
    for (let i: number = 0; i < skeletons.length; i++) {
      this.index.collect(skeletons[i], candidates);
      if (Date.now() - started > SEARCH_BUDGET_MS) {
        break;
      }
    }
    let pool: number[] = candidates;
    if (pool.length > MAX_CANDIDATES) {
      pool = pool.slice().sort((a: number, b: number): number => dict.frequency(b) - dict.frequency(a))
        .slice(0, MAX_CANDIDATES);
    }
    const rows: AlignRows = new AlignRows();
    const scored: ArabiziHit[] = [];
    for (let i: number = 0; i < pool.length; i++) {
      if ((i & 15) === 15 && Date.now() - started > SEARCH_BUDGET_MS) {
        break;
      }
      const word: string = dict.form(pool[i]);
      const cost: number = alignCost(tokens, word, rows);
      if (cost <= MAX_COST) {
        scored.push(new ArabiziHit(word, FREQUENCY_WEIGHT * Math.log(1 + dict.frequency(pool[i])) - cost, cost,
          SOURCE_DICTIONARY));
      }
    }
    scored.sort((a: ArabiziHit, b: ArabiziHit): number => b.score - a.score);
    for (let i: number = 0; i < scored.length && out.length < 3; i++) {
      out.push(scored[i]);
    }
    return out;
  }
}
