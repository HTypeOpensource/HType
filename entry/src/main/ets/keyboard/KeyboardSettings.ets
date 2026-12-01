import { preferences } from '@kit.ArkData';
import { InputMethodExtensionContext } from '@kit.IMEKit';
import { Log } from '../common/Log';
import { PeerItem } from '../common/PeerLink';
import {
  accentIdOf, EdgeLevel, edgeLevelOf, GlassLevel, glassLevelOf, HapticLevel, hapticLevelOf, KeyAnimation, keyAnimationOf,
  OneHand, oneHandOf, SoundLevel, soundLevelOf, ThemeMode, themeModeOf
} from './look/Appearance';
import {
  GermanLayout, germanLayoutOf, isActive, joinActive, languageOf, parseActive, usableLanguage, withActive
} from './lang/Languages';
import { AutocorrectLevel, autocorrectLevelOf, autocorrectValueOf } from './predict/AutocorrectLevel';
import { ReplaceMode, replaceModeOf } from './ReplaceMode';
import { SandboxFileIo } from './predict/PersonalStorage';
import { LEGACY_DONE_KEY, SETTINGS_FILE, SettingsStore } from './SettingsStore';

export enum SettingKey {
  NUMBER_ROW = 'number_row',
  KEY_PREVIEW = 'key_preview',
  /** Früherer Schalter für die Haptik (Teil 1 bis 18); nur noch zum Übernehmen in HAPTIC_LEVEL gelesen. */
  HAPTICS = 'haptics',
  DOUBLE_SPACE = 'double_space',
  HOLD_SPACES = 'hold_spaces',
  /** Wie ein Wort ersetzt wird (Teil 62): 0 wie bisher, 1 mit Pause, 2 markieren und überschreiben, 3 Vorschautext. */
  REPLACE_MODE = 'replace_mode',
  AUTO_CAP = 'auto_cap',
  KEY_HEIGHT = 'key_height',
  LANGUAGE = 'language',
  /** Aktive Sprachen, durch Komma getrennt (Teil 26); die Tastatur wechselt nur zwischen ihnen. */
  ACTIVE_LANGUAGES = 'active_languages',
  /** Deutsche Tastenanordnung: 0 wie bisher, 1 QWERTZ erweitert mit Ä, Ö, Ü und ß auf den Reihen (Teil 26). */
  GERMAN_LAYOUT = 'german_layout',
  AUTOCORRECT = 'autocorrect',
  SUGGESTIONS = 'suggestions',
  LEARNING = 'learning',
  DEV_MODE = 'dev_mode',
  TOUCH_OVERLAY = 'touch_overlay',
  SWIPE = 'swipe',
  SPACE_CURSOR = 'space_cursor',
  /** Tastenwahl mit Wörterbuch (Teil 72): Berührung nahe der Tastengrenze wird mit dem Wort zusammen bewertet. */
  KEY_CHOICE = 'key_choice',
  CLIPBOARD = 'clipboard',
  /** Kopierten Text in der Leiste zum Einfügen anbieten (Teil 29). */
  CLIP_SUGGEST = 'clip_suggest',
  /** Eingegebene E-Mail-Adressen merken und in E-Mail-Feldern anbieten (Teil 29). */
  EMAIL_MEMORY = 'email_memory',
  BILINGUAL = 'bilingual',
  LAST_SUBTYPE = 'last_subtype',
  THEME_MODE = 'theme_mode',
  GLASS = 'glass',
  ACCENT = 'accent',
  EDGE = 'edge',
  ONE_HAND = 'one_hand',
  HAPTIC_LEVEL = 'haptic_level',
  SOUND_LEVEL = 'sound_level',
  /** Animation beim Tippen einer Taste: iOS (Voreinstellung), Sanft oder Gboard (Teil 25). */
  KEY_ANIMATION = 'key_animation',
  /** Farbwunsch der App (immersives Licht) übernehmen; standardmäßig aus (Teil 22). */
  FOLLOW_IMMERSIVE = 'follow_immersive',
  /** Zeitpunkt (Millisekunden seit 1970), zu dem die App „Alle Daten löschen“ ausgeführt hat; die Tastatur vergisst dann auch ihren Arbeitsspeicher. */
  ERASED_AT = 'erased_at',
  /** Stand der Standardwerte, die die Tastatur einmal über gespeicherte Werte gelegt hat (Teil 21: nur Deutsch). */
  DEFAULTS_REV = 'defaults_rev'
}

