import { EditorProfile, LetterVariant, PadKind } from './EditorProfile';
import { KeyboardSettings } from './KeyboardSettings';
import { ReplaceMode } from './ReplaceMode';
import { Board, createMetrics, isTabletScreen, KeyboardMetrics } from './layout/Board';
import { applyCase } from './layout/KeyModel';
import { ClipItem, ClipNotice } from './clip/ClipboardHistory';
import { ClipOfferMode } from './clip/ClipOffer';
import { EmojiCell, EmojiStatus } from './emoji/EmojiCatalog';
import { KeyboardLayout, Layer, LayoutProvider } from './layout/LayoutProvider';
import { GermanLayout, hasSwipe } from './lang/Languages';
import { AutocorrectLevel } from './predict/AutocorrectLevel';
import {
  accentHexOf, accentIdOf, EdgeLevel, GlassLevel, HapticLevel, KeyAnimation, OneHand, SoundLevel, ThemeMode
} from './look/Appearance';
import { SwipeInfo } from './swipe/SwipeResult';
import { SwipeTrail } from './swipe/SwipeTrail';
import { profileKeyOf, TouchAdaptation } from './touch/TouchAdaptation';
import { TouchModel } from './touch/TouchModel';
import { TouchReport, TouchView } from './touch/TouchView';

export enum ShiftMode {
  OFF = 0,
  ONCE = 1,
  LOCK = 2
}

/**
 * Vorschaublase über einer gedrückten Taste. x ist in Panelkoordinaten, y relativ zur Oberkante der
 * Tastenfläche (kann negativ sein, dann ragt die Blase in die Vorschlagsleiste). Die Blase reicht bis in die Taste
 * hinein; keyLeft, keyTop, keyWidth und keyHeight sind die Taste selbst (gleiche Bezüge wie x und y), die in der
 * Farbe der Blase darübergelegt wird, damit Blase und Taste wie eine Fläche wirken, wie bei der iOS-Tastatur.
 */
export class PreviewInfo {
  readonly text: string;
  readonly x: number;
  readonly y: number;
  readonly width: number;
  readonly height: number;
  readonly keyLeft: number;
  readonly keyTop: number;
  readonly keyWidth: number;
  readonly keyHeight: number;

  constructor(text: string, x: number, y: number, width: number, height: number,
    keyLeft: number, keyTop: number, keyWidth: number, keyHeight: number) {
    this.text = text;
    this.x = x;
    this.y = y;
    this.width = width;
    this.height = height;
    this.keyLeft = keyLeft;
    this.keyTop = keyTop;
    this.keyWidth = keyWidth;
    this.keyHeight = keyHeight;
  }
}

/** Alternativenleiste; left in Panelkoordinaten, top relativ zur Oberkante der Tastenfläche. */
export class PopupInfo {
  readonly options: string[];
  readonly selected: number;
  readonly left: number;
  readonly top: number;
  readonly cellWidth: number;
  readonly height: number;

  constructor(options: string[], selected: number, left: number, top: number, cellWidth: number, height: number) {
    this.options = options;
    this.selected = selected;
    this.left = left;
    this.top = top;
    this.cellWidth = cellWidth;
    this.height = height;
  }
}

const DEFAULT_SHORT_VP: number = 360;
const DEFAULT_LONG_VP: number = 780;

/**
 * Alles, was die Oberfläche anzeigt. Die Felder mit @Trace lösen eine Neuzeichnung aus; die einfachen
 * Felder (Panelmaße, Haken) lesen nur Controller und Aktionen.
 */
