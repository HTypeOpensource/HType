import { Log } from '../../common/Log';
import { isDigitCode, isWordChar } from '../TextRules';
import { keyOf } from './WordContext';
import { Safe } from '../guard/Safe';

/** So oft muss ein unbekanntes Wort getippt werden, bis es als eigenes Wort gilt. */
export const LEARN_THRESHOLD: number = 3;
/** Ein Wort, das gegen eine Korrektur wiederhergestellt oder bewusst gewählt wurde, zählt doppelt. */
export const CONFIRM_WEIGHT: number = 2;

const MAX_WORDS: number = 4000;
const MAX_HIDDEN: number = 500;
const MAX_PAIRS: number = 4000;
const KEEP_RATIO: number = 0.9;
const STALE_WORD_DAYS: number = 60;
const STALE_PAIR_DAYS: number = 30;
const MIN_WORD_LENGTH: number = 2;
const MAX_WORD_LENGTH: number = 32;
const MAX_COUNT: number = 1000000;
const SAVE_DELAY_MS: number = 2000;
const DAY_MS: number = 86400000;
const FORMAT_NAME: string = 'tasta-personal';
const FORMAT_VERSION: number = 1;

/** Ablage der Datei; die Tastatur nutzt den App-Speicher, Tests einen Speicher im Arbeitsspeicher. */
export interface PersonalFileIo {
  /** Inhalt der Datei, undefined wenn es sie nicht gibt oder sie nicht lesbar ist. */
  read(): string | undefined;
  write(text: string): boolean;
  remove(): boolean;
  /** Kennung des Dateistands (ändert sich, wenn jemand die Datei schreibt), leer wenn es keine Datei gibt. */
  stamp(): string;
}

/** Ein Wort im persönlichen Wörterbuch. Bekannte Wörter stehen hier nur mit ihrer Nutzungszahl. */
export class PersonalWord {
  readonly key: string;
  /** Schreibweise, wie sie zuletzt mitten im Satz getippt wurde. */
  form: string;
  count: number;
  /** Tag der letzten Nutzung (Tage seit 1970). */
  day: number;
  /** Gilt als eigenes Wort: wird vorgeschlagen und nicht korrigiert. */
  learned: boolean;

  constructor(key: string, form: string, count: number, day: number, learned: boolean) {
    this.key = key;
    this.form = form;
    this.count = count;
    this.day = day;
    this.learned = learned;
  }
}

export class PersonalPair {
  readonly prev: string;
  readonly next: string;
  count: number;
  day: number;

  constructor(prev: string, next: string, count: number, day: number) {
    this.prev = prev;
    this.next = next;
    this.count = count;
    this.day = day;
  }
}

/** Ein Wort, das nicht mehr vorgeschlagen und nicht mehr als Korrektur eingesetzt wird. */
export class PersonalHidden {
  readonly key: string;
  /** Schreibweise, wie sie im Vorschlag stand. */
  readonly form: string;

  constructor(key: string, form: string) {
    this.key = key;
    this.form = form;
  }
}

/** Ergebnis eines Imports: wie viele Wörter und Wortpaare gelesen wurden. */
export class ImportResult {
  readonly words: number;
  readonly pairs: number;

  constructor(words: number, pairs: number) {
    this.words = words;
    this.pairs = pairs;
  }
}

// Aufbau der JSON-Datei (Ablage und Export sind dasselbe Format)
class WordJson {
  w: string = '';
  n: number = 0;
  d: number = 0;
  l: number = 0;
}

class PairJson {
  a: string = '';
  b: string = '';
  n: number = 0;
  d: number = 0;
}

class FileJson {
  format: string = '';
  version: number = 0;
  words: WordJson[] = [];
  pairs: PairJson[] = [];
  /** Ausgeblendete Wörter; fehlt in Dateien aus Teil 5. */
  hidden: string[] | undefined = undefined;
}

/** Darf das Wort gespeichert werden? Nur Buchstaben und innere Apostrophe, keine Ziffern. */
export function isStorableWord(word: string): boolean {
  if (word.length < MIN_WORD_LENGTH || word.length > MAX_WORD_LENGTH) {
    return false;
  }
  for (let i: number = 0; i < word.length; i++) {
    const c: number = word.charCodeAt(i);
    if (isDigitCode(c)) {
      return false;
    }
    if (isWordChar(c)) {
      continue;
    }
    const apostrophe: boolean = c === 39 || c === 0x2019;
    if (apostrophe && i > 0 && i < word.length - 1) {
      continue;
    }
    return false;
  }
  return true;
}