/** Schlüssel mit Zahlen- oder Schalterwerten, die die App über die Verbindung ändern darf (Teil 40). */
const REMOTE_NUMBER_KEYS: SettingKey[] = [
  SettingKey.NUMBER_ROW, SettingKey.KEY_PREVIEW, SettingKey.DOUBLE_SPACE, SettingKey.HOLD_SPACES, SettingKey.AUTO_CAP,
  SettingKey.SUGGESTIONS, SettingKey.LEARNING, SettingKey.DEV_MODE, SettingKey.TOUCH_OVERLAY, SettingKey.SWIPE,
  SettingKey.SPACE_CURSOR, SettingKey.KEY_CHOICE, SettingKey.CLIPBOARD, SettingKey.CLIP_SUGGEST, SettingKey.EMAIL_MEMORY,
  SettingKey.BILINGUAL,
  SettingKey.FOLLOW_IMMERSIVE, SettingKey.KEY_HEIGHT, SettingKey.GERMAN_LAYOUT, SettingKey.AUTOCORRECT,
  SettingKey.THEME_MODE, SettingKey.GLASS, SettingKey.ACCENT, SettingKey.EDGE, SettingKey.ONE_HAND,
  SettingKey.HAPTIC_LEVEL, SettingKey.SOUND_LEVEL, SettingKey.KEY_ANIMATION, SettingKey.REPLACE_MODE
];
/** Schlüssel mit Textwerten, die die App über die Verbindung ändern darf. Löschvermerk, Stand der Standardwerte und letzter Untermodus gehören der Tastatur. */
const REMOTE_TEXT_KEYS: SettingKey[] = [SettingKey.LANGUAGE, SettingKey.ACTIVE_LANGUAGES];

/** Der Schlüssel zu einem Namen von außen; undefined für alles, was die App nicht ändern darf (Teil 40). */
export function settingKeyOf(name: string): SettingKey | undefined {
  for (let i: number = 0; i < REMOTE_NUMBER_KEYS.length; i++) {
    const own: string = REMOTE_NUMBER_KEYS[i];
    if (own === name) {
      return REMOTE_NUMBER_KEYS[i];
    }
  }
  for (let i: number = 0; i < REMOTE_TEXT_KEYS.length; i++) {
    const own: string = REMOTE_TEXT_KEYS[i];
    if (own === name) {
      return REMOTE_TEXT_KEYS[i];
    }
  }
  return undefined;
}

export const KEY_HEIGHT_MIN: number = 85;
export const KEY_HEIGHT_MAX: number = 140;
export const KEY_HEIGHT_STEP: number = 5;

/** Name der früheren Ablage (Preferences im Tastaturprozess, bis Teil 19); wird nur noch einmal übernommen. */
const LEGACY_STORE_NAME: string = 'tasta_settings';
const TAG: string = 'Einstellungen';
/**
 * Stand der Standardwerte: ab 2 gilt „nur Deutsch“ (Deutsch und Englisch zusammen aus), ab 3 eine deckende Tastaturfläche
 * („Glas: Aus“) ohne Übernahme des immersiven Lichts der Apps, ab 4 gibt es die Liste der aktiven Sprachen.
 */
const DEFAULTS_REV_NOW: number = 4;

/**
 * Einstellungen der Tastatur. Jede Seite (Tastatur und Einstellungs-App) hat ihre eigene kleine Datei im eigenen Ordner „files“:
 * Die Tastatur läuft in einer eigenen Sandbox und sieht den Ordner der App nicht (Teil 40; bis Teil 39 war das ein Irrtum). Beide
 * Dateien halten denselben Stand, weil die Seiten sich Änderungen als Nachrichten schicken (common/PeerLink.ets: items() und
 * applyItem() sind die Schnittstelle dafür). Preferences taugen für die Datei nicht, weil Huawei sie von mehreren Prozessen aus
 * nicht empfiehlt. reloadIfChanged bleibt für den Fall, dass ein Ordner doch einmal geteilt wird.
 */