@ObservedV2
export class KeyboardState {
  @Trace language: string = 'de';
  /** Die aktiven Sprachen in fester Reihenfolge; mit mehr als einer zeigt die Leiste das Sprachfeld zum Wechseln. */
  @Trace activeLanguages: string[] = ['de'];
  /** Deutsche Tastenanordnung: wie bisher oder QWERTZ erweitert. */
  @Trace germanLayout: GermanLayout = GermanLayout.STANDARD;
  @Trace layer: Layer = Layer.LETTERS;
  @Trace shift: ShiftMode = ShiftMode.OFF;
  @Trace profile: EditorProfile = new EditorProfile(0, 0);
  @Trace metrics: KeyboardMetrics;
  @Trace board: Board;
  @Trace preview: PreviewInfo | undefined = undefined;
  /** Die zuletzt gezeigte Vorschau; die Blase blendet damit nach dem Loslassen aus, statt sofort zu verschwinden. */
  @Trace previewLast: PreviewInfo | undefined = undefined;
  @Trace popup: PopupInfo | undefined = undefined;
  @Trace quickSettingsOpen: boolean = false;
  /** Die Werkzeugleiste (Pfeil „>“ links in der Leiste) ersetzt die drei Vorschlagsfelder. */
  @Trace toolbarOpen: boolean = false;
  /** Die Sprachauswahl (langer Druck auf das Sprachfeld rechts in der Leiste) ersetzt die drei Vorschlagsfelder. */
  @Trace languageOpen: boolean = false;
  /**
   * Zählt jedes neue Layout. Die Tasten stehen in einer ForEach-Schleife, die ein Layout an den Tastennummern erkennt; ändern
   * sich nur Größe und Lage (Tastenhöhe, Drehung, Einstellungen), bleibt die Nummer gleich und die Tasten behielten ihre alten
   * Maße. Mit der Zählung im Schlüssel entstehen sie bei jedem neuen Layout neu.
   */
  @Trace boardRevision: number = 0;
  @Trace immersive: boolean = false;
  /** Einstellung: Das immersive Licht der Apps wird übernommen (ImeController liest sie beim Start eines Feldes). */
  @Trace followImmersive: boolean = false;
  @Trace numberRow: boolean = false;
  @Trace keyPreview: boolean = true;
  /** Eine Rückmeldung bei Tastendruck ist an (Vibration oder Ton); die Stufen stehen in hapticLevel und soundLevel. */
  @Trace haptics: boolean = true;
  @Trace hapticLevel: HapticLevel = HapticLevel.MEDIUM;
  @Trace soundLevel: SoundLevel = SoundLevel.OFF;
  /** Darstellung: dem System folgen oder fest hell beziehungsweise dunkel. */
  @Trace themeMode: ThemeMode = ThemeMode.AUTO;
  @Trace glass: GlassLevel = GlassLevel.OFF;
  /** Animation beim Tippen einer Taste. */
  @Trace keyAnimation: KeyAnimation = KeyAnimation.IOS;
  @Trace edge: EdgeLevel = EdgeLevel.THIN;
  /** Eingestellter Einhandmodus; wirksam ist er nur auf dem Handy (metrics.oneHand). */
  @Trace oneHand: OneHand = OneHand.OFF;
  /** Nummer der Akzentfarbe, 0 ist die Farbe des Systems. */
  @Trace accentId: number = 0;
  /** Die Akzentfarbe als Wert für die Oberfläche (Enter-Taste, Auswahl, Schalter). */
  @Trace accent: ResourceColor = $r('sys.color.brand');
  @Trace doubleSpace: boolean = true;
  @Trace holdSpaces: boolean = false;
  /** Teil 62: Art, ein Wort im Feld zu ersetzen. */
  @Trace replaceMode: ReplaceMode = ReplaceMode.DIRECT;
  @Trace autoCap: boolean = true;
  @Trace keyHeight: number = 100;
  @Trace autocorrect: AutocorrectLevel = AutocorrectLevel.NORMAL;
  @Trace suggestions: boolean = true;
  @Trace learning: boolean = true;
  @Trace devMode: boolean = false;
  @Trace touchOverlay: boolean = false;
  /** Wischen über die Buchstaben ist eingeschaltet (gilt nur, wo swipeAllowed() es erlaubt). */
  @Trace swipe: boolean = true;
  /** Wischen auf der Leertaste bewegt den Cursor (Schalter). */
  @Trace spaceCursor: boolean = true;
  /** Tastenwahl mit Wörterbuch ist eingeschaltet (Teil 72). */
  @Trace keyChoice: boolean = true;
  /** Deutsch und Englisch zusammen: Vorschläge folgen der Sprache der letzten Wörter und mischen die andere dazu. */
  @Trace bilingual: boolean = false;
  /** Die Bearbeitungsfläche (Pfeile, Auswahl, Ausschneiden, Kopieren, Einfügen) ersetzt gerade die Tasten. */
  @Trace editOpen: boolean = false;
  /** Auswahl-Modus der Bearbeitungsfläche: Die Pfeile erweitern die Auswahl, statt den Cursor zu bewegen. */
  @Trace selectMode: boolean = false;
  /** Ein Finger bewegt gerade den Cursor über die Leertaste (die Buchstaben der Tasten sind abgeblendet). */
  @Trace cursorDrag: boolean = false;
  /** Der Verlauf der Zwischenablage ist eingeschaltet (Schalter; er erscheint dann als Knopf in der Leiste). */
  @Trace clipboardOn: boolean = false;
  /** Die Fläche mit dem Verlauf der Zwischenablage ersetzt gerade die Tasten. */
  @Trace clipboardOpen: boolean = false;
  /** Die Einträge des Verlaufs, fixierte zuerst; die Liste wird bei jeder Änderung als Ganzes ersetzt. */
  @Trace clipList: ClipItem[] = [];
  /** Letzte Meldung zur Zwischenablage; die Leiste zeigt sie anstelle des Titels. */
  @Trace clipNotice: ClipNotice = ClipNotice.NONE;
  /** Kopierten Text in der Leiste anbieten (Schalter, Teil 29). */
  @Trace clipSuggest: boolean = true;
  /** Was die Leiste zur Zwischenablage gerade anbietet: nichts, den Text, den Einfügen-Knopf des Systems oder eine Meldung. */
  @Trace clipOfferMode: ClipOfferMode = ClipOfferMode.NONE;
  /** Kurzfassung des angebotenen Textes (nur im Modus TEXT); wird nie protokolliert. */
  @Trace clipOfferText: string = '';
  /** Darf die Tastatur die Zwischenablage selbst lesen (Berechtigung erteilt)? Bestimmt den Hinweis im leeren Verlauf. */
  @Trace clipReadable: boolean = false;
  /** E-Mail-Adressen merken und vorschlagen (Schalter, Teil 29). */
  @Trace emailMemoryOn: boolean = true;
  /** Die Emoji-Fläche ersetzt gerade die Tasten. */
  @Trace emojiOpen: boolean = false;
  /** Die Emoji-Suche läuft: Die Tasten schreiben in die Suche, die Leiste zeigt die Treffer. */
  @Trace emojiSearching: boolean = false;
  /** Die Eingabe der Suche (klein geschrieben); wird nie protokolliert. */
  @Trace emojiQuery: string = '';
  /** Die Treffer der Suche; bei leerer Eingabe die zuletzt benutzten Emoji. */
  @Trace emojiResults: EmojiCell[] = [];
  /** Gewählter Reiter der Emoji-Fläche: 0 zuletzt benutzt, 1 bis 9 die Kategorien. */
  @Trace emojiTab: number = 0;
  /** Die Emoji des gewählten Reiters; die Liste wird bei jeder Änderung als Ganzes ersetzt. */
  @Trace emojiCells: EmojiCell[] = [];
  /** Eingestellter Hautton: 0 gelb, 1 bis 5 von hell bis dunkel. */
  @Trace emojiTone: number = 0;
  /** Ob die Emoji-Datei geladen wird, bereit oder nicht lesbar ist. */
  @Trace emojiStatus: EmojiStatus = EmojiStatus.LOADING;
  /** Das letzte Wischen für die Entwickleranzeige (bis zur nächsten Berührung). */
  @Trace swipeInfo: SwipeInfo | undefined = undefined;
  /** Was das Overlay des Tippmodells gerade zeigt (nur mit Entwickleranzeige und Overlay-Schalter). */
  @Trace touchView: TouchView | undefined = undefined;
  /** Die Zeilen der Entwickleranzeige zu Wörtern und Tasten (nur mit Entwickleranzeige und Overlay-Schalter). */
  @Trace touchReport: TouchReport | undefined = undefined;
  @Trace sugLeft: string = '';
  @Trace sugMid: string = '';
  @Trace sugRight: string = '';