/**
 * Das persönliche Wörterbuch: was die Tastatur über den Schreibstil lernt. Es zählt jedes getippte Wort
 * (für die Rangfolge der Vorschläge) und jedes Wortpaar (für Folgewörter). Ein Wort, das dem Wörterbuch
 * unbekannt ist und mehrfach getippt wird, gilt danach als eigenes Wort. Alles liegt nur im App-Speicher
 * der Tastatur und lässt sich einzeln löschen, exportieren und komplett zurücksetzen.
 * Nichts davon wird je protokolliert.
 */
export class PersonalDictionary {
  /** Zählt jede Änderung hoch; Zwischenspeicher anderer Klassen erkennen daran, dass sie veraltet sind. */
  version: number = 0;
  /** Uhr in Millisekunden; Tests ersetzen sie. */
  clock: () => number = (): number => Date.now();

  private readonly words: Map<string, PersonalWord> = new Map<string, PersonalWord>();
  private readonly pairs: Map<string, Map<string, PersonalPair>> = new Map<string, Map<string, PersonalPair>>();
  private readonly prevTotals: Map<string, number> = new Map<string, number>();
  private readonly hidden: Map<string, string> = new Map<string, string>();
  private totalCount: number = 0;
  private pairCount: number = 0;
  private learnedCache: PersonalWord[] | undefined = undefined;
  private io: PersonalFileIo | undefined = undefined;
  private dirty: boolean = false;
  private timer: number = -1;
  /** Dateistand, den der Arbeitsspeicher zuletzt gelesen oder geschrieben hat. */
  private loadedStamp: string = '';

  /** Verbindet die Ablage und lädt, was dort liegt. */
  attach(io: PersonalFileIo): void {
    this.io = io;
    this.loadedStamp = io.stamp();
    const text: string | undefined = io.read();
    if (text === undefined) {
      return;
    }
    const data: FileJson | undefined = PersonalDictionary.parse(text);
    if (data === undefined) {
      Log.warn('Persönliches Wörterbuch', 'Datei ist keine gültige Sicherung, sie wird ignoriert');
      return;
    }
    this.merge(data, true);
    this.prune();
  }

