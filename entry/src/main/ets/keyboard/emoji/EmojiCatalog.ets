import { decodeUtf8 } from '../predict/Dictionary';
import { foldWords } from './EmojiText';

/** Kategorien der Emoji-Datei in der Reihenfolge der Datei (0 bis 8). Der Reiter „Zuletzt“ ist keine Kategorie. */
export enum EmojiCategory {
  SMILEYS = 0,
  PEOPLE = 1,
  NATURE = 2,
  FOOD = 3,
  TRAVEL = 4,
  ACTIVITIES = 5,
  OBJECTS = 6,
  SYMBOLS = 7,
  FLAGS = 8
}

/** Stand der Emoji-Datei: wird geladen, ist bereit oder war nicht lesbar. */
export enum EmojiStatus {
  LOADING = 0,
  READY = 1,
  FAILED = 2
}

export const EMOJI_CATEGORY_COUNT: number = 9;
/** Höchster Hautton (1 bis 5 sind die fünf Hauttöne, 0 ist die gelbe Grundform). */
export const EMOJI_TONE_MAX: number = 5;
/** Höchstens so viele Treffer liefert die Suche. */
export const EMOJI_SEARCH_LIMIT: number = 60;

const FILE_MARK: string = '#tasta-emoji';
const FILE_VERSION: string = '1';
const FIELD_COUNT: number = 6;
/** In der Vorlage steht „~“ an der Stelle des Hautton-Zeichens. */
const TONE_SLOT: string = '~';
const HIGH_SURROGATE: number = 0xD83C;
const FIRST_MODIFIER_LOW: number = 0xDFFB;

/** Das Hautton-Zeichen zu 1 (hell) bis 5 (dunkel). */
export function toneModifier(tone: number): string {
  return String.fromCharCode(HIGH_SURROGATE, FIRST_MODIFIER_LOW + tone - 1);
}

/** Die Vorlage mit dem gewählten Hautton; ohne Hautton (0) bleibt sie unverändert (dann gilt die Grundform). */
export function applyTone(template: string, tone: number): string {
  if (tone < 1 || tone > EMOJI_TONE_MAX) {
    return template;
  }
  return template.split(TONE_SLOT).join(toneModifier(tone));
}

/** Ein Emoji, wie die Oberfläche es zeigt: der Text mit dem eingestellten Hautton, dazu Grundform, Vorlage und Name. */
export class EmojiCell {
  readonly text: string;
  readonly base: string;
  /** Leer, wenn das Emoji keine Hauttöne kennt. */
  readonly template: string;
  readonly name: string;

  constructor(text: string, base: string, template: string, name: string) {
    this.text = text;
    this.base = base;
    this.template = template;
    this.name = name;
  }

  hasTones(): boolean {
    return this.template.length > 0;
  }
}

/** Ein Eintrag der Emoji-Datei mit den Wörtern für die Suche. */
export class EmojiEntry {
  readonly category: number;
  readonly base: string;
  readonly template: string;
  readonly name: string;
  /** Wörter des Namens (deutsch und englisch), vereinfacht, mit Leerzeichen davor, dazwischen und danach. */
  private readonly nameWords: string;
  /** Weitere Suchwörter, ebenso aufgebaut. */
  private readonly extraWords: string;
  /** Anzahl der Wörter im Namen: bei gleicher Trefferqualität steht der kürzere Name vorn. */
  readonly nameLength: number;

  constructor(category: number, base: string, template: string, name: string, nameWords: string, extraWords: string) {
    this.category = category;
    this.base = base;
    this.template = template;
    this.name = name;
    this.nameWords = ` ${nameWords} `;
    this.extraWords = ` ${extraWords} `;
    this.nameLength = nameWords.length === 0 ? 0 : nameWords.split(' ').length;
  }

  /**
   * Wie gut passt ein vereinfachtes Suchwort? 0 ganzes Wort im Namen, 1 Wortanfang im Namen, 2 ganzes Wort unter den
   * weiteren Suchwörtern, 3 Wortanfang dort, -1 passt nicht.
   */
  costOf(token: string): number {
    if (this.nameWords.indexOf(` ${token} `) >= 0) {
      return 0;
    }
    if (this.nameWords.indexOf(` ${token}`) >= 0) {
      return 1;
    }
    if (this.extraWords.indexOf(` ${token} `) >= 0) {
      return 2;
    }
    if (this.extraWords.indexOf(` ${token}`) >= 0) {
      return 3;
    }
    return -1;
  }

  cell(tone: number): EmojiCell {
    const text: string = this.template.length > 0 && tone > 0 ? applyTone(this.template, tone) : this.base;
    return new EmojiCell(text, this.base, this.template, this.name);
  }
}

class SearchHit {
  readonly entry: EmojiEntry;
  readonly order: number;
  readonly cost: number;

  constructor(entry: EmojiEntry, order: number, cost: number) {
    this.entry = entry;
    this.order = order;
    this.cost = cost;
  }
}

function compareHits(a: SearchHit, b: SearchHit): number {
  if (a.cost !== b.cost) {
    return a.cost - b.cost;
  }
  if (a.entry.nameLength !== b.entry.nameLength) {
    return a.entry.nameLength - b.entry.nameLength;
  }
  return a.order - b.order;
}

/** Alle Emoji, nach Kategorien geordnet, mit Suche. */
export class EmojiCatalog {
  readonly entries: EmojiEntry[] = [];
  private readonly categories: EmojiEntry[][] = [];
  private readonly index: Map<string, EmojiEntry> = new Map<string, EmojiEntry>();