export class KeyboardSettings {
  numberRow: boolean = false;
  keyPreview: boolean = true;
  doubleSpace: boolean = true;
  /** Teil 38: Leerzeichen hinter Wörtern immer kurz zurückhalten (für träge Felder in EasyAbroad und Droitong), unabhängig von der Messung. */
  holdSpaces: boolean = false;
  /** Teil 62: Art, ein Wort im Feld zu ersetzen; „wie bisher“ ist die Voreinstellung. */
  replaceMode: ReplaceMode = ReplaceMode.DIRECT;
  autoCap: boolean = true;
  keyHeight: number = 100;
  language: string = 'de';
  /** Aktive Sprachen als Liste in fester Reihenfolge; mindestens eine, die Schreibsprache gehört immer dazu. */
  activeLanguages: string[] = ['de'];
  /** Deutsche Tastenanordnung (gilt auch für die Umschrift in arabische Schrift). */
  germanLayout: GermanLayout = GermanLayout.STANDARD;
  autocorrect: AutocorrectLevel = AutocorrectLevel.NORMAL;
  /** Vorschlagsleiste zeigt Vorschläge. */
  suggestions: boolean = true;
  /** Die Tastatur lernt Wörter und Wortpaare aus dem Getippten. */
  learning: boolean = true;
  /** Entwickleranzeige (Messwerte) in den Schnelleinstellungen. */
  devMode: boolean = false;
  /** Overlay des Tippmodells (Berührungspunkte und wahrscheinlichste Tasten); wirkt nur mit Entwickleranzeige. */
  touchOverlay: boolean = false;
  /**
   * Wischen über die Buchstaben statt Tippen: Die Tastatur zeigt die Spur, sucht das Wort und fügt es mit
   * Leerzeichen ein. Standardmäßig an (wer die Einstellung nie geändert hat, hat das Wischen ab Teil 13 an); in
   * Passwort-, Zahlen-, E-Mail- und Adressfeldern bleibt es aus.
   */
  swipe: boolean = true;
  /** Auf der Leertaste nach links oder rechts wischen bewegt den Cursor im Text (ein kurzes Tippen bleibt ein Leerzeichen). */
  spaceCursor: boolean = true;
  /**
   * Tastenwahl mit Wörterbuch (Teil 72): Trifft ein Finger die Grenze zwischen zwei Tasten, entscheidet die Tastatur
   * nach Berührung und Wörterbuch zusammen, welcher Buchstabe gemeint war. Standardmäßig an.
   */
  keyChoice: boolean = true;
  /**
   * Verlauf der Zwischenablage (Teil 15). Standardmäßig aus. Er füllt sich nur über den Einfügen-Knopf des Systems,
   * weil das Mitlesen aller Kopiervorgänge eine eingeschränkte Berechtigung braucht, die diese private Version nicht hat.
   */
  clipboard: boolean = false;
  /**
   * Kopierten Text in der Leiste anbieten (Teil 29), wie bei Gboard. Mit der Berechtigung zum Lesen der Zwischenablage zeigt die
   * Leiste den Text; ohne sie den Einfügen-Knopf des Systems. Standardmäßig an.
   */
  clipSuggest: boolean = true;
  /** E-Mail-Adressen merken und in E-Mail-Feldern vorschlagen (Teil 29). Standardmäßig an; die Liste bleibt auf dem Gerät. */
  emailMemory: boolean = true;
  /**
   * Deutsch und Englisch zusammen (Teil 17): Die Vorschläge folgen der Sprache der letzten Wörter und mischen beim
   * Vollenden eines Wortes Treffer der anderen Sprache hinzu. Standardmäßig aus (Teil 21): Wer Deutsch schreibt, bekommt
   * ausschließlich deutsche Vorschläge und Korrekturen und kein Sprachfeld in der Leiste.
   */
  bilingual: boolean = false;
  /** Darstellung (Teil 19): dem System folgen oder fest hell beziehungsweise dunkel. */
  themeMode: ThemeMode = ThemeMode.AUTO;
  /** Glas-Stärke (Teil 19); ab Teil 22 ist „Aus“ (deckende Fläche wie bei iOS) die Voreinstellung. */
  glass: GlassLevel = GlassLevel.OFF;
  /** Nummer der Akzentfarbe, 0 ist die Farbe des Systems. */
  accent: number = 0;
  /** Randlinie der Tasten; „Dünn“ ist das Aussehen davor. */
  edge: EdgeLevel = EdgeLevel.THIN;
  /** Einhandmodus (nur auf dem Handy wirksam). */
  oneHand: OneHand = OneHand.OFF;
  /** Stärke der Vibration; „Mittel“ entspricht der früheren Haptik. */
  hapticLevel: HapticLevel = HapticLevel.MEDIUM;
  /** Lautstärke des Tastentons; standardmäßig aus. */
  soundLevel: SoundLevel = SoundLevel.OFF;
  /** Animation beim Tippen einer Taste; „iOS“ (ohne Übergang) ist die Voreinstellung. */
  keyAnimation: KeyAnimation = KeyAnimation.IOS;
  /**
   * Manche Apps (der Huawei-Browser, Eingabefelder mit keyboardAppearance IMMERSIVE) bitten um „immersives Licht“. Dann
   * zeichnet das System die Tastatur durchsichtig in den Farben der App und färbt die Leiste darunter mit. Standardmäßig
   * aus: Die Tastatur bleibt in jeder App gleich deckend.
   */
  followImmersive: boolean = false;
  lastSubtype: string = '';
  /** Wann die App zuletzt alle Daten gelöscht hat (0: nie). Nur die App setzt den Wert, die Tastatur liest ihn. */
  erasedAt: number = 0;

  private readonly values: SettingsStore = new SettingsStore();

  /**
   * Tastaturprozess: Datei öffnen. Gibt es die Übernahme der früheren Ablage noch nicht, werden deren Werte zuerst
   * gelesen; was die App schon in die Datei geschrieben hat, gilt vor den früheren Werten.
   */
  async load(ctx: InputMethodExtensionContext): Promise<void> {
    this.values.attach(new SandboxFileIo(ctx.filesDir, SETTINGS_FILE, TAG));
    this.values.load();
    const migrated: boolean = this.values.has(LEGACY_DONE_KEY);
    if (!migrated) {
      await this.readLegacy(ctx);
    }
    this.applyStored(this);
    if (!migrated) {
      this.values.setBool(LEGACY_DONE_KEY, true);
      this.storeAll();
    }
    this.migrateDefaults();
  }