  /**
   * Liest die Datei neu, wenn jemand anderes (die App) sie seit dem letzten Lesen oder Schreiben geändert hat.
   * Eigene, noch nicht geschriebene Änderungen gehen vor: dann wird nicht neu gelesen. Ergebnis: wahr, wenn
   * sich der Inhalt geändert hat.
   */
  reloadIfChanged(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || this.dirty) {
      return false;
    }
    const stamp: string = io.stamp();
    if (stamp === this.loadedStamp) {
      return false;
    }
    this.loadedStamp = stamp;
    const text: string | undefined = io.read();
    if (text === undefined) {
      this.resetMemory();
      return true;
    }
    const data: FileJson | undefined = PersonalDictionary.parse(text);
    if (data === undefined) {
      Log.warn('Persönliches Wörterbuch', 'Geänderte Datei ist keine gültige Sicherung, sie wird ignoriert');
      return false;
    }
    this.merge(data, true);
    return true;
  }

  /** Schreibt ausstehende Änderungen sofort. */
  flush(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || !this.dirty) {
      return;
    }
    this.dirty = false;
    if (io.write(this.exportJson())) {
      this.loadedStamp = io.stamp();
    } else {
      this.dirty = true;
      Log.warn('Persönliches Wörterbuch', 'Speichern fehlgeschlagen');
    }
  }

  // --- Abfragen -----------------------------------------------------------------------------

  /** Gilt das Wort als eigenes Wort (dann wird es nicht korrigiert)? */
  isLearned(key: string): boolean {
    const word: PersonalWord | undefined = this.words.get(key);
    return word !== undefined && word.learned;
  }

  /** Ist das Wort ausgeblendet (wird weder vorgeschlagen noch als Korrektur eingesetzt)? */
  isHidden(key: string): boolean {
    return this.hidden.has(key);
  }

  /** Anteil des Wortes an allem Getippten, 0 wenn unbekannt. */
  probability(key: string): number {
    const word: PersonalWord | undefined = this.words.get(key);
    if (word === undefined || this.totalCount <= 0) {
      return 0;
    }
    return word.count / this.totalCount;
  }

  /** Wie oft folgte next auf prev, bezogen auf alle Folgewörter von prev. */
  pairProbability(prev: string, next: string): number {
    const total: number = this.prevTotals.get(prev) ?? 0;
    const inner: Map<string, PersonalPair> | undefined = this.pairs.get(prev);
    if (total <= 0 || inner === undefined) {
      return 0;
    }
    const pair: PersonalPair | undefined = inner.get(next);
    return pair === undefined ? 0 : pair.count / total;
  }

  /** Schreibweise des Wortes, leer wenn unbekannt. */
  formOf(key: string): string {
    const word: PersonalWord | undefined = this.words.get(key);
    return word === undefined ? '' : word.form;
  }

  /** Eigene Wörter, nach Schlüssel sortiert. */
  learnedWords(): PersonalWord[] {
    const cached: PersonalWord[] | undefined = this.learnedCache;
    if (cached !== undefined) {
      return cached;
    }
    const list: PersonalWord[] = [];
    this.words.forEach((word: PersonalWord): void => {
      if (word.learned) {
        list.push(word);
      }
    });
    list.sort((a: PersonalWord, b: PersonalWord): number => (a.key < b.key ? -1 : (a.key > b.key ? 1 : 0)));
    this.learnedCache = list;
    return list;
  }

  /** Wörter, die mit dem Präfix beginnen und etwas Gewicht haben (eigene Wörter oder mindestens zweimal getippt). */
  completions(prefixKey: string, limit: number): PersonalWord[] {
    const list: PersonalWord[] = [];
    this.words.forEach((word: PersonalWord): void => {
      if (word.key.startsWith(prefixKey) && (word.learned || word.count >= 2)) {
        list.push(word);
      }
    });
    list.sort((a: PersonalWord, b: PersonalWord): number => b.count - a.count);
    return list.slice(0, limit);
  }

  /** Schlüssel der Wörter, die bisher auf prev folgten, häufigste zuerst. */
  nextWords(prev: string, limit: number): string[] {
    const inner: Map<string, PersonalPair> | undefined = this.pairs.get(prev);
    if (inner === undefined) {
      return [];
    }
    const list: PersonalPair[] = [];
    inner.forEach((pair: PersonalPair): void => {
      list.push(pair);
    });
    list.sort((a: PersonalPair, b: PersonalPair): number => b.count - a.count);
    const keys: string[] = [];
    for (let i: number = 0; i < list.length && i < limit; i++) {
      keys.push(list[i].next);
    }
    return keys;
  }

  size(): number {
    return this.words.size;
  }

  pairSize(): number {
    return this.pairCount;
  }

  hiddenSize(): number {
    return this.hidden.size;
  }

  /** Ausgeblendete Wörter, nach Schlüssel sortiert. */
  hiddenWords(): PersonalHidden[] {
    const list: PersonalHidden[] = [];
    this.hidden.forEach((form: string, key: string): void => {
      list.push(new PersonalHidden(key, form));
    });
    list.sort((a: PersonalHidden, b: PersonalHidden): number => (a.key < b.key ? -1 : (a.key > b.key ? 1 : 0)));
    return list;
  }

  // --- Lernen -------------------------------------------------------------------------------

  /**
   * Ein Wort wurde getippt oder aus einem Vorschlag gewählt. prevKey ist das Vorgängerwort (SENTENCE_KEY am
   * Satzanfang, leer wenn keines). inSystem: das Wort steht in einem Wörterbuch und muss nicht gelernt werden.
   */
  noteWord(word: string, prevKey: string, inSystem: boolean, midSentence: boolean): void {
    this.addUse(word, 1, prevKey, inSystem, midSentence);
  }

  /** Der Nutzer hat ein Wort gegen eine Korrektur behalten (Rückgängig oder wörtliche Eingabe gewählt). */
  noteConfirmed(word: string, inSystem: boolean): void {
    this.addUse(word, CONFIRM_WEIGHT, '', inSystem, true);
  }

  /** Löscht ein Wort samt der Wortpaare, in denen es vorkommt. */
  removeWord(key: string): boolean {
    const word: PersonalWord | undefined = this.words.get(key);
    if (word === undefined) {
      return false;
    }
    this.totalCount = Math.max(0, this.totalCount - word.count);
    this.words.delete(key);
    this.removePairsOf(key);
    this.changed();
    return true;
  }

  /** Blendet ein Wort dauerhaft aus. Ergebnis: falsch, wenn es nicht speicherbar ist oder die Liste voll ist. */
  hide(word: string): boolean {
    if (!isStorableWord(word)) {
      return false;
    }
    const key: string = keyOf(word);
    if (this.hidden.has(key)) {
      return true;
    }
    if (this.hidden.size >= MAX_HIDDEN) {
      return false;
    }
    this.hidden.set(key, word);
    this.changed();
    return true;
  }

  /** Zeigt ein ausgeblendetes Wort wieder an. */
  unhide(key: string): boolean {
    if (!this.hidden.delete(key)) {
      return false;
    }
    this.changed();
    return true;
  }

  /** Setzt alles zurück (auch die ausgeblendeten Wörter) und löscht die Datei. */
  clear(): void {
    this.resetMemory();
    const io: PersonalFileIo | undefined = this.io;
    if (io !== undefined) {
      if (!io.remove()) {
        Log.warn('Persönliches Wörterbuch', 'Datei konnte nicht gelöscht werden');
      }
      this.loadedStamp = io.stamp();
    }
  }

  // --- Export und Import ---------------------------------------------------------------------

  exportJson(): string {
    const data: FileJson = new FileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    this.words.forEach((word: PersonalWord): void => {
      const entry: WordJson = new WordJson();
      entry.w = word.form;
      entry.n = word.count;
      entry.d = word.day;
      entry.l = word.learned ? 1 : 0;
      data.words.push(entry);
    });
    this.pairs.forEach((inner: Map<string, PersonalPair>): void => {
      inner.forEach((pair: PersonalPair): void => {
        const entry: PairJson = new PairJson();
        entry.a = pair.prev;
        entry.b = pair.next;
        entry.n = pair.count;
        entry.d = pair.day;
        data.pairs.push(entry);
      });
    });
    const hidden: string[] = [];
    this.hidden.forEach((form: string): void => {
      hidden.push(form);
    });
    data.hidden = hidden;
    return JSON.stringify(data);
  }

  /** Liest eine Sicherung und fügt sie hinzu (bei Überschneidungen gilt der größere Wert). */
  importJson(text: string): ImportResult | undefined {
    const data: FileJson | undefined = PersonalDictionary.parse(text);
    if (data === undefined) {
      return undefined;
    }
    const result: ImportResult = this.merge(data, false);
    this.prune();
    this.changed();
    return result;
  }

  // --- intern -------------------------------------------------------------------------------

  private static parse(text: string): FileJson | undefined {
    try {
      const data: FileJson | null = JSON.parse(text) as FileJson | null;
      if (data === null || typeof data.format !== 'string' || data.format !== FORMAT_NAME ||
        typeof data.version !== 'number' || data.version > FORMAT_VERSION || data.version < 1 ||
        !Array.isArray(data.words) || !Array.isArray(data.pairs) ||
        (data.hidden !== undefined && !Array.isArray(data.hidden))) {
        return undefined;
      }
      return data;
    } catch (e) {
      // Der Text der Fehlermeldung kann Teile des Inhalts enthalten, deshalb nur die Art des Fehlers.
      Log.warn('Persönliches Wörterbuch', `Sicherung nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }

  private today(): number {
    return Math.floor(this.clock() / DAY_MS);
  }

  private static clampCount(value: number): number {
    if (typeof value !== 'number' || !Number.isFinite(value) || value < 1) {
      return 1;
    }
    return Math.min(MAX_COUNT, Math.floor(value));
  }

  private clampDay(value: number): number {
    const today: number = this.today();
    if (typeof value !== 'number' || !Number.isFinite(value) || value < 0) {
      return today;
    }
    return Math.min(today + 1, Math.floor(value));
  }

  /** Übernimmt die Einträge; replace leert vorher alles. Ungültige Einträge werden übersprungen. */
  private merge(data: FileJson, replace: boolean): ImportResult {
    if (replace) {
      this.words.clear();
      this.pairs.clear();
      this.prevTotals.clear();
      this.hidden.clear();
      this.totalCount = 0;
      this.pairCount = 0;
    }
    let words: number = 0;
    let pairs: number = 0;
    for (let i: number = 0; i < data.words.length; i++) {
      const item: WordJson = data.words[i];
      if (typeof item.w !== 'string' || !isStorableWord(item.w)) {
        continue;
      }
      const key: string = keyOf(item.w);
      const count: number = PersonalDictionary.clampCount(item.n);
      const day: number = this.clampDay(item.d);
      const learned: boolean = item.l === 1;
      const existing: PersonalWord | undefined = this.words.get(key);
      if (existing === undefined) {
        this.words.set(key, new PersonalWord(key, item.w, count, day, learned));
        this.totalCount += count;
      } else {
        if (count > existing.count) {
          this.totalCount += count - existing.count;
          existing.count = count;
        }
        existing.day = Math.max(existing.day, day);
        existing.learned = existing.learned || learned;
      }
      words++;
    }
    for (let i: number = 0; i < data.pairs.length; i++) {
      const item: PairJson = data.pairs[i];
      if (typeof item.a !== 'string' || typeof item.b !== 'string' || item.a.length === 0 || item.b.length === 0 ||
        item.a.length > MAX_WORD_LENGTH || item.b.length > MAX_WORD_LENGTH) {
        continue;
      }
      this.setPair(item.a, item.b, PersonalDictionary.clampCount(item.n), this.clampDay(item.d));
      pairs++;
    }
    const hiddenList: string[] = data.hidden === undefined ? [] : data.hidden;
    for (let i: number = 0; i < hiddenList.length && this.hidden.size < MAX_HIDDEN; i++) {
      const form: string = hiddenList[i];
      if (typeof form === 'string' && isStorableWord(form) && !this.hidden.has(keyOf(form))) {
        this.hidden.set(keyOf(form), form);
      }
    }
    this.learnedCache = undefined;
    this.version++;
    return new ImportResult(words, pairs);
  }

  /** Setzt die Zählung eines Wortpaars auf mindestens count. */
  private setPair(prev: string, next: string, count: number, day: number): void {
    let inner: Map<string, PersonalPair> | undefined = this.pairs.get(prev);
    if (inner === undefined) {
      inner = new Map<string, PersonalPair>();
      this.pairs.set(prev, inner);
    }
    const existing: PersonalPair | undefined = inner.get(next);
    if (existing === undefined) {
      inner.set(next, new PersonalPair(prev, next, count, day));
      this.pairCount++;
      this.prevTotals.set(prev, (this.prevTotals.get(prev) ?? 0) + count);
    } else if (count > existing.count) {
      this.prevTotals.set(prev, (this.prevTotals.get(prev) ?? 0) + count - existing.count);
      existing.count = count;
      existing.day = Math.max(existing.day, day);
    }
  }

  private addUse(word: string, amount: number, prevKey: string, inSystem: boolean, midSentence: boolean): void {
    if (!isStorableWord(word)) {
      return;
    }
    const key: string = keyOf(word);
    const day: number = this.today();
    let entry: PersonalWord | undefined = this.words.get(key);
    if (entry === undefined) {
      entry = new PersonalWord(key, word, 0, day, false);
      this.words.set(key, entry);
    } else if (midSentence) {
      entry.form = word;
    }
    entry.count = Math.min(MAX_COUNT, entry.count + amount);
    entry.day = day;
    this.totalCount += amount;
    if (!inSystem && !entry.learned && entry.count >= LEARN_THRESHOLD) {
      entry.learned = true;
      this.learnedCache = undefined;
    }
    if (prevKey.length > 0) {
      this.bumpPair(prevKey, key, day);
    }
    if (this.words.size > MAX_WORDS || this.pairCount > MAX_PAIRS) {
      this.prune();
    }
    this.changed();
  }

  private bumpPair(prev: string, next: string, day: number): void {
    let inner: Map<string, PersonalPair> | undefined = this.pairs.get(prev);
    if (inner === undefined) {
      inner = new Map<string, PersonalPair>();
      this.pairs.set(prev, inner);
    }
    const existing: PersonalPair | undefined = inner.get(next);
    if (existing === undefined) {
      inner.set(next, new PersonalPair(prev, next, 1, day));
      this.pairCount++;
    } else {
      existing.count = Math.min(MAX_COUNT, existing.count + 1);
      existing.day = day;
    }
    this.prevTotals.set(prev, (this.prevTotals.get(prev) ?? 0) + 1);
  }

  private removePairsOf(key: string): void {
    const doomed: string[] = [];
    this.pairs.forEach((inner: Map<string, PersonalPair>, prev: string): void => {
      if (prev === key) {
        doomed.push(prev);
        return;
      }
      const pair: PersonalPair | undefined = inner.get(key);
      if (pair !== undefined) {
        inner.delete(key);
        this.pairCount--;
        this.prevTotals.set(prev, Math.max(0, (this.prevTotals.get(prev) ?? 0) - pair.count));
        if (inner.size === 0) {
          doomed.push(prev);
        }
      }
    });
    for (let i: number = 0; i < doomed.length; i++) {
      const inner: Map<string, PersonalPair> | undefined = this.pairs.get(doomed[i]);
      if (inner !== undefined) {
        this.pairCount -= inner.size;
      }
      this.pairs.delete(doomed[i]);
      this.prevTotals.delete(doomed[i]);
    }
  }

  /** Wirft Seltenes und Veraltetes weg, wenn zu viel gespeichert ist. Eigene Wörter bleiben immer. */
  private prune(): void {
    const today: number = this.today();
    const staleWords: string[] = [];
    this.words.forEach((word: PersonalWord, key: string): void => {
      if (!word.learned && word.count < 2 && today - word.day > STALE_WORD_DAYS) {
        staleWords.push(key);
      }
    });
    for (let i: number = 0; i < staleWords.length; i++) {
      this.removeWord(staleWords[i]);
    }
    if (this.words.size > MAX_WORDS) {
      const candidates: PersonalWord[] = [];
      this.words.forEach((word: PersonalWord): void => {
        if (!word.learned) {
          candidates.push(word);
        }
      });
      candidates.sort((a: PersonalWord, b: PersonalWord): number => PersonalDictionary.rarer(a.count, a.day, b.count, b.day));
      const excess: number = this.words.size - Math.floor(MAX_WORDS * KEEP_RATIO);
      for (let i: number = 0; i < candidates.length && i < excess; i++) {
        this.removeWord(candidates[i].key);
      }
    }
    const pairList: PersonalPair[] = [];
    this.pairs.forEach((inner: Map<string, PersonalPair>): void => {
      inner.forEach((pair: PersonalPair): void => {
        pairList.push(pair);
      });
    });
    const dropAll: boolean = this.pairCount > MAX_PAIRS;
    pairList.sort((a: PersonalPair, b: PersonalPair): number => PersonalDictionary.rarer(a.count, a.day, b.count, b.day));
    let excessPairs: number = dropAll ? this.pairCount - Math.floor(MAX_PAIRS * KEEP_RATIO) : 0;
    for (let i: number = 0; i < pairList.length; i++) {
      const pair: PersonalPair = pairList[i];
      const stale: boolean = pair.count < 2 && today - pair.day > STALE_PAIR_DAYS;
      if (stale || excessPairs > 0) {
        this.deletePair(pair);
        excessPairs--;
      }
    }
  }

  /** Sortierung: seltener und länger nicht genutzt zuerst. */
  private static rarer(countA: number, dayA: number, countB: number, dayB: number): number {
    if (countA !== countB) {
      return countA - countB;
    }
    return dayA - dayB;
  }

  private deletePair(pair: PersonalPair): void {
    const inner: Map<string, PersonalPair> | undefined = this.pairs.get(pair.prev);
    if (inner === undefined || !inner.delete(pair.next)) {
      return;
    }
    this.pairCount--;
    this.prevTotals.set(pair.prev, Math.max(0, (this.prevTotals.get(pair.prev) ?? 0) - pair.count));
    if (inner.size === 0) {
      this.pairs.delete(pair.prev);
      this.prevTotals.delete(pair.prev);
    }
  }

  /** Leert den Arbeitsspeicher (ohne die Datei anzufassen) und verwirft nicht geschriebene Änderungen. */
  private resetMemory(): void {
    this.words.clear();
    this.pairs.clear();
    this.prevTotals.clear();
    this.hidden.clear();
    this.totalCount = 0;
    this.pairCount = 0;
    this.dirty = false;
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.version++;
    this.learnedCache = undefined;
  }

  private changed(): void {
    this.version++;
    this.learnedCache = undefined;
    this.dirty = true;
    if (this.io === undefined || this.timer !== -1) {
      return;
    }
    this.timer = Safe.later('Wörterbuch sichern', (): void => {
      this.timer = -1;
      this.flush();
    }, SAVE_DELAY_MS);
  }
}