  /** Die sichtbare Spur des Wischens; die Oberfläche zeichnet sie über Rückrufe, nicht über den Zustand. */
  readonly swipeTrail: SwipeTrail = new SwipeTrail();
  /** Das Tippmodell der aktuellen Tastenfläche; wird mit jedem neuen Layout neu gebaut. */
  touchModel: TouchModel;
  /** Die persönliche Anpassung des Tippmodells (Versatz je Taste); die Laufzeit verbindet sie mit ihrer Datei. */
  readonly adaptation: TouchAdaptation = new TouchAdaptation();
  panelWidthVp: number = 0;
  panelHeightVp: number = 0;
  /** Zwischen startField und stopField: Es ist ein Eingabefeld verbunden. */
  fieldActive: boolean = false;
  onPanelSizeChanged: (() => void) | undefined = undefined;
  touchResetHook: (() => void) | undefined = undefined;
  /** Wird gerufen, wenn ein Eingabefeld endet (das persönliche Wörterbuch schreibt dann seine Änderungen). */
  fieldStopHook: (() => void) | undefined = undefined;

  private shortVp: number = DEFAULT_SHORT_VP;
  private longVp: number = DEFAULT_LONG_VP;
  private landscape: boolean = false;
  private screenKnown: boolean = false;
  /** Kennung des Layouts und der Maße, aus denen die aktuelle Tastenfläche gebaut ist (siehe refreshLayout). */
  private builtSignature: string = '';

