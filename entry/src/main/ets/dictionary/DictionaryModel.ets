import { ImportResult, PersonalDictionary, PersonalFileIo, PersonalHidden, PersonalWord } from '../keyboard/predict/PersonalDictionary';
import { keyOf } from '../keyboard/predict/WordContext';

/** So viele Zeilen zeigt die Seite höchstens je Liste; die Suche grenzt weiter ein. */
export const MAX_ROWS: number = 300;

/** Was nach einer Aktion mitgeteilt werden soll. */
export enum DictionaryNotice {
  NONE = 0,
  DELETED = 1,
  RESTORED = 2,
  RESET = 3,
  IMPORTED = 4,
  IMPORT_INVALID = 5,
  UNAVAILABLE = 6
}

/** Eine Zeile der Listen: ein eigenes oder ein ausgeblendetes Wort. */
export class WordRow {
  readonly key: string;
  readonly text: string;
  /** Wie oft das Wort getippt wurde (bei ausgeblendeten Wörtern 0). */
  readonly count: number;

  constructor(key: string, text: string, count: number) {
    this.key = key;
    this.text = text;
    this.count = count;
  }
}

/**
 * Das persönliche Wörterbuch für die App-Seite „Eigenes Wörterbuch“. Die App öffnet dieselbe Datei wie die
 * Tastatur. Jede Änderung wird sofort geschrieben; die Tastatur liest die Datei beim nächsten Eingabefeld neu.
 */
@ObservedV2
export class DictionaryModel {
  @Trace words: WordRow[] = [];
  @Trace hiddenWords: WordRow[] = [];
  @Trace filter: string = '';
  /** Anzahl eigener Wörter (werden vorgeschlagen und nicht korrigiert). */
  @Trace learnedTotal: number = 0;
  /** Anzahl aller gezählten Wörter, darunter die eigenen. */
  @Trace countedTotal: number = 0;
  @Trace pairTotal: number = 0;
  @Trace hiddenTotal: number = 0;
  @Trace wordsTruncated: boolean = false;
  @Trace hiddenTruncated: boolean = false;
  /** Gibt es die Datei? Ohne sie hat die Tastatur noch nichts gespeichert. */
  @Trace fileFound: boolean = false;
  /** Ergebnis des letzten Imports. */
  @Trace lastImport: ImportResult = new ImportResult(0, 0);

  private readonly personal: PersonalDictionary = new PersonalDictionary();
  private io: PersonalFileIo | undefined = undefined;

  /** Öffnet die Datei und füllt die Listen. */
  open(io: PersonalFileIo): void {
    this.io = io;
    this.personal.attach(io);
    this.personal.flush();
    this.rebuild();
  }

  /** Liest neu, falls die Tastatur inzwischen geschrieben hat. */
  refresh(): void {
    this.personal.reloadIfChanged();
    this.rebuild();
  }

  setFilter(text: string): void {
    this.filter = text;
    this.rebuild();
  }

  /** Löscht ein eigenes Wort samt seiner Wortpaare. */
  deleteWord(key: string): DictionaryNotice {
    if (this.io === undefined) {
      return DictionaryNotice.UNAVAILABLE;
    }
    const removed: boolean = this.personal.removeWord(key);
    this.save();
    return removed ? DictionaryNotice.DELETED : DictionaryNotice.NONE;
  }

  /** Zeigt ein ausgeblendetes Wort wieder in den Vorschlägen. */
  restoreHidden(key: string): DictionaryNotice {
    if (this.io === undefined) {
      return DictionaryNotice.UNAVAILABLE;
    }
    const restored: boolean = this.personal.unhide(key);
    this.save();
    return restored ? DictionaryNotice.RESTORED : DictionaryNotice.NONE;
  }

  /** Löscht alles Gelernte und alle ausgeblendeten Wörter samt der Datei. */
  resetAll(): DictionaryNotice {
    if (this.io === undefined) {
      return DictionaryNotice.UNAVAILABLE;
    }
    this.personal.clear();
    this.rebuild();
    return DictionaryNotice.RESET;
  }

  /** Der Inhalt für die Sicherungsdatei. */
  exportText(): string {
    return this.personal.exportJson();
  }

  /** Fügt eine Sicherung hinzu; bei Überschneidungen gilt der größere Wert. */
  importText(text: string): DictionaryNotice {
    if (this.io === undefined) {
      return DictionaryNotice.UNAVAILABLE;
    }
    const result: ImportResult | undefined = this.personal.importJson(text);
    if (result === undefined) {
      return DictionaryNotice.IMPORT_INVALID;
    }
    this.lastImport = result;
    this.save();
    return DictionaryNotice.IMPORTED;
  }

  private save(): void {
    this.personal.flush();
    this.rebuild();
  }

  private rebuild(): void {
    const needle: string = keyOf(this.filter.trim());
    const learned: PersonalWord[] = this.personal.learnedWords();
    const rows: WordRow[] = [];
    let matches: number = 0;
    for (let i: number = 0; i < learned.length; i++) {
      if (needle.length > 0 && !learned[i].key.includes(needle)) {
        continue;
      }
      matches++;
      if (rows.length < MAX_ROWS) {
        rows.push(new WordRow(learned[i].key, learned[i].form, learned[i].count));
      }
    }
    const hidden: PersonalHidden[] = this.personal.hiddenWords();
    const hiddenRows: WordRow[] = [];
    let hiddenMatches: number = 0;
    for (let i: number = 0; i < hidden.length; i++) {
      if (needle.length > 0 && !hidden[i].key.includes(needle)) {
        continue;
      }
      hiddenMatches++;
      if (hiddenRows.length < MAX_ROWS) {
        hiddenRows.push(new WordRow(hidden[i].key, hidden[i].form, 0));
      }
    }
    this.words = rows;
    this.hiddenWords = hiddenRows;
    this.wordsTruncated = matches > rows.length;
    this.hiddenTruncated = hiddenMatches > hiddenRows.length;
    this.learnedTotal = learned.length;
    this.countedTotal = this.personal.size();
    this.pairTotal = this.personal.pairSize();
    this.hiddenTotal = hidden.length;
    const io: PersonalFileIo | undefined = this.io;
    this.fileFound = io !== undefined && io.stamp().length > 0;
  }
}
