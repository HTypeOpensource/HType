import { InputMethodExtensionContext } from '@kit.IMEKit';
import { resourceManager } from '@kit.LocalizationKit';
import { Log } from '../common/Log';
import { DevSimulation } from './DevSimulation';
import { CursorStyle } from './CursorPilot';
import { Haptics } from './Haptics';
import { InputEngine } from './InputEngine';
import { KeyActions } from './KeyActions';
import { KeyboardSettings } from './KeyboardSettings';
import { ReplaceMode } from './ReplaceMode';
import { KeyboardLink } from './PeerBridge';
import { SettingsWatcher } from './SettingsWatcher';
import { KeyboardState } from './KeyboardState';
import { dictionaryLanguage, dictionaryLanguagesOf, LANG_DE } from './lang/Languages';
import { LookActions } from './look/LookActions';
import { DictionaryStore } from './predict/DictionaryStore';
import { PersonalDictionary } from './predict/PersonalDictionary';
import { CLIPS_FILE } from './clip/ClipboardStorage';
import { EMAIL_FILE } from './email/EmailMemory';
import { EMOJI_FILE } from './emoji/EmojiRecent';
import { SandboxFileIo, TOUCH_FILE } from './predict/PersonalStorage';
import { DEVSTATS_FILE, DevStatsFile } from './DevStatsFile';
import { Metrics } from './Metrics';
import { PersonalFileIo } from './predict/PersonalDictionary';
import { TouchRouter } from './TouchRouter';

/** Name der Emoji-Datei in resources/rawfile. */
const EMOJI_RAW_FILE: string = 'emoji_de.txt';

/**
 * Gemeinsamer Zustand der Tastatur. Die Panel-Oberfläche und der Controller im Tastaturprozess teilen
 * sich genau diese eine Instanz.
 */
export class KeyboardRuntime {
  private static instance: KeyboardRuntime | undefined = undefined;

  readonly settings: KeyboardSettings = new KeyboardSettings();
  readonly state: KeyboardState = new KeyboardState();
  readonly engine: InputEngine = new InputEngine();
  readonly haptics: Haptics = new Haptics(this.state);
  readonly dictionaries: DictionaryStore = new DictionaryStore();
  readonly personal: PersonalDictionary = new PersonalDictionary();
  readonly actions: KeyActions;
  /** Erscheinungsbild und Rückmeldung (Darstellung, Glas, Akzent, Rand, Einhandmodus, Vibration, Ton). */
  readonly look: LookActions;
  readonly router: TouchRouter;
  readonly simulation: DevSimulation;
  /** Sieht nach, ob die Einstellungs-App etwas geändert hat, solange ein Eingabefeld offen ist. */
  readonly watcher: SettingsWatcher;
  /** Datei für die Messwerte (die Einstellungs-App zeigt sie an); erst nach init() da. */
  private statsIo: PersonalFileIo | undefined = undefined;
  /** Verbindung zur Einstellungs-App (Teil 40); gestartet nach init(). */
  private link: KeyboardLink | undefined = undefined;

  private constructor() {
    this.actions = new KeyActions(this.state, this.engine, this.settings, this.dictionaries, this.personal);
    this.engine.slowFields = (): boolean => this.state.holdSpaces;
    this.engine.replaceMode = (): ReplaceMode => this.state.replaceMode;
    // Teil 49: Die Schritte des Cursors gehen gebündelt hinaus (in EasyAbroad und Droitong bestätigt); „Alt“ bleibt in der Entwickleranzeige wählbar.
    this.engine.setCursorStyle(CursorStyle.STANDARD);
    this.look = new LookActions(this.state, this.settings);
    this.router = new TouchRouter(this.state, this.actions, this.haptics);
    this.simulation = new DevSimulation(this.state, this.dictionaries);
    this.watcher = new SettingsWatcher((): void => {
      this.actions.syncSettings();
    });
    this.engine.onContextChanged = (): void => {
      this.actions.onContextChanged();
    };
    this.state.touchResetHook = (): void => {
      this.router.cancelAll();
    };
    this.dictionaries.onReady = (): void => {
      this.actions.onDictionariesChanged();
    };
    this.state.fieldStopHook = (): void => {
      this.watcher.stop();
      this.actions.onFieldStop();
      // Das zuletzt getippte Wort steht, sobald das Feld endet; danach werden Wörterbuch und Anpassung gesichert.
      this.state.adaptation.confirmStaged();
      this.state.adaptation.flush();
      this.personal.flush();
      this.saveStats();
    };
  }

  static get(): KeyboardRuntime {
    const existing: KeyboardRuntime | undefined = KeyboardRuntime.instance;
    if (existing !== undefined) {
      return existing;
    }
    const created: KeyboardRuntime = new KeyboardRuntime();
    KeyboardRuntime.instance = created;
    return created;
  }

  /** Sichert die Messwerte für die Einstellungs-App, solange die Entwickleranzeige an ist. */
  private saveStats(): void {
    const io: PersonalFileIo | undefined = this.statsIo;
    if (io !== undefined && this.settings.devMode) {
      DevStatsFile.save(io, Metrics.get().snapshot(), Date.now());
    }
  }

