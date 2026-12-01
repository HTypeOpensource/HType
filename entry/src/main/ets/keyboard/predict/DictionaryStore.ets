import { resourceManager } from '@kit.LocalizationKit';
import { Log } from '../../common/Log';
import { Dictionary, TdbHeader } from './Dictionary';
import { DictionaryLoader } from './DictionaryLoader';

/** Wörterbücher, die ohne Angabe geladen werden. Arabisch wird nur geladen, wenn man es braucht. */
const LANGUAGES: string[] = ['de', 'en'];
const KNOWN: string[] = ['de', 'en', 'ar'];

/**
 * Hält die geladenen Wörterbücher. Die Dateien liegen in resources/rawfile (dict_de.tdb, dict_en.tdb) und
 * werden nacheinander in kleinen Schritten gelesen, die aktive Sprache zuerst. Solange ein Wörterbuch fehlt,
 * gibt es für diese Sprache einfach keine Vorschläge.
 */
export class DictionaryStore {
  /** Wird gerufen, sobald ein Wörterbuch bereit ist. */
  onReady: (() => void) | undefined = undefined;

  private readonly dictionaries: Map<string, Dictionary> = new Map<string, Dictionary>();
  private readonly requested: Set<string> = new Set<string>();
  private resources: resourceManager.ResourceManager | undefined = undefined;
  private started: boolean = false;

  get(language: string): Dictionary | undefined {
    return this.dictionaries.get(language);
  }

  /**
   * Lädt die Wörterbücher der angegebenen Sprachen (ohne Angabe Deutsch und Englisch), die Sprache firstLanguage zuerst.
   * Eine später gebrauchte Sprache lädt ensure nach.
   */
  async load(rm: resourceManager.ResourceManager, firstLanguage: string, wanted: string[] = LANGUAGES): Promise<void> {
    if (this.started) {
      return;
    }
    this.started = true;
    this.resources = rm;
    const order: string[] = [];
    if (wanted.includes(firstLanguage) || wanted.length === 0) {
      order.push(firstLanguage);
    }
    for (let i: number = 0; i < wanted.length; i++) {
      if (!order.includes(wanted[i])) {
        order.push(wanted[i]);
      }
    }
    for (let i: number = 0; i < order.length; i++) {
      await this.loadOnce(rm, order[i]);
    }
  }

  /** Sorgt dafür, dass das Wörterbuch der Sprache geladen wird (einmal; wirkt erst nach load). */
  ensure(language: string): void {
    const rm: resourceManager.ResourceManager | undefined = this.resources;
    if (rm === undefined || !this.started || this.requested.has(language) || !KNOWN.includes(language)) {
      return;
    }
    this.loadOnce(rm, language).catch((err: Error): void => {
      Log.fail('Wörterbuch', `${language} konnte nicht nachgeladen werden`, err);
    });
  }

  private async loadOnce(rm: resourceManager.ResourceManager, language: string): Promise<void> {
    if (this.requested.has(language) || !KNOWN.includes(language)) {
      return;
    }
    this.requested.add(language);
    await this.loadOne(rm, language);
  }

  private async readFile(rm: resourceManager.ResourceManager, file: string): Promise<Uint8Array | undefined> {
    try {
      return await rm.getRawFileContent(file);
    } catch (e) {
      Log.fail('Wörterbuch', `${file} nicht lesbar`, e as Error);
      return undefined;
    }
  }

  private async loadOne(rm: resourceManager.ResourceManager, language: string): Promise<void> {
    const file: string = `dict_${language}.tdb`;
    const bytes: Uint8Array | undefined = await this.readFile(rm, file);
    if (bytes === undefined) {
      return;
    }
    const header: TdbHeader | undefined = TdbHeader.read(bytes);
    if (header === undefined) {
      Log.error('Wörterbuch', `${file} ist keine gültige Wörterbuchdatei`);
      return;
    }
    const loader: DictionaryLoader = new DictionaryLoader(bytes, header, (dictionary: Dictionary | undefined): void => {
      if (dictionary === undefined) {
        Log.error('Wörterbuch', `${file} ist beschädigt`);
        return;
      }
      this.dictionaries.set(language, dictionary);
      Log.info('Wörterbuch', `${file}: ${dictionary.size} Einträge geladen`);
      if (this.onReady !== undefined) {
        this.onReady();
      }
    });
    loader.start();
  }
}
