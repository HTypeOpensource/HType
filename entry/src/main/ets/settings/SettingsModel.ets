import { common } from '@kit.AbilityKit';
import { Log } from '../common/Log';
import {
  AppPeer, AppPeerHost, CLEAR_CRASH, CLEAR_STATS, CommonEventTransport, PeerItem, PeerReport, SystemPeerClock
} from '../common/PeerLink';
import { WindowInfo } from '../common/WindowInfo';
import { KEY_HEIGHT_MAX, KEY_HEIGHT_MIN, KEY_HEIGHT_STEP, KeyboardSettings, SettingKey } from '../keyboard/KeyboardSettings';
import { joinActive } from '../keyboard/lang/Languages';
import { autocorrectValueOf } from '../keyboard/predict/AutocorrectLevel';
import { CRASH_FILE } from '../keyboard/guard/CrashLog';
import { RUN_FILE } from '../keyboard/guard/RunLog';
import { DEVSTATS_FILE } from '../keyboard/DevStatsFile';
import { PersonalFileIo } from '../keyboard/predict/PersonalDictionary';
import { SandboxFileIo } from '../keyboard/predict/PersonalStorage';
import { SettingsStore } from '../keyboard/SettingsStore';

/** Datei mit den Einstellungen der App selbst (nur die Wahl der klassischen Navigation); die Tastatur liest sie nie. */
export const APP_FILE: string = 'app.json';
const CLASSIC_NAV_KEY: string = 'classic_nav';
const TAG: string = 'Einstellungs-App';

/**
 * Die Einstellungen der Tastatur für die Seiten der App. Es gibt eine Instanz für alle Seiten.
 *
 * Teil 40: Die Tastatur läuft in einer eigenen Sandbox und sieht die Dateien der App nicht (und umgekehrt). Jede Änderung wird
 * deshalb in der Datei der App gespeichert, damit die Seiten sie sofort zeigen, und zusätzlich als Nachricht an die Tastatur
 * gesendet (AppPeer in common/PeerLink.ets). Die Tastatur antwortet mit ihrem Stand; daraus holt keyboardState() nach, was sie
 * selbst geändert hat (Sprachwechsel, Schnelleinstellungen). Solange die Tastatur nicht antwortet, bleibt die Änderung
 * vorgemerkt und geht beim nächsten Eingabefeld hinaus.
 */
@ObservedV2
export class SettingsModel implements AppPeerHost {
  private static instance: SettingsModel | undefined = undefined;

  @Trace ready: boolean = false;
  /** Klassische Navigation (Tabs und Navigation mit Weichzeichner) statt der schwebenden HDS-Navigation. */
  @Trace classicNav: boolean = false;

  @Trace numberRow: boolean = false;
  @Trace keyPreview: boolean = true;
  @Trace doubleSpace: boolean = true;
  @Trace holdSpaces: boolean = false;
  /** Teil 62: Art, ein Wort im Feld zu ersetzen (0 wie bisher, 1 Pause, 2 markieren, 3 Vorschautext). */
  @Trace replaceMode: number = 0;
  @Trace autoCap: boolean = true;
  @Trace keyHeight: number = 100;
  @Trace language: string = 'de';
  /** Aktive Sprachen, durch Komma getrennt (Teil 26). */
  @Trace activeLanguages: string = 'de';
  /** Deutsche Tastenanordnung: 0 wie bisher, 1 QWERTZ erweitert (Teil 26). */
  @Trace germanLayout: number = 0;
  @Trace autocorrect: number = 2;
  @Trace suggestions: boolean = true;
  @Trace learning: boolean = true;
  @Trace devMode: boolean = false;
  @Trace touchOverlay: boolean = false;
  @Trace swipe: boolean = true;
  @Trace spaceCursor: boolean = true;
  @Trace keyChoice: boolean = true;
  @Trace clipboard: boolean = false;
  @Trace clipSuggest: boolean = true;
  @Trace emailMemory: boolean = true;
  @Trace bilingual: boolean = true;
  @Trace themeMode: number = 0;
  @Trace glass: number = 0;
  @Trace accent: number = 0;
  @Trace edge: number = 1;
  @Trace oneHand: number = 0;
  @Trace hapticLevel: number = 2;
  @Trace soundLevel: number = 0;
  @Trace keyAnimation: number = 0;
  @Trace followImmersive: boolean = false;
  /** Zählt jede Änderung der Verbindung zur Tastatur (Nachricht gesendet oder empfangen); die Statuszeile hängt daran. */
  @Trace linkTick: number = 0;
  /** Zählt die Berichte, die die Tastatur geschickt hat; die Entwickler-Seite liest dann ihre Dateien neu. */
  @Trace reportTick: number = 0;