  /**
   * Einmalig pro Stand der Standardwerte. Stand 2: Wer die Tastatur schon vor „nur Deutsch“ benutzt hat, hat „Deutsch und
   * Englisch zusammen“ noch an und die Sprache vielleicht auf Englisch; beides wird einmal auf Deutsch gestellt. Stand 3:
   * Die Glas-Stärke geht einmal auf „Aus“ (deckende Fläche) und die Übernahme des immersiven Lichts der Apps auf „Aus“.
   * Danach gilt, was der Nutzer in der App einstellt.
   */
  private migrateDefaults(): void {
    const revision: number = this.values.getNumber(SettingKey.DEFAULTS_REV, 0);
    if (revision >= DEFAULTS_REV_NOW) {
      return;
    }
    if (revision < 2) {
      this.bilingual = false;
      this.language = 'de';
      this.values.setBool(SettingKey.BILINGUAL, false);
      this.values.setString(SettingKey.LANGUAGE, 'de');
    }
    if (revision < 3) {
      this.glass = GlassLevel.OFF;
      this.followImmersive = false;
      this.values.setNumber(SettingKey.GLASS, GlassLevel.OFF);
      this.values.setBool(SettingKey.FOLLOW_IMMERSIVE, false);
    }
    if (revision < 4) {
      // Die Liste der aktiven Sprachen ist beim Lesen aus Sprache und zweisprachigen Vorschlägen entstanden; sie wird nun gespeichert.
      this.activeLanguages = withActive(this.activeLanguages, this.language, true);
      this.values.setString(SettingKey.ACTIVE_LANGUAGES, joinActive(this.activeLanguages));
    }
    this.values.setNumber(SettingKey.DEFAULTS_REV, DEFAULTS_REV_NOW);
    this.values.commit();
  }

  /** Einstellungs-App: Datei im selben Ordner öffnen; fehlende Werte gelten als Standard. */
  loadFrom(filesDir: string): void {
    this.values.attach(new SandboxFileIo(filesDir, SETTINGS_FILE, TAG));
    this.values.load();
    this.applyStored(new KeyboardSettings());
  }

  /** Hat die andere Seite die Datei geändert? Dann gelten ab jetzt ihre Werte. */
  reloadIfChanged(): boolean {
    if (!this.values.reloadIfChanged()) {
      return false;
    }
    this.applyStored(new KeyboardSettings());
    return true;
  }

  /** Alles auf die Standardwerte zurück (Datei bleibt, damit die frühere Ablage nicht wieder auflebt). */
  resetAll(): boolean {
    const ok: boolean = this.values.reset();
    this.applyStored(new KeyboardSettings());
    return ok;
  }

  /** Alle Werte, die die App über die Verbindung ändern darf, in ihrem jetzigen Stand (Teil 40). */
  items(): PeerItem[] {
    const list: PeerItem[] = [
      PeerItem.number(SettingKey.NUMBER_ROW, this.numberRow ? 1 : 0),
      PeerItem.number(SettingKey.KEY_PREVIEW, this.keyPreview ? 1 : 0),
      PeerItem.number(SettingKey.DOUBLE_SPACE, this.doubleSpace ? 1 : 0),
      PeerItem.number(SettingKey.HOLD_SPACES, this.holdSpaces ? 1 : 0),
      PeerItem.number(SettingKey.AUTO_CAP, this.autoCap ? 1 : 0),
      PeerItem.number(SettingKey.SUGGESTIONS, this.suggestions ? 1 : 0),
      PeerItem.number(SettingKey.LEARNING, this.learning ? 1 : 0),
      PeerItem.number(SettingKey.DEV_MODE, this.devMode ? 1 : 0),
      PeerItem.number(SettingKey.TOUCH_OVERLAY, this.touchOverlay ? 1 : 0),
      PeerItem.number(SettingKey.SWIPE, this.swipe ? 1 : 0),
      PeerItem.number(SettingKey.SPACE_CURSOR, this.spaceCursor ? 1 : 0),
      PeerItem.number(SettingKey.KEY_CHOICE, this.keyChoice ? 1 : 0),
      PeerItem.number(SettingKey.CLIPBOARD, this.clipboard ? 1 : 0),
      PeerItem.number(SettingKey.CLIP_SUGGEST, this.clipSuggest ? 1 : 0),
      PeerItem.number(SettingKey.EMAIL_MEMORY, this.emailMemory ? 1 : 0),
      PeerItem.number(SettingKey.BILINGUAL, this.bilingual ? 1 : 0),
      PeerItem.number(SettingKey.FOLLOW_IMMERSIVE, this.followImmersive ? 1 : 0),
      PeerItem.number(SettingKey.KEY_HEIGHT, this.keyHeight),
      PeerItem.number(SettingKey.GERMAN_LAYOUT, this.germanLayout),
      PeerItem.number(SettingKey.AUTOCORRECT, autocorrectValueOf(this.autocorrect)),
      PeerItem.number(SettingKey.THEME_MODE, this.themeMode),
      PeerItem.number(SettingKey.GLASS, this.glass),
      PeerItem.number(SettingKey.ACCENT, this.accent),
      PeerItem.number(SettingKey.EDGE, this.edge),
      PeerItem.number(SettingKey.ONE_HAND, this.oneHand),
      PeerItem.number(SettingKey.HAPTIC_LEVEL, this.hapticLevel),
      PeerItem.number(SettingKey.SOUND_LEVEL, this.soundLevel),
      PeerItem.number(SettingKey.KEY_ANIMATION, this.keyAnimation),
      PeerItem.number(SettingKey.REPLACE_MODE, this.replaceMode),
      PeerItem.text(SettingKey.LANGUAGE, this.language),
      PeerItem.text(SettingKey.ACTIVE_LANGUAGES, joinActive(this.activeLanguages))
    ];
    return list;
  }

