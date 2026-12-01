import { Log } from '../../common/Log';
import { KeyboardState } from '../KeyboardState';
import { PersonalFileIo } from '../predict/PersonalDictionary';
import {
  applyTone, EMOJI_CATEGORY_COUNT, EMOJI_SEARCH_LIMIT, EmojiCatalog, EmojiCell, EmojiEntry, EmojiParser, EmojiStatus
} from './EmojiCatalog';
import { EmojiRecent, EmojiStorage } from './EmojiRecent';
import { Safe } from '../guard/Safe';

/** So viele Zeilen der Emoji-Datei liest ein Arbeitsschritt (dazwischen kann die Oberfläche Berührungen verarbeiten). */
const LINES_PER_STEP: number = 400;
/** So lang darf die Suche höchstens werden. */
const QUERY_MAX: number = 40;
/** Das Emoji, an dem der Knopf für den Hautton die Töne zeigt. */
const TONE_SAMPLE: string = '👋';
/** Zahl der Reiter: „Zuletzt“ und die Kategorien. */
export const EMOJI_TAB_COUNT: number = EMOJI_CATEGORY_COUNT + 1;

const TAG: string = 'Emoji';

/** Liefert die Bytes der Emoji-Datei (die Laufzeit liest sie aus den Ressourcen). */
export type EmojiSource = () => Promise<Uint8Array | undefined>;

/**
 * Bedeutung der Emoji-Ebene: Fläche öffnen und schließen, Reiter wählen, Emoji einfügen, Hautton wählen, Suche. Die
 * Emoji-Datei wird erst beim ersten Öffnen gelesen. Zuletzt benutzte Emoji und der Hautton liegen im App-Speicher
 * und werden nur gemerkt, wenn das Lernen eingeschaltet ist. Eingaben der Suche werden nie protokolliert.
 */
export class EmojiController {
  readonly recent: EmojiRecent = new EmojiRecent();
  readonly storage: EmojiStorage = new EmojiStorage();

  private readonly state: KeyboardState;
  /** Fügt einen Text an der Cursorstelle des Feldes ein. */
  private readonly insert: (text: string) => void;
  private catalog: EmojiCatalog | undefined = undefined;
  private source: EmojiSource | undefined = undefined;
  private loading: boolean = false;

  constructor(state: KeyboardState, insert: (text: string) => void) {
    this.state = state;
    this.insert = insert;
  }

  /** Verbindet Ablage und Datenquelle; die Emoji-Datei selbst wird erst beim ersten Öffnen gelesen. */
  attach(io: PersonalFileIo, source: EmojiSource): void {
    this.source = source;
    this.storage.attach(io, this.recent);
    this.state.emojiTone = this.recent.tone;
  }

  /** Ist die Emoji-Datei geladen? */
  isReady(): boolean {
    return this.catalog !== undefined;
  }

  /** Die Emoji-Datei laden, falls das noch nicht geschehen ist. Mehrfaches Rufen schadet nicht. */
  load(): void {
    if (this.catalog !== undefined) {
      this.state.emojiStatus = EmojiStatus.READY;
      return;
    }
    if (this.loading) {
      return;
    }
    const source: EmojiSource | undefined = this.source;
    if (source === undefined) {
      this.state.emojiStatus = EmojiStatus.FAILED;
      return;
    }
    this.loading = true;
    this.state.emojiStatus = EmojiStatus.LOADING;
    source().then((bytes: Uint8Array | undefined): void => {
      if (bytes === undefined) {
        this.fail('Emoji-Datei nicht lesbar');
        return;
      }
      this.run(new EmojiParser(bytes));
    }).catch((err: Error): void => {
      Log.fail(TAG, 'Emoji-Datei nicht lesbar', err);
      this.fail('Laden nicht abgeschlossen');
    });
  }

  /** Öffnet oder schließt die Fläche. Wahr, wenn sie jetzt offen ist. */
  open(open: boolean): boolean {
    if (!open) {
      this.state.closeEmoji();
      return false;
    }
    if (!this.state.emojiAllowed()) {
      return false;
    }
    // Hat die App die Daten gelöscht, soll das sofort gelten.
    if (this.storage.reloadIfChanged(this.recent)) {
      this.state.emojiTone = this.recent.tone;
    }
    this.state.emojiSearching = false;
    this.state.emojiQuery = '';
    this.state.emojiResults = [];
    this.state.emojiTab = this.recent.size() > 0 ? 0 : 1;
    this.state.emojiOpen = true;
    this.load();
    this.rebuild();
    return true;
  }

  /** Wählt einen Reiter: 0 zuletzt benutzt, 1 bis 9 die Kategorien. */
  selectTab(tab: number): void {
    if (tab < 0 || tab >= EMOJI_TAB_COUNT) {
      return;
    }
    this.state.emojiTab = tab;
    this.rebuild();
  }

  /** Ein Emoji wurde getippt: einfügen und merken. */
  tap(cell: EmojiCell): void {
    this.put(cell.text);
  }