  constructor() {
    const rows: number = LayoutProvider.rowCount(this.profile, this.numberRow);
    const metrics: KeyboardMetrics = this.metricsFor(rows);
    this.metrics = metrics;
    this.board = Board.build(this.layoutFor(this.layer), metrics);
    this.touchModel = TouchModel.build(this.board);
    this.applyAdaptation();
    this.panelWidthVp = metrics.widthVp;
    this.panelHeightVp = metrics.panelHeight(rows);
    this.builtSignature = this.signatureOf(this.board.id, rows);
  }

  /**
   * Bildschirmmaße setzen. Nur bei einer echten Änderung wird das Layout neu berechnet: Ein neues Layout
   * verwirft alle laufenden Berührungen und die Vorschau, ein Aufruf ohne Änderung würde also einen
   * gerade getippten Buchstaben verlieren.
   */
  setScreen(shortVp: number, longVp: number, landscape: boolean): void {
    const unchanged: boolean = this.screenKnown && landscape === this.landscape &&
      Math.abs(shortVp - this.shortVp) < 0.5 && Math.abs(longVp - this.longVp) < 0.5;
    if (unchanged) {
      return;
    }
    this.screenKnown = true;
    this.shortVp = shortVp;
    this.longVp = longVp;
    this.landscape = landscape;
    this.relayout();
  }

  /** Beschriftung unter Beachtung der Umschalttaste. */
  caseText(label: string): string {
    return applyCase(label, this.shift !== ShiftMode.OFF);
  }

  /** Alles, wovon Tasten und Maße abhängen, als eine Kennung: Layout (Sprache, Ebene, Feldart, Zahlenreihe), Bildschirm, Tastenhöhe, Einhandmodus. */
  private signatureOf(layoutId: string, rows: number): string {
    return `${layoutId}#${rows}#${this.shortVp}#${this.longVp}#${this.landscape ? 1 : 0}#${this.keyHeight}#${this.oneHand}`;
  }