  private readonly settings: KeyboardSettings = new KeyboardSettings();
  private readonly app: SettingsStore = new SettingsStore();
  private dir: string = '';
  private peer: AppPeer | undefined = undefined;

  static get(): SettingsModel {
    const existing: SettingsModel | undefined = SettingsModel.instance;
    if (existing !== undefined) {
      return existing;
    }
    const created: SettingsModel = new SettingsModel();
    SettingsModel.instance = created;
    created.openFromWindow();
    return created;
  }

  /** Der Ordner der App; die Tastatur hat einen eigenen und sieht ihn nicht. Leer, solange es keinen Kontext gibt. */
  filesDir(): string {
    return this.dir;
  }

  /** Öffnet die Dateien im App-Ordner und liest die Werte. Ein zweiter Aufruf liest nur neu. */
  open(filesDir: string): void {
    if (filesDir.length === 0) {
      return;
    }
    if (this.dir !== filesDir) {
      this.dir = filesDir;
      this.settings.loadFrom(filesDir);
      this.app.attach(new SandboxFileIo(filesDir, APP_FILE, TAG));
      this.app.load();
      this.classicNav = this.app.getBool(CLASSIC_NAV_KEY, false);
      this.ready = true;
      this.pull();
      this.startPeer();
      return;
    }
    this.refresh();
  }

  /** Holt nach, was die Tastatur selbst geändert hat, und fragt sie nach ihrem Stand. */
  refresh(): void {
    if (this.dir.length > 0 && this.settings.reloadIfChanged()) {
      this.pull();
    }
    const current: AppPeer | undefined = this.peer;
    if (current !== undefined) {
      current.ask();
    }
  }

  setFlag(key: SettingKey, value: boolean): void {
    this.settings.setBool(key, value);
    this.pull();
    this.send([PeerItem.number(key, value ? 1 : 0)]);
  }

  /** Stufe oder Zahl setzen; die Tastenhöhe wird auf Schritte und Grenzen der Tastatur gebracht. */
  setLevel(key: SettingKey, value: number): void {
    let sent: number = value;
    if (key === SettingKey.KEY_HEIGHT) {
      const stepped: number = Math.round(value / KEY_HEIGHT_STEP) * KEY_HEIGHT_STEP;
      sent = Math.min(KEY_HEIGHT_MAX, Math.max(KEY_HEIGHT_MIN, stepped));
    }
    this.settings.setNumber(key, sent);
    this.pull();
    this.send([PeerItem.number(key, sent)]);
  }

  /**
   * Text setzen (Sprache, aktive Sprachen). Die Schreibsprache gehört immer zu den aktiven Sprachen, deshalb ändert sich je nach
   * Schlüssel auch der andere Wert; beide gehen an die Tastatur.
   */
  setText(key: SettingKey, value: string): void {
    this.settings.setString(key, value);
    this.pull();
    this.send([
      PeerItem.text(SettingKey.LANGUAGE, this.settings.language),
      PeerItem.text(SettingKey.ACTIVE_LANGUAGES, joinActive(this.settings.activeLanguages))
    ]);
  }

  /** Alle Einstellungen der Tastatur auf die Standardwerte (die Navigation der App bleibt). */
  resetSettings(): boolean {
    const ok: boolean = this.settings.resetAll();
    this.pull();
    this.send(this.settings.items());
    return ok;
  }

  /** „Alle Daten löschen“ ist in der App ausgeführt: Die Tastatur soll ebenfalls vergessen und ihre Einstellungen zurücksetzen. */
  sendErase(now: number): void {
    const current: AppPeer | undefined = this.peer;
    if (current === undefined) {
      return;
    }
    // Nach dem Löschen gelten die Standardwerte, unabhängig davon, ob die Seiten sie schon neu eingelesen haben.
    current.setItems(new KeyboardSettings().items());
    current.erase(now);
  }

  /** Fragt die Tastatur nach ihrem Bericht (Lebenslauf, letzter Fehler, Messwerte). */
  askReport(): void {
    const current: AppPeer | undefined = this.peer;
    if (current !== undefined) {
      current.askReport();
    }
  }

  /** Löscht auch auf der Seite der Tastatur den Fehlervermerk samt Lebenslauf. */
  clearKeyboardCrash(): void {
    const current: AppPeer | undefined = this.peer;
    if (current !== undefined) {
      current.clearReport(CLEAR_CRASH);
    }
  }

  /** Löscht auch auf der Seite der Tastatur die Messwerte. */
  clearKeyboardStats(): void {
    const current: AppPeer | undefined = this.peer;
    if (current !== undefined) {
      current.clearReport(CLEAR_STATS);
    }
  }

  /** Anzahl der Änderungen, die die Tastatur noch nicht bestätigt hat. */
  linkPending(): number {
    const current: AppPeer | undefined = this.peer;
    return current === undefined ? 0 : current.pendingCount();
  }