  /**
   * Übernimmt einen Wert der App (Teil 40) und speichert ihn. false, wenn der Schlüssel unbekannt ist oder die Tastatur
   * allein verwaltet. Schalter kommen als 0 oder 1; setBool und setNumber überspringen jeweils die fremden Schlüssel.
   */
  applyItem(item: PeerItem): boolean {
    const key: SettingKey | undefined = settingKeyOf(item.key);
    if (key === undefined) {
      return false;
    }
    if (item.isText) {
      this.setString(key, item.text);
      return true;
    }
    if (!Number.isFinite(item.num)) {
      return false;
    }
    this.setBool(key, item.num !== 0);
    this.setNumber(key, key === SettingKey.KEY_HEIGHT ?
      Math.min(KEY_HEIGHT_MAX, Math.max(KEY_HEIGHT_MIN, item.num)) : item.num);
    return true;
  }

  /** Meldet sich nach jedem erfolgreichen Speichern; ein neuer Beobachter ersetzt den alten, undefined hebt ihn auf. */
  watchCommits(listener: (() => void) | undefined): void {
    this.values.onCommitted(listener);
  }

  /** Alle Werte als Text für die Gesamtsicherung. */
  exportText(): string {
    return this.values.exportText();
  }

  /** Werte aus einer Sicherung übernehmen; false, wenn der Text keine Einstellungsdatei ist. */
  importText(text: string): boolean {
    if (!this.values.importText(text)) {
      return false;
    }
    this.applyStored(new KeyboardSettings());
    return true;
  }

  /** App: Vermerkt, dass alle Daten gelöscht wurden; die laufende Tastatur sieht es und vergisst auch ihren Arbeitsspeicher. */
  markErased(now: number): boolean {
    this.erasedAt = now;
    return this.values.putNumber(SettingKey.ERASED_AT, now);
  }

  /** Gibt es schon eine gespeicherte Einstellung? Ohne Datei zeigt die App die Standardwerte. */
  hasStored(): boolean {
    return this.values.size() > 0;
  }

  /** Schreibt die Werte aller Felder in die Datei (einmalig bei der Übernahme der früheren Ablage). */
  private storeAll(): void {
    const v: SettingsStore = this.values;
    v.setBool(SettingKey.NUMBER_ROW, this.numberRow);
    v.setBool(SettingKey.KEY_PREVIEW, this.keyPreview);
    v.setBool(SettingKey.DOUBLE_SPACE, this.doubleSpace);
    v.setBool(SettingKey.HOLD_SPACES, this.holdSpaces);
    v.setBool(SettingKey.AUTO_CAP, this.autoCap);
    v.setBool(SettingKey.SUGGESTIONS, this.suggestions);
    v.setBool(SettingKey.LEARNING, this.learning);
    v.setBool(SettingKey.DEV_MODE, this.devMode);
    v.setBool(SettingKey.TOUCH_OVERLAY, this.touchOverlay);
    v.setBool(SettingKey.SWIPE, this.swipe);
    v.setBool(SettingKey.SPACE_CURSOR, this.spaceCursor);
    v.setBool(SettingKey.KEY_CHOICE, this.keyChoice);
    v.setBool(SettingKey.CLIPBOARD, this.clipboard);
    v.setBool(SettingKey.CLIP_SUGGEST, this.clipSuggest);
    v.setBool(SettingKey.EMAIL_MEMORY, this.emailMemory);
    v.setBool(SettingKey.BILINGUAL, this.bilingual);
    v.setNumber(SettingKey.KEY_HEIGHT, this.keyHeight);
    v.setString(SettingKey.LANGUAGE, this.language);
    v.setString(SettingKey.ACTIVE_LANGUAGES, joinActive(this.activeLanguages));
    v.setNumber(SettingKey.GERMAN_LAYOUT, this.germanLayout);
    v.setNumber(SettingKey.AUTOCORRECT, autocorrectValueOf(this.autocorrect));
    v.setString(SettingKey.LAST_SUBTYPE, this.lastSubtype);
    v.setNumber(SettingKey.THEME_MODE, this.themeMode);
    v.setNumber(SettingKey.GLASS, this.glass);
    v.setNumber(SettingKey.ACCENT, this.accent);
    v.setNumber(SettingKey.EDGE, this.edge);
    v.setNumber(SettingKey.ONE_HAND, this.oneHand);
    v.setNumber(SettingKey.HAPTIC_LEVEL, this.hapticLevel);
    v.setNumber(SettingKey.SOUND_LEVEL, this.soundLevel);
    v.setNumber(SettingKey.KEY_ANIMATION, this.keyAnimation);
    v.setNumber(SettingKey.REPLACE_MODE, this.replaceMode);
    v.setBool(SettingKey.FOLLOW_IMMERSIVE, this.followImmersive);
    v.setNumber(SettingKey.ERASED_AT, this.erasedAt);
    v.commit();
  }