  /**
   * Baut die Tastenfläche nur neu, wenn sich etwas geändert hat, wovon sie abhängt (Teil 29). Ein neues Eingabefeld, eine
   * Meldung des Feldes über seine Eigenschaften oder ein Abgleich der Einstellungen ändern meist nichts an den Tasten; vorher
   * wurden trotzdem alle Tasten verworfen und neu erzeugt. Das sah aus, als schlösse und öffnete sich die Tastatur kurz, und
   * ein Finger, der gerade auf einer Taste lag, verlor seinen Buchstaben. Ergebnis: wahr, wenn neu gebaut wurde.
   */
  refreshLayout(): boolean {
    const rows: number = LayoutProvider.rowCount(this.profile, this.numberRow);
    const layout: KeyboardLayout = this.layoutFor(this.layer);
    if (this.signatureOf(layout.id, rows) === this.builtSignature) {
      return false;
    }
    this.relayout();
    return true;
  }

  /** Layout und Maße neu berechnen. Laufende Berührungen werden verworfen, weil ihre Tasten ersetzt werden. */
  relayout(): void {
    const rows: number = LayoutProvider.rowCount(this.profile, this.numberRow);
    const metrics: KeyboardMetrics = this.metricsFor(rows);
    const layout: KeyboardLayout = this.layoutFor(this.layer);
    const board: Board = Board.build(layout, metrics);
    this.cancelTouches();
    this.preview = undefined;
    this.popup = undefined;
    this.touchView = undefined;
    this.touchReport = undefined;
    this.swipeInfo = undefined;
    this.metrics = metrics;
    this.board = board;
    this.boardRevision++;
    this.builtSignature = this.signatureOf(layout.id, rows);
    this.touchModel = TouchModel.build(board);
    this.applyAdaptation();

    const width: number = metrics.widthVp;
    const height: number = metrics.panelHeight(rows);
    const changed: boolean = Math.abs(width - this.panelWidthVp) > 0.5 || Math.abs(height - this.panelHeightVp) > 0.5;
    this.panelWidthVp = width;
    this.panelHeightVp = height;
    if (changed && this.onPanelSizeChanged !== undefined) {
      this.onPanelSizeChanged();
    }
  }

  /**
   * Ein Brett mit den Buchstabentasten in den Maßen der aktuellen Bildschirmgröße und Tastenhöhe, unabhängig von der
   * gerade gezeigten Ebene, vom Feldtyp und vom Einhandmodus (die Simulation prüft das Tippmodell auf der vollen
   * Breite). Die Simulation im Entwicklermenü tippt darauf; die sichtbare Tastatur bleibt unberührt.
   */
  buildLetterBoard(): Board {
    const profile: EditorProfile = new EditorProfile(0, 0);
    const rows: number = LayoutProvider.rowCount(profile, this.numberRow);
    const metrics: KeyboardMetrics = createMetrics(this.shortVp, this.longVp, this.landscape, this.keyHeight, rows);
    return Board.build(LayoutProvider.get(this.language, Layer.LETTERS, profile, this.numberRow, this.germanLayout,
      isTabletScreen(this.shortVp)), metrics);
  }

  /**
   * Maße der aktuellen Ebene. Ziffern- und Telefonblock bleiben auf dem Tablet auf der begrenzten Breite, alle anderen
   * Ebenen füllen sie (Teil 44).
   */
  private metricsFor(rows: number): KeyboardMetrics {
    return createMetrics(this.shortVp, this.longVp, this.landscape, this.keyHeight, rows, this.oneHand,
      this.profile.pad !== PadKind.LETTERS);
  }

  /** Das Layout für Sprache, Ebene, Feldart und Bauart des Geräts: Auf dem Tablet gilt die iPad-artige Anordnung. */
  private layoutFor(layer: Layer): KeyboardLayout {
    return LayoutProvider.get(this.language, layer, this.profile, this.numberRow, this.germanLayout,
      isTabletScreen(this.shortVp));
  }

  /** Die Akzentfarbe setzen: Nummer 0 ist die Farbe des Systems, die anderen sind feste Farben. */
  setAccent(id: number): void {
    const valid: number = accentIdOf(id);
    const hex: string | undefined = accentHexOf(valid);
    this.accentId = valid;
    this.accent = hex === undefined ? $r('sys.color.brand') : hex;
  }

  /** Farbe der Eingabetaste und der Umschaltsperre: bei „System“ das Blau der iOS-Tastatur, sonst die gewählte Akzentfarbe. */
  keyAccent(): ResourceColor {
    return this.accentId === 0 ? $r('app.color.accent_ios') : this.accent;
  }