  /** Wann die Tastatur zuletzt etwas gesendet hat (Millisekunden seit 1970; 0: noch nie). */
  linkHeardAt(): number {
    const current: AppPeer | undefined = this.peer;
    return current === undefined ? 0 : current.heardAt;
  }

  /** Hat sich die Tastatur in den letzten Minuten gemeldet? */
  linkAlive(): boolean {
    const current: AppPeer | undefined = this.peer;
    return current !== undefined && current.alive();
  }

  /** Der letzte Fehler des Übertragungswegs; leer, wenn es keinen gab. */
  linkError(): string {
    const current: AppPeer | undefined = this.peer;
    return current === undefined ? '' : current.lastError();
  }

  /** AppPeerHost: Die Tastatur hat ihren Stand gemeldet. Er gilt, darüber liegen die Änderungen, die sie noch nicht bestätigt hat. */
  keyboardState(text: string, pending: PeerItem[]): void {
    if (this.dir.length === 0 || !this.settings.importText(text)) {
      return;
    }
    for (let i: number = 0; i < pending.length; i++) {
      this.settings.applyItem(pending[i]);
    }
    this.pull();
  }

  /** AppPeerHost: Der Bericht der Tastatur ist da; die drei Dateien liegen danach im Ordner der App, wo die Entwickler-Seite sie liest. */
  keyboardReport(report: PeerReport): void {
    if (this.dir.length === 0) {
      return;
    }
    this.mirror(RUN_FILE, report.run);
    this.mirror(CRASH_FILE, report.crash);
    this.mirror(DEVSTATS_FILE, report.stats);
    this.reportTick++;
  }

  /** AppPeerHost: Die Verbindung hat sich bewegt. */
  linkChanged(): void {
    this.linkTick++;
  }

  setClassicNav(on: boolean): void {
    this.classicNav = on;
    this.app.putBool(CLASSIC_NAV_KEY, on);
  }

  /** Setzt die Ansicht der App zurück (für „Alle Daten löschen“). */
  resetApp(): void {
    this.app.reset();
    this.classicNav = false;
  }

  private send(items: PeerItem[]): void {
    const current: AppPeer | undefined = this.peer;
    if (current !== undefined) {
      current.setItems(items);
    }
  }

  /** Legt den Text als Datei im Ordner der App ab; leerer Text entfernt die Datei (die Tastatur hat sie nicht). */
  private mirror(name: string, text: string): void {
    const io: PersonalFileIo = new SandboxFileIo(this.dir, name, TAG);
    if (text.length === 0) {
      io.remove();
    } else {
      io.write(text);
    }
  }

  private startPeer(): void {
    if (this.peer !== undefined) {
      return;
    }
    try {
      const created: AppPeer = new AppPeer(new CommonEventTransport(), this, new SystemPeerClock());
      this.peer = created;
      created.start();
    } catch (e) {
      Log.fail(TAG, 'Verbindung zur Tastatur nicht gestartet', e as Error);
    }
  }

  private openFromWindow(): void {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined) {
      Log.warn(TAG, 'Kein Ability-Kontext, Speicherort unbekannt');
      return;
    }
    this.open(context.filesDir);
  }

  /** Spiegelt die Werte der Einstellungen in die beobachteten Felder. */
  private pull(): void {
    const s: KeyboardSettings = this.settings;
    this.numberRow = s.numberRow;
    this.keyPreview = s.keyPreview;
    this.doubleSpace = s.doubleSpace;
    this.holdSpaces = s.holdSpaces;
    this.replaceMode = s.replaceMode;
    this.autoCap = s.autoCap;
    this.keyHeight = s.keyHeight;
    this.language = s.language;
    this.activeLanguages = joinActive(s.activeLanguages);
    this.germanLayout = s.germanLayout;
    this.autocorrect = autocorrectValueOf(s.autocorrect);
    this.suggestions = s.suggestions;
    this.learning = s.learning;
    this.devMode = s.devMode;
    this.touchOverlay = s.touchOverlay;
    this.swipe = s.swipe;
    this.spaceCursor = s.spaceCursor;
    this.keyChoice = s.keyChoice;
    this.clipboard = s.clipboard;
    this.clipSuggest = s.clipSuggest;
    this.emailMemory = s.emailMemory;
    this.bilingual = s.bilingual;
    this.themeMode = s.themeMode;
    this.glass = s.glass;
    this.accent = s.accent;
    this.edge = s.edge;
    this.oneHand = s.oneHand;
    this.hapticLevel = s.hapticLevel;
    this.soundLevel = s.soundLevel;
    this.keyAnimation = s.keyAnimation;
    this.followImmersive = s.followImmersive;
  }
}