  /**
   * Teil 40: Beginnt, mit der Einstellungs-App Nachrichten auszutauschen. Ohne diese Verbindung kämen Einstellungen der App nie
   * bei der Tastatur an (eigene Sandbox, siehe common/PeerLink.ets). Ein Fehler hier darf die Tastatur nicht stören.
   */
  startPeer(ctx: InputMethodExtensionContext): void {
    if (this.link !== undefined) {
      return;
    }
    try {
      const created: KeyboardLink = new KeyboardLink(this.settings, this.actions, ctx.filesDir, (): void => {
        this.saveStats();
      });
      this.link = created;
      created.start();
    } catch (e) {
      Log.fail('Verbindung', 'Start fehlgeschlagen', e as Error);
    }
  }

  /** Ein Eingabefeld beginnt: Die App erfährt, dass die Tastatur läuft. */
  announcePeer(): void {
    const current: KeyboardLink | undefined = this.link;
    if (current !== undefined) {
      current.announce();
    }
  }

  /** Beendet die Verbindung; mehrfach aufrufbar. */
  stopPeer(): void {
    const current: KeyboardLink | undefined = this.link;
    this.link = undefined;
    if (current !== undefined) {
      current.stop();
    }
  }

  /** Liest eine Datei aus resources/rawfile; undefined, wenn sie fehlt oder nicht lesbar ist. */
  private static async readRaw(rm: resourceManager.ResourceManager, file: string): Promise<Uint8Array | undefined> {
    try {
      return await rm.getRawFileContent(file);
    } catch (e) {
      Log.fail('Emoji', `${file} nicht lesbar`, e as Error);
      return undefined;
    }
  }

  static release(): void {
    const existing: KeyboardRuntime | undefined = KeyboardRuntime.instance;
    if (existing !== undefined) {
      existing.shutdown();
      existing.haptics.release();
    }
    KeyboardRuntime.instance = undefined;
  }

  /**
   * Die Tastatur wird beendet (Teil 29): Zeitgeber anhalten, laufende Berührungen verwerfen und sichern, was nur im
   * Arbeitsspeicher steht. Vorher liefen vorgemerkte Berechnungen, der Aufbau des Wisch-Index und das Nachsehen nach
   * Einstellungen weiter und hielten den alten Zustand fest; das letzte Wort eines Feldes, das nie „beendet“ wurde, ging
   * verloren. Der Aufruf ist gefahrlos mehrmals möglich.
   */
  shutdown(): void {
    this.stopPeer();
    this.watcher.stop();
    this.router.cancelAll();
    this.actions.shutdown();
    this.engine.detach();
    this.state.adaptation.confirmStaged();
    this.state.adaptation.flush();
    this.personal.flush();
  }

  /**
   * Einstellungen laden und auf die Oberfläche anwenden, dann das persönliche Wörterbuch aus dem App-Speicher
   * lesen; die Wörterbücher laden danach im Hintergrund.
   */
  async init(ctx: InputMethodExtensionContext): Promise<void> {
    await this.settings.load(ctx);
    // Die Anpassung zuerst laden: applySettings baut das Layout, und das Tippmodell bekommt gleich seine Versätze.
    this.state.adaptation.attach(new SandboxFileIo(ctx.filesDir, TOUCH_FILE, 'Tippanpassung'));
    this.state.applySettings(this.settings);
    this.haptics.attach(ctx.cacheDir);
    this.state.adaptation.setGeometry(this.settings.keyHeight, this.settings.numberRow);
    this.personal.attach(new SandboxFileIo(ctx.filesDir));
    this.statsIo = new SandboxFileIo(ctx.filesDir, DEVSTATS_FILE, 'Messwerte');
    // Nur die fixierten Einträge des Verlaufs der Zwischenablage liegen auf dem Gerät.
    this.actions.clipboard.attach(new SandboxFileIo(ctx.filesDir, CLIPS_FILE, 'Zwischenablage'));
    // Gemerkte E-Mail-Adressen (Teil 29).
    this.actions.emails.attach(new SandboxFileIo(ctx.filesDir, EMAIL_FILE, 'E-Mail'));
    // Zuletzt benutzte Emoji und Hautton; die Emoji-Datei selbst wird erst beim ersten Öffnen der Emoji-Ebene gelesen.
    const rm: resourceManager.ResourceManager = ctx.resourceManager;
    this.actions.emoji.attach(new SandboxFileIo(ctx.filesDir, EMOJI_FILE, 'Emoji'),
      (): Promise<Uint8Array | undefined> => KeyboardRuntime.readRaw(rm, EMOJI_RAW_FILE));
    const first: string | undefined = dictionaryLanguage(this.state.language);
    const wanted: string[] = dictionaryLanguagesOf(this.state.activeLanguages, this.state.bilingual);
    this.dictionaries.load(ctx.resourceManager, first !== undefined ? first : LANG_DE, wanted.length > 0 ? wanted : [LANG_DE])
      .catch((err: Error): void => {
        Log.fail('Wörterbuch', 'Laden fehlgeschlagen', err);
      });
  }
}