  /** „haptics“ ist an, solange Vibration oder Ton eingeschaltet ist; die Aufrufer fragen nur dieses eine Feld. */
  refreshFeedback(): void {
    this.haptics = this.hapticLevel !== HapticLevel.OFF || this.soundLevel !== SoundLevel.OFF;
  }

  /** Schlüssel der Anpassung, die zu diesem Gerät und dieser Ausrichtung gehört. */
  adaptationKey(): string {
    return profileKeyOf(this.metrics.tablet, this.metrics.landscape);
  }

  /** Überträgt die gelernten Versätze auf das aktuelle Tippmodell (nach einem neuen Layout und nach Änderungen). */
  applyAdaptation(): void {
    this.adaptation.apply(this.touchModel, this.adaptationKey());
  }

  /** Texte der drei Vorschlagsfelder (links, Mitte, rechts); nur bei einer Änderung wird neu gezeichnet. */
  setSuggestions(left: string, mid: string, right: string): void {
    if (this.sugLeft !== left) {
      this.sugLeft = left;
    }
    if (this.sugMid !== mid) {
      this.sugMid = mid;
    }
    if (this.sugRight !== right) {
      this.sugRight = right;
    }
  }

  cancelTouches(): void {
    if (this.touchResetHook !== undefined) {
      this.touchResetHook();
    }
  }

  clearOverlays(): void {
    this.preview = undefined;
    this.popup = undefined;
    this.touchView = undefined;
    this.touchReport = undefined;
    this.swipeInfo = undefined;
  }

  /**
   * Darf jetzt gewischt werden? Nur mit eingeschaltetem Wischen, in normalen Textfeldern (Feld mit Feldtyp
   * „Text“ oder ohne Feldtyp) und auf der Buchstabenebene. Nie in Passwort-, Zahlen-, Telefon-, E-Mail- und
   * Webadress-Feldern, wo es auch keine Vorschläge gibt.
   */
  swipeAllowed(): boolean {
    return this.swipe && !this.emojiSearching && !this.profile.privateInput && this.profile.pad === PadKind.LETTERS &&
      this.profile.variant === LetterVariant.PLAIN && this.layer === Layer.LETTERS &&
      hasSwipe(this.language);
  }

  /** Zeigt die Tastatur das Overlay des Tippmodells? Es gehört zur Entwickleranzeige. */
  overlayActive(): boolean {
    return this.devMode && this.touchOverlay;
  }

  /** Ein neues Eingabefeld beginnt. */
  startField(profile: EditorProfile): void {
    this.fieldActive = true;
    this.profile = profile;
    this.layer = Layer.LETTERS;
    this.shift = ShiftMode.OFF;
    this.quickSettingsOpen = false;
    this.closeEditing();
    this.setSuggestions('', '', '');
    // Die Anzeigen des vorigen Feldes verschwinden; die Tasten bleiben stehen, wenn das neue Feld dieselben braucht.
    this.touchView = undefined;
    this.touchReport = undefined;
    this.swipeInfo = undefined;
    this.refreshLayout();
  }

  /** Das Feld hat seine Eigenschaften geändert (zum Beispiel von Text auf Passwort). */
  setProfile(profile: EditorProfile): void {
    if (profile.pad !== this.profile.pad) {
      this.layer = Layer.LETTERS;
    }
    this.profile = profile;
    if (!this.clipboardAllowed()) {
      // Aus einem Passwortfeld wird nichts in den Verlauf übernommen, und er zeigt dort auch nichts.
      this.closeClipboard();
    }
    if (!this.emojiAllowed()) {
      this.closeEmoji();
    }
    this.refreshLayout();
  }

  /**
   * Bearbeitungsfläche, Auswahl-Modus, Cursor-Wischen, Verlauf der Zwischenablage und Emoji-Ebene enden (neues
   * Feld, Feld endet, Tastatur verschwindet).
   */
  closeEditing(): void {
    this.toolbarOpen = false;
    this.languageOpen = false;
    this.editOpen = false;
    this.selectMode = false;
    this.cursorDrag = false;
    this.closeClipboard();
    this.closeEmoji();
  }