  /** Setzt jedes Feld auf den gespeicherten Wert, fehlt er, auf den der Vorlage; Zahlen werden auf gültige Werte gebracht. */
  private applyStored(fallback: KeyboardSettings): void {
    const v: SettingsStore = this.values;
    this.numberRow = v.getBool(SettingKey.NUMBER_ROW, fallback.numberRow);
    this.keyPreview = v.getBool(SettingKey.KEY_PREVIEW, fallback.keyPreview);
    this.doubleSpace = v.getBool(SettingKey.DOUBLE_SPACE, fallback.doubleSpace);
    this.holdSpaces = v.getBool(SettingKey.HOLD_SPACES, fallback.holdSpaces);
    this.autoCap = v.getBool(SettingKey.AUTO_CAP, fallback.autoCap);
    this.suggestions = v.getBool(SettingKey.SUGGESTIONS, fallback.suggestions);
    this.learning = v.getBool(SettingKey.LEARNING, fallback.learning);
    this.devMode = v.getBool(SettingKey.DEV_MODE, fallback.devMode);
    this.touchOverlay = v.getBool(SettingKey.TOUCH_OVERLAY, fallback.touchOverlay);
    this.swipe = v.getBool(SettingKey.SWIPE, fallback.swipe);
    this.spaceCursor = v.getBool(SettingKey.SPACE_CURSOR, fallback.spaceCursor);
    this.keyChoice = v.getBool(SettingKey.KEY_CHOICE, fallback.keyChoice);
    this.clipboard = v.getBool(SettingKey.CLIPBOARD, fallback.clipboard);
    this.clipSuggest = v.getBool(SettingKey.CLIP_SUGGEST, fallback.clipSuggest);
    this.emailMemory = v.getBool(SettingKey.EMAIL_MEMORY, fallback.emailMemory);
    this.bilingual = v.getBool(SettingKey.BILINGUAL, fallback.bilingual);
    const height: number = v.getNumber(SettingKey.KEY_HEIGHT, fallback.keyHeight);
    this.keyHeight = Math.min(KEY_HEIGHT_MAX, Math.max(KEY_HEIGHT_MIN, height));
    const stored: string = languageOf(v.getString(SettingKey.LANGUAGE, fallback.language));
    if (v.has(SettingKey.ACTIVE_LANGUAGES)) {
      this.activeLanguages = parseActive(v.getString(SettingKey.ACTIVE_LANGUAGES, joinActive(fallback.activeLanguages)));
    } else {
      // Vor Teil 26 gab es keine Liste: Deutsch plus die gewählte Sprache, bei zweisprachigen Vorschlägen beide.
      let derived: string[] = withActive(['de'], stored, true);
      if (this.bilingual) {
        derived = withActive(derived, 'en', true);
      }
      this.activeLanguages = derived;
    }
    this.language = usableLanguage(this.activeLanguages, stored);
    this.germanLayout = germanLayoutOf(v.getNumber(SettingKey.GERMAN_LAYOUT, fallback.germanLayout));
    this.autocorrect = autocorrectLevelOf(v.getNumber(SettingKey.AUTOCORRECT, autocorrectValueOf(fallback.autocorrect)));
    this.lastSubtype = v.getString(SettingKey.LAST_SUBTYPE, fallback.lastSubtype);
    this.themeMode = themeModeOf(v.getNumber(SettingKey.THEME_MODE, fallback.themeMode));
    this.glass = glassLevelOf(v.getNumber(SettingKey.GLASS, fallback.glass));
    this.accent = accentIdOf(v.getNumber(SettingKey.ACCENT, fallback.accent));
    this.edge = edgeLevelOf(v.getNumber(SettingKey.EDGE, fallback.edge));
    this.oneHand = oneHandOf(v.getNumber(SettingKey.ONE_HAND, fallback.oneHand));
    this.hapticLevel = hapticLevelOf(v.getNumber(SettingKey.HAPTIC_LEVEL, fallback.hapticLevel));
    this.soundLevel = soundLevelOf(v.getNumber(SettingKey.SOUND_LEVEL, fallback.soundLevel));
    this.keyAnimation = keyAnimationOf(v.getNumber(SettingKey.KEY_ANIMATION, fallback.keyAnimation));
    this.replaceMode = replaceModeOf(v.getNumber(SettingKey.REPLACE_MODE, fallback.replaceMode));
    this.followImmersive = v.getBool(SettingKey.FOLLOW_IMMERSIVE, fallback.followImmersive);
    const erased: number = v.getNumber(SettingKey.ERASED_AT, fallback.erasedAt);
    this.erasedAt = erased > 0 ? erased : 0;
  }