  constructor() {
    for (let i: number = 0; i < EMOJI_CATEGORY_COUNT; i++) {
      this.categories.push([]);
    }
  }

  add(entry: EmojiEntry): void {
    if (entry.category < 0 || entry.category >= EMOJI_CATEGORY_COUNT || this.index.has(entry.base)) {
      return;
    }
    this.entries.push(entry);
    this.categories[entry.category].push(entry);
    this.index.set(entry.base, entry);
  }

  size(): number {
    return this.entries.length;
  }

  /** Der Eintrag zur Grundform (ohne Hautton), undefined wenn es ihn nicht gibt. */
  find(base: string): EmojiEntry | undefined {
    return this.index.get(base);
  }

  /** Die Emoji einer Kategorie mit dem eingestellten Hautton. */
  cells(category: number, tone: number): EmojiCell[] {
    const out: EmojiCell[] = [];
    if (category < 0 || category >= EMOJI_CATEGORY_COUNT) {
      return out;
    }
    const list: EmojiEntry[] = this.categories[category];
    for (let i: number = 0; i < list.length; i++) {
      out.push(list[i].cell(tone));
    }
    return out;
  }

  /**
   * Suche nach deutschen und englischen Namen und Suchwörtern. Jedes Wort der Eingabe muss ein Wort des Namens oder der
   * Suchwörter am Anfang treffen. Reihenfolge: ganze Wörter im Namen, Wortanfänge im Namen, Suchwörter; bei Gleichstand
   * der kürzere Name, dann die Reihenfolge der Datei. Ohne Wörter in der Eingabe gibt es keine Treffer.
   */
  search(query: string, tone: number, limit: number): EmojiCell[] {
    const tokens: string[] = foldWords(query);
    const out: EmojiCell[] = [];
    if (tokens.length === 0) {
      return out;
    }
    const hits: SearchHit[] = [];
    for (let i: number = 0; i < this.entries.length; i++) {
      const entry: EmojiEntry = this.entries[i];
      let cost: number = 0;
      let matches: boolean = true;
      for (let t: number = 0; t < tokens.length; t++) {
        const c: number = entry.costOf(tokens[t]);
        if (c < 0) {
          matches = false;
          break;
        }
        cost += c;
      }
      if (matches) {
        hits.push(new SearchHit(entry, i, cost));
      }
    }
    hits.sort(compareHits);
    const count: number = Math.min(limit, hits.length);
    for (let i: number = 0; i < count; i++) {
      out.push(hits[i].entry.cell(tone));
    }
    return out;
  }

  /** Die sechs Fassungen eines Emoji: Grundform und die fünf Hauttöne. Leer, wenn es keine Hauttöne kennt. */
  static toneForms(cell: EmojiCell): string[] {
    const out: string[] = [];
    if (!cell.hasTones()) {
      return out;
    }
    out.push(cell.base);
    for (let tone: number = 1; tone <= EMOJI_TONE_MAX; tone++) {
      out.push(applyTone(cell.template, tone));
    }
    return out;
  }
}

/**
 * Liest die Emoji-Datei (UTF-8, eine Zeile je Emoji, Tabulatoren) in kleinen Schritten, damit die Oberfläche beim
 * Laden nicht stockt. Die erste Zeile ist der Kopf („#tasta-emoji“, Version, Unicode-Stand, Anzahl). Ungültige
 * Zeilen werden übersprungen und gezählt.
 */
export class EmojiParser {
  readonly catalog: EmojiCatalog = new EmojiCatalog();
  /** Anzahl der übersprungenen, ungültigen Zeilen. */
  skipped: number = 0;
  private readonly bytes: Uint8Array;
  private pos: number = 0;
  private headerSeen: boolean = false;
  private broken: boolean = false;

  constructor(bytes: Uint8Array) {
    this.bytes = bytes;
  }

  /** Falsch, wenn die Datei kein gültiger Kopf hat. */
  isValid(): boolean {
    return !this.broken;
  }

  /** Liest bis zu so viele Zeilen. Wahr, wenn die Datei zu Ende ist (oder ungültig). */
  step(maxLines: number): boolean {
    let lines: number = 0;
    while (!this.broken && this.pos < this.bytes.length && lines < maxLines) {
      let end: number = this.pos;
      while (end < this.bytes.length && this.bytes[end] !== 10) {
        end++;
      }
      // Ein Zeilenende aus Windows (Wagenrücklauf davor) gehört nicht zur Zeile.
      const stop: number = end > this.pos && this.bytes[end - 1] === 13 ? end - 1 : end;
      const line: string | undefined = decodeUtf8(this.bytes, this.pos, stop);
      this.pos = end + 1;
      lines++;
      if (line === undefined) {
        this.skipped++;
        continue;
      }
      if (!this.headerSeen) {
        this.headerSeen = true;
        const head: string[] = line.split('\t');
        if (head.length < 2 || head[0] !== FILE_MARK || head[1] !== FILE_VERSION) {
          this.broken = true;
        }
        continue;
      }
      if (line.length > 0) {
        this.addLine(line);
      }
    }
    return this.broken || this.pos >= this.bytes.length;
  }

  private addLine(line: string): void {
    const fields: string[] = line.split('\t');
    if (fields.length !== FIELD_COUNT) {
      this.skipped++;
      return;
    }
    const category: number = parseInt(fields[0], 10);
    if (!(category >= 0 && category < EMOJI_CATEGORY_COUNT) || fields[1].length === 0) {
      this.skipped++;
      return;
    }
    this.catalog.add(new EmojiEntry(category, fields[1], fields[2], fields[3], fields[4], fields[5]));
  }
}