  /**
   * Der Hautton wurde gewählt (0 gelb, 1 bis 5 hell bis dunkel). Er gilt ab jetzt für alle Emoji, die Hauttöne kennen.
   * Mit einem Emoji wird zugleich diese Fassung eingefügt.
   */
  chooseTone(tone: number, cell: EmojiCell | undefined): void {
    if (tone < 0 || tone > 5) {
      return;
    }
    this.recent.tone = tone;
    this.state.emojiTone = tone;
    this.storage.save(this.recent);
    this.rebuild();
    if (cell !== undefined && cell.hasTones()) {
      this.put(tone === 0 ? cell.base : applyTone(cell.template, tone));
    }
  }

  /** Das Beispiel für den Knopf des Hautons (die winkende Hand); undefined, solange die Datei fehlt. */
  toneSample(): EmojiCell | undefined {
    const catalog: EmojiCatalog | undefined = this.catalog;
    if (catalog === undefined) {
      return undefined;
    }
    const entry: EmojiEntry | undefined = catalog.find(TONE_SAMPLE);
    return entry === undefined ? undefined : entry.cell(this.state.emojiTone);
  }

  /** Beginnt die Suche: Die Tasten schreiben in die Suche, die Leiste zeigt die Treffer. */
  startSearch(): void {
    if (!this.state.emojiAllowed()) {
      return;
    }
    this.state.emojiOpen = false;
    this.state.emojiSearching = true;
    this.state.emojiQuery = '';
    this.load();
    this.refreshResults();
  }

  /** Beendet die Suche, zurück zur Emoji-Fläche. */
  stopSearch(): void {
    this.state.emojiSearching = false;
    this.state.emojiQuery = '';
    this.state.emojiResults = [];
    this.open(true);
  }

  /** Text der Tastatur an die Suche hängen (klein geschrieben). */
  searchAppend(text: string): void {
    if (!this.state.emojiSearching || this.state.emojiQuery.length + text.length > QUERY_MAX) {
      return;
    }
    this.state.emojiQuery = this.state.emojiQuery + text.toLowerCase();
    this.refreshResults();
  }

  /** Das letzte Zeichen der Suche löschen. */
  searchBackspace(): void {
    if (!this.state.emojiSearching || this.state.emojiQuery.length === 0) {
      return;
    }
    this.state.emojiQuery = this.state.emojiQuery.substring(0, this.state.emojiQuery.length - 1);
    this.refreshResults();
  }

  /** Eingabetaste in der Suche: das erste Ergebnis einfügen. */
  searchEnter(): void {
    if (this.state.emojiResults.length > 0) {
      this.put(this.state.emojiResults[0].text);
    }
  }

  /** Alle gemerkten Daten löschen (zuletzt benutzt, Hautton, Datei). */
  eraseAll(): void {
    this.recent.reset();
    this.state.emojiTone = 0;
    this.storage.removeFile();
    this.rebuild();
  }

  /** Baut die Liste des gewählten Reiters und die Treffer neu auf. */
  rebuild(): void {
    const catalog: EmojiCatalog | undefined = this.catalog;
    const tab: number = this.state.emojiTab;
    if (tab === 0) {
      this.state.emojiCells = this.recentCells();
    } else if (catalog !== undefined) {
      this.state.emojiCells = catalog.cells(tab - 1, this.state.emojiTone);
    } else {
      this.state.emojiCells = [];
    }
    if (this.state.emojiSearching) {
      this.refreshResults();
    }
  }

  private put(text: string): void {
    this.insert(text);
    // Zuletzt benutzte Emoji sind gelerntes Verhalten: Mit ausgeschaltetem Lernen und in privaten Feldern bleibt es aus.
    if (this.state.learning && this.state.emojiAllowed() && this.recent.use(text)) {
      this.storage.save(this.recent);
    }
  }

  private recentCells(): EmojiCell[] {
    const out: EmojiCell[] = [];
    const items: string[] = this.recent.items();
    const catalog: EmojiCatalog | undefined = this.catalog;
    for (let i: number = 0; i < items.length; i++) {
      const entry: EmojiEntry | undefined = catalog === undefined ? undefined : catalog.find(items[i]);
      out.push(entry === undefined ? new EmojiCell(items[i], items[i], '', '') : entry.cell(0));
    }
    return out;
  }

  private refreshResults(): void {
    const catalog: EmojiCatalog | undefined = this.catalog;
    if (this.state.emojiQuery.trim().length === 0) {
      this.state.emojiResults = this.recentCells();
    } else if (catalog === undefined) {
      this.state.emojiResults = [];
    } else {
      this.state.emojiResults = catalog.search(this.state.emojiQuery, this.state.emojiTone, EMOJI_SEARCH_LIMIT);
    }
  }

  private run(parser: EmojiParser): void {
    Safe.later('Emoji', (): void => {
      if (!parser.step(LINES_PER_STEP)) {
        this.run(parser);
        return;
      }
      if (!parser.isValid() || parser.catalog.size() === 0) {
        this.fail('Emoji-Datei ist ungültig');
        return;
      }
      if (parser.skipped > 0) {
        Log.warn(TAG, `${parser.skipped} Zeilen der Emoji-Datei übersprungen`);
      }
      this.catalog = parser.catalog;
      this.loading = false;
      this.state.emojiStatus = EmojiStatus.READY;
      this.rebuild();
    }, 0);
  }

  private fail(message: string): void {
    Log.error(TAG, message);
    this.loading = false;
    this.state.emojiStatus = EmojiStatus.FAILED;
  }
}