  /** Die Emoji-Fläche und die Emoji-Suche enden. */
  closeEmoji(): void {
    this.emojiOpen = false;
    this.emojiSearching = false;
    if (this.emojiQuery.length > 0) {
      this.emojiQuery = '';
    }
    if (this.emojiResults.length > 0) {
      this.emojiResults = [];
    }
  }

  /** Gibt es die Emoji-Ebene im aktuellen Feld? Nur in normalen Textfeldern, nie in Passwort-, Zahlen-, E-Mail- und Adressfeldern. */
  emojiAllowed(): boolean {
    return LayoutProvider.emojiKey(this.profile);
  }

  /** Die Fläche mit dem Verlauf schließt, die Meldung verschwindet. */
  closeClipboard(): void {
    this.clipboardOpen = false;
    this.clipNotice = ClipNotice.NONE;
  }

  /**
   * Darf der Verlauf der Zwischenablage jetzt benutzt werden? Eingeschaltet und nicht in einem privaten Feld; in
   * E-Mail-Feldern schon (dort fügt man oft eine kopierte Adresse ein), in Passwortfeldern nie.
   */
  clipboardAllowed(): boolean {
    return this.clipboardOn && (!this.profile.privateInput || this.profile.emailField) && !this.profile.passwordField;
  }

  /** Darf die Leiste kopierten Text anbieten? Eingeschaltet, ein Feld ist offen, und es ist kein Passwortfeld. */
  clipOfferAllowed(): boolean {
    return this.clipSuggest && this.fieldActive && !this.profile.passwordField;
  }

  stopField(): void {
    this.fieldActive = false;
    this.shift = ShiftMode.OFF;
    this.quickSettingsOpen = false;
    this.closeEditing();
    this.setSuggestions('', '', '');
    this.cancelTouches();
    this.clearOverlays();
    if (this.fieldStopHook !== undefined) {
      this.fieldStopHook();
    }
  }

  applySettings(settings: KeyboardSettings): void {
    this.numberRow = settings.numberRow;
    this.keyPreview = settings.keyPreview;
    this.hapticLevel = settings.hapticLevel;
    this.soundLevel = settings.soundLevel;
    this.refreshFeedback();
    this.themeMode = settings.themeMode;
    this.glass = settings.glass;
    this.keyAnimation = settings.keyAnimation;
    this.edge = settings.edge;
    this.oneHand = settings.oneHand;
    this.setAccent(settings.accent);
    this.doubleSpace = settings.doubleSpace;
    this.holdSpaces = settings.holdSpaces;
    this.replaceMode = settings.replaceMode;
    this.autoCap = settings.autoCap;
    this.keyHeight = settings.keyHeight;
    this.autocorrect = settings.autocorrect;
    this.suggestions = settings.suggestions;
    this.learning = settings.learning;
    this.devMode = settings.devMode;
    this.touchOverlay = settings.touchOverlay;
    this.swipe = settings.swipe;
    this.spaceCursor = settings.spaceCursor;
    this.keyChoice = settings.keyChoice;
    this.clipboardOn = settings.clipboard;
    this.clipSuggest = settings.clipSuggest;
    this.emailMemoryOn = settings.emailMemory;
    this.bilingual = settings.bilingual;
    this.followImmersive = settings.followImmersive;
    this.activeLanguages = settings.activeLanguages.slice();
    this.germanLayout = settings.germanLayout;
    this.language = settings.language;
    this.refreshLayout();
  }

  /**
   * Übernimmt Einstellungen, die die App geändert hat. Die Sprache bleibt wie sie ist; die gewünschte kommt als Ergebnis
   * zurück, damit der Aufrufer sie über den vollständigen Sprachwechsel setzt (Wörterbuch, Untermodus des Systems).
   */
  applyReloadedSettings(settings: KeyboardSettings): string {
    const current: string = this.language;
    this.applySettings(settings);
    const wanted: string = this.language;
    this.language = current;
    return wanted;
  }
}