  /** Liest die frühere Ablage (Preferences bis Teil 19) in die Felder. Fehler: es bleiben die Standardwerte. */
  private async readLegacy(ctx: InputMethodExtensionContext): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(ctx, LEGACY_STORE_NAME);
      this.numberRow = this.readBool(store, SettingKey.NUMBER_ROW, this.numberRow);
      this.keyPreview = this.readBool(store, SettingKey.KEY_PREVIEW, this.keyPreview);
      this.doubleSpace = this.readBool(store, SettingKey.DOUBLE_SPACE, this.doubleSpace);
      this.holdSpaces = this.readBool(store, SettingKey.HOLD_SPACES, this.holdSpaces);
      this.autoCap = this.readBool(store, SettingKey.AUTO_CAP, this.autoCap);
      this.suggestions = this.readBool(store, SettingKey.SUGGESTIONS, this.suggestions);
      this.learning = this.readBool(store, SettingKey.LEARNING, this.learning);
      this.devMode = this.readBool(store, SettingKey.DEV_MODE, this.devMode);
      this.touchOverlay = this.readBool(store, SettingKey.TOUCH_OVERLAY, this.touchOverlay);
      this.swipe = this.readBool(store, SettingKey.SWIPE, this.swipe);
      this.spaceCursor = this.readBool(store, SettingKey.SPACE_CURSOR, this.spaceCursor);
      this.keyChoice = this.readBool(store, SettingKey.KEY_CHOICE, this.keyChoice);
      this.clipboard = this.readBool(store, SettingKey.CLIPBOARD, this.clipboard);
      this.bilingual = this.readBool(store, SettingKey.BILINGUAL, this.bilingual);
      this.keyHeight = this.readNumber(store, SettingKey.KEY_HEIGHT, this.keyHeight);
      this.language = this.readString(store, SettingKey.LANGUAGE, this.language);
      this.autocorrect = autocorrectLevelOf(this.readNumber(store, SettingKey.AUTOCORRECT, autocorrectValueOf(this.autocorrect)));
      this.lastSubtype = this.readString(store, SettingKey.LAST_SUBTYPE, this.lastSubtype);
      this.themeMode = themeModeOf(this.readNumber(store, SettingKey.THEME_MODE, this.themeMode));
      this.glass = glassLevelOf(this.readNumber(store, SettingKey.GLASS, this.glass));
      this.accent = accentIdOf(this.readNumber(store, SettingKey.ACCENT, this.accent));
      this.edge = edgeLevelOf(this.readNumber(store, SettingKey.EDGE, this.edge));
      this.oneHand = oneHandOf(this.readNumber(store, SettingKey.ONE_HAND, this.oneHand));
      this.soundLevel = soundLevelOf(this.readNumber(store, SettingKey.SOUND_LEVEL, this.soundLevel));
      this.keyAnimation = keyAnimationOf(this.readNumber(store, SettingKey.KEY_ANIMATION, this.keyAnimation));
      // Wer die Haptik früher ausgeschaltet hat, bleibt bei „Aus“; alle anderen starten bei „Mittel“ (dem alten Impuls).
      const legacyHaptics: boolean = this.readBool(store, SettingKey.HAPTICS, true);
      this.hapticLevel = hapticLevelOf(this.readNumber(store, SettingKey.HAPTIC_LEVEL,
        legacyHaptics ? HapticLevel.MEDIUM : HapticLevel.OFF));
    } catch (e) {
      Log.fail(TAG, 'Frühere Ablage nicht lesbar, nutze Standardwerte', e as Error);
    }
  }

  setBool(key: SettingKey, value: boolean): void {
    switch (key) {
      case SettingKey.NUMBER_ROW:
        this.numberRow = value;
        break;
      case SettingKey.KEY_PREVIEW:
        this.keyPreview = value;
        break;
      case SettingKey.DOUBLE_SPACE:
        this.doubleSpace = value;
        break;
      case SettingKey.HOLD_SPACES:
        this.holdSpaces = value;
        break;
      case SettingKey.AUTO_CAP:
        this.autoCap = value;
        break;
      case SettingKey.SUGGESTIONS:
        this.suggestions = value;
        break;
      case SettingKey.LEARNING:
        this.learning = value;
        break;
      case SettingKey.DEV_MODE:
        this.devMode = value;
        break;
      case SettingKey.TOUCH_OVERLAY:
        this.touchOverlay = value;
        break;
      case SettingKey.SWIPE:
        this.swipe = value;
        break;
      case SettingKey.SPACE_CURSOR:
        this.spaceCursor = value;
        break;
      case SettingKey.KEY_CHOICE:
        this.keyChoice = value;
        break;
      case SettingKey.CLIPBOARD:
        this.clipboard = value;
        break;
      case SettingKey.CLIP_SUGGEST:
        this.clipSuggest = value;
        break;
      case SettingKey.EMAIL_MEMORY:
        this.emailMemory = value;
        break;
      case SettingKey.BILINGUAL:
        this.bilingual = value;
        break;
      case SettingKey.FOLLOW_IMMERSIVE:
        this.followImmersive = value;
        break;
      default:
        return;
    }
    this.values.putBool(key, value);
  }

  setNumber(key: SettingKey, value: number): void {
    if (key === SettingKey.KEY_HEIGHT) {
      this.keyHeight = value;
    } else if (key === SettingKey.AUTOCORRECT) {
      this.autocorrect = autocorrectLevelOf(value);
    } else if (key === SettingKey.THEME_MODE) {
      this.themeMode = themeModeOf(value);
    } else if (key === SettingKey.GLASS) {
      this.glass = glassLevelOf(value);
    } else if (key === SettingKey.ACCENT) {
      this.accent = accentIdOf(value);
    } else if (key === SettingKey.EDGE) {
      this.edge = edgeLevelOf(value);
    } else if (key === SettingKey.ONE_HAND) {
      this.oneHand = oneHandOf(value);
    } else if (key === SettingKey.HAPTIC_LEVEL) {
      this.hapticLevel = hapticLevelOf(value);
    } else if (key === SettingKey.SOUND_LEVEL) {
      this.soundLevel = soundLevelOf(value);
    } else if (key === SettingKey.KEY_ANIMATION) {
      this.keyAnimation = keyAnimationOf(value);
    } else if (key === SettingKey.REPLACE_MODE) {
      this.replaceMode = replaceModeOf(value);
    } else if (key === SettingKey.GERMAN_LAYOUT) {
      this.germanLayout = germanLayoutOf(value);
    } else {
      return;
    }
    this.values.putNumber(key, value);
  }

  setString(key: SettingKey, value: string): void {
    if (key === SettingKey.LANGUAGE) {
      // Die Schreibsprache ist immer aktiv: Wer eine Sprache wählt, schaltet sie damit ein.
      this.language = languageOf(value);
      if (!isActive(this.activeLanguages, this.language)) {
        this.activeLanguages = withActive(this.activeLanguages, this.language, true);
        this.values.putString(SettingKey.ACTIVE_LANGUAGES, joinActive(this.activeLanguages));
      }
      this.values.putString(key, this.language);
      return;
    } else if (key === SettingKey.ACTIVE_LANGUAGES) {
      this.activeLanguages = parseActive(value);
      this.values.putString(key, joinActive(this.activeLanguages));
      if (!isActive(this.activeLanguages, this.language)) {
        this.language = usableLanguage(this.activeLanguages, this.language);
        this.values.putString(SettingKey.LANGUAGE, this.language);
      }
      return;
    } else if (key === SettingKey.LAST_SUBTYPE) {
      this.lastSubtype = value;
    } else {
      return;
    }
    this.values.putString(key, value);
  }

  private readBool(store: preferences.Preferences, key: SettingKey, fallback: boolean): boolean {
    try {
      const value: preferences.ValueType = store.getSync(key, fallback);
      return typeof value === 'boolean' ? value : fallback;
    } catch (e) {
      Log.fail(TAG, 'Wert nicht lesbar', e as Error);
      return fallback;
    }
  }

  private readNumber(store: preferences.Preferences, key: SettingKey, fallback: number): number {
    try {
      const value: preferences.ValueType = store.getSync(key, fallback);
      return typeof value === 'number' ? value : fallback;
    } catch (e) {
      Log.fail(TAG, 'Wert nicht lesbar', e as Error);
      return fallback;
    }
  }

  private readString(store: preferences.Preferences, key: SettingKey, fallback: string): string {
    try {
      const value: preferences.ValueType = store.getSync(key, fallback);
      return typeof value === 'string' ? value : fallback;
    } catch (e) {
      Log.fail(TAG, 'Wert nicht lesbar', e as Error);
      return fallback;
    }
  }
}
