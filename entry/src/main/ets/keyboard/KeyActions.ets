import { Clock } from '../common/Clock';
import { ClipboardController } from './clip/ClipboardController';
import { ClipOffer, ClipOfferHost, ClipOfferMode } from './clip/ClipOffer';
import { EmailMemory, isEmailAddress, isEmailChar } from './email/EmailMemory';
import { EmailHint, EmailHintKind, EmailSuggest, emailTokenOf } from './email/EmailSuggest';
import { EmojiController } from './emoji/EmojiController';
import { LetterVariant, PadKind } from './EditorProfile';
import { CursorMove, EditAction, InputEngine } from './InputEngine';
import { KeyboardSettings, KEY_HEIGHT_MAX, KEY_HEIGHT_MIN, KEY_HEIGHT_STEP, SettingKey } from './KeyboardSettings';
import { KeyboardState, ShiftMode } from './KeyboardState';
import { ReplaceMode } from './ReplaceMode';
import { chainText, isTranslitInput, splitMerged, TranslitPart, TranslitResult, transliterateWord } from './lang/Arabic';
import { ArabiziHit, ArabiziResult, ArabiziSession, partsFromArabic } from './lang/Arabizi';
import {
  dictionaryLanguage, hasCaseAutomation, hasShiftKey, isActive, isArabicScript, isKnownLanguage, joinActive, LANG_AR_TR,
  nextLanguage, withActive
} from './lang/Languages';
import { applyCase, KeyKind, KeyModel } from './layout/KeyModel';
import { Layer } from './layout/LayoutProvider';
import { Metrics } from './Metrics';
import { AutocorrectLevel, autocorrectValueOf } from './predict/AutocorrectLevel';
import { BilingualSuggester, secondWeightFor } from './predict/BilingualSuggester';
import { Compounds } from './predict/Compounds';
import { Correction, CorrectionResult, Corrector } from './predict/Corrector';
import { Dictionary } from './predict/Dictionary';
import { DictionaryStore } from './predict/DictionaryStore';
import { LanguageDetector, LanguageGuess } from './predict/LanguageDetector';
import { LetterShare, NextLetters } from './predict/NextLetters';
import { KeyChoice } from './predict/KeyChoice';
import { PersonalDictionary } from './predict/PersonalDictionary';
import { ContextRow } from './predict/Scoring';
import { Suggestion, SuggestionKind } from './predict/Suggester';
import { buildChoices, leadFor, SwipeLead, SwipeRecord } from './swipe/SwipeInsert';
import { SwipeMatches } from './swipe/SwipeMatcher';
import { keyLetter, SwipeInfo, SwipeResult } from './swipe/SwipeResult';
import { SearchStatus, SwipeOutcome, SwipeSearch } from './swipe/SwipeSearch';
import { CaseStyle, ContextKind, keyOf, OPENING_CHARS, WordContext } from './predict/WordContext';
import { Board, PlacedKey } from './layout/Board';
import { findLetterKey, PASSIVE_WEIGHT, samplesForWord, substitutions } from './touch/TouchAdaptation';
import { buildEvidence, letterCode, PositionEvidence, positionOf, TouchEvidence } from './touch/TouchEvidence';
import { TouchPoint, TouchSample, TouchTrail } from './touch/TouchTrail';
import { buildTouchView, formatPercent, TouchReport } from './touch/TouchView';
import { allowsDoubleSpace, isWordChar, startsSentence } from './TextRules';
import { Safe } from './guard/Safe';

const DOUBLE_TAP_SHIFT_MS: number = 350;
const DOUBLE_SPACE_MS: number = 650;
/** Zeichen, vor denen das von einem Vorschlag angehängte Leerzeichen wieder verschwindet. */
const CLOSING_PUNCTUATION: string = '.,!?;:)]';
/** Zeichen, mit denen ein Wort endet und die das Wort davor korrigieren lassen (Leerzeichen kommt über die Leertaste). */
const WORD_END_CHARS: string = ' .,!?;)]';
/** Bestandteile von Adressen, die nie korrigiert werden. */
const NEVER_CORRECT: string[] = ['www', 'http', 'https', 'ftp', 'ftps'];
/** Teil 73: Bekannte Wörter werden erst ab dieser Länge auf einen billigen Tippfehler geprüft. */
const OVERRIDE_MIN_PREFIX: number = 3;
/** Die Leiste zeigt höchstens so viele Vorschläge. */
const SLOT_COUNT: number = 3;
/**
 * So lange wartet die Berechnung der Vorschläge nach einem Tastendruck. Folgt in dieser Zeit der nächste
 * Tastendruck, wird nur einmal gerechnet (mit dem neuesten Stand). Das Ziel: Vorschläge höchstens 30 ms später.
 */
const SUGGESTION_DELAY_MS: number = 4;
/**
 * Die Suche nach Korrekturen für ein unbekanntes Wort ist die teuerste Rechnung der Tastatur (sie läuft durch das ganze
 * Wörterbuch). Sie wartet deshalb, bis so lange keine Taste mehr kam (Teil 29): Wer schnell weitertippt, bezahlt sie nicht bei
 * jedem Buchstaben, und der nächste Tastendruck wird nie von ihr aufgehalten. Wortergänzungen und Folgewörter sind um
 * Größenordnungen billiger und kommen weiter sofort. Beim Leerzeichen wird die Korrektur ohnehin gerechnet, wenn sie fehlt.
 */
const CORRECTION_DELAY_MS: number = 70;
/** Kennung der Leiste, solange sie noch die Vorschläge des vorigen Standes zeigt (kein Text kann so heißen). */
const STALE_SLOT: string = '\u0000';
/** Häufigkeit, mit der ein vom Nutzer behaltenes Wort gegen die Wörterbuchsuche der Umschrift zählt. */
const ARABIZI_LEARNED_FREQUENCY: number = 1000000;
const ARABIZI_MAX_FAULTS: number = 3;
/** Pausiert das Wischen auf der Leertaste länger als das, gilt der nächste Schritt wieder als Beginn eines Weges. */
const DRAG_GAP_MS: number = 400;
/** So viele Kandidaten zeigt die Entwickleranzeige zum letzten Wischen. */
const SWIPE_WORDS_SHOWN: number = 3;
/** Gründe, warum ein Wischen nichts eingefügt hat (Entwickleranzeige). */
const NOTE_NO_MATCH: string = 'nichts eingefügt: keine Treffer';
const NOTE_UNKNOWN_TEXT: string = 'nichts eingefügt: Feldtext noch unbekannt';
const NOTE_SELECTION: string = 'nichts eingefügt: Text ausgewählt';
const NOTE_MID_WORD: string = 'nichts eingefügt: Cursor evtl. in einem Wort';
const SLOT_LEFT: number = 0;
const SLOT_MID: number = 1;
const SLOT_RIGHT: number = 2;

/** Eine Korrektur, die per Rückschritt zurückgenommen werden kann. */
class CorrectionRecord {
  readonly original: string;
  readonly corrected: string;
  /** Das Zeichen, das die Korrektur ausgelöst hat (Leerzeichen oder Satzzeichen). */
  readonly trailing: string;

  constructor(original: string, corrected: string, trailing: string) {
    this.original = original;
    this.corrected = corrected;
    this.trailing = trailing;
  }
}

/** Gemerkte Berührungsangaben für das angefangene Wort (werden nur bei einer Änderung neu gebaut). */
class EvidenceSlot {
  prefix: string = '';
  size: number = -1;
  last: TouchSample | undefined = undefined;
  board: Board | undefined = undefined;
  evidence: TouchEvidence | undefined = undefined;
}

/** Teil 72: Die Zeile des Sprachmodells für die Tastenwahl; sie hängt nur vom Vorgängerwort ab und gilt für das ganze Wort. */
class ChoiceRowSlot {
  dict: Dictionary | undefined = undefined;
  key: string = '';
  row: ContextRow | undefined = undefined;
}

/** Verbindet das Angebot „kopierten Text einfügen“ mit Zustand, Feld und Verlauf. */
class OfferBridge implements ClipOfferHost {
  private readonly state: KeyboardState;
  private readonly clipboard: ClipboardController;
  private readonly insertText: (text: string) => void;

  constructor(state: KeyboardState, clipboard: ClipboardController, insertText: (text: string) => void) {
    this.state = state;
    this.clipboard = clipboard;
    this.insertText = insertText;
  }

  enabled(): boolean {
    return this.state.clipSuggest;
  }

  fieldOpen(): boolean {
    return this.state.clipOfferAllowed();
  }

  show(mode: ClipOfferMode, preview: string): void {
    if (this.state.clipOfferText !== preview) {
      this.state.clipOfferText = preview;
    }
    if (this.state.clipOfferMode !== mode) {
      this.state.clipOfferMode = mode;
    }
  }

  insert(text: string): void {
    this.insertText(text);
  }

  remember(text: string): void {
    this.clipboard.remember(text);
  }

  readable(allowed: boolean): void {
    if (this.state.clipReadable !== allowed) {
      this.state.clipReadable = allowed;
    }
  }
}

/** Leeres Gedächtnis: Mit ausgeschaltetem Merken schlägt die Leiste nur noch Domains vor. */
const EMPTY_EMAILS: EmailMemory = new EmailMemory();

/** So viele Buchstaben oder Wörter zeigt die Entwickleranzeige je Zeile. */
const REPORT_COUNT: number = 3;
/** Teil 72: So lange nach dem Löschen wählt die Tastatur die Taste allein nach der Berührung (wer löscht, will es anders). */
const KEY_CHOICE_HOLD_MS: number = 1500;

/** Nur Buchstaben (a–z, Umlaute, ß) und Apostrophe innerhalb des Wortes: keine Sonderzeichen, keine Akzente. */
function isPlainWord(word: string): boolean {
  for (let i: number = 0; i < word.length; i++) {
    const c: number = word.charCodeAt(i);
    const arabic: boolean = (c >= 0x0621 && c <= 0x064A) || (c >= 0x0671 && c <= 0x06D3);
    const letter: boolean = arabic || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 196 || c === 214 || c === 220 ||
      c === 223 || c === 228 || c === 246 || c === 252;
    const apostrophe: boolean = (c === 39 || c === 0x2019) && i > 0 && i < word.length - 1;
    if (!letter && !apostrophe) {
      return false;
    }
  }
  return true;
}

/** Großbuchstabe mitten im Wort (iPhone, McDonald, GmbH): bewusst so geschrieben, wird nicht korrigiert. */
function hasInnerUpper(word: string): boolean {
  for (let i: number = 1; i < word.length; i++) {
    const ch: string = word.charAt(i);
    if (ch.toLowerCase() !== ch) {
      return true;
    }
  }
  return false;
}

/**
 * Bedeutung der Tasten: was ein Tippen auf eine Taste im Eingabefeld und im Zustand der Tastatur auslöst.
 * Der Touch-Router sagt nur, welche Taste getippt wurde.
 */
export class KeyActions {
  /** Öffnet das Auswahlfenster für Tastaturen (Hook, setzt der Controller). */
  showPicker: (() => void) | undefined = undefined;
  /** Blendet die Tastatur aus (Hook, setzt der Controller). */
  hideKeyboard: (() => void) | undefined = undefined;
  /** Teil 66: Öffnet den Passwort-Tresor des Systems (Hook, setzt der Controller; er hat den Kontext der Tastatur). */
  vaultHook: (() => void) | undefined = undefined;
  /** Meldet einen Sprachwechsel, damit der Controller das System-Untermodus nachzieht (Hook). */
  languageHook: ((language: string) => void) | undefined = undefined;

  private readonly state: KeyboardState;
  private readonly engine: InputEngine;
  private readonly settings: KeyboardSettings;
  private readonly store: DictionaryStore;
  private readonly personal: PersonalDictionary;
  /** Erkennt die Sprache der letzten Wörter, damit die Vorschläge ihr folgen (Teil 17). */
  private readonly detector: LanguageDetector = new LanguageDetector();
  /** Der Verlauf der Zwischenablage: Bedeutung seiner Bedienung und seine Ablage (Teil 15). */
  readonly clipboard: ClipboardController;
  /** Die Emoji-Ebene: Fläche, Suche, Hautton, zuletzt benutzte (Teil 16). */
  readonly emoji: EmojiController;
  /** Das Angebot der Leiste, kopierten Text einzufügen (Teil 29). */
  readonly clipOffer: ClipOffer;
  /** Gemerkte E-Mail-Adressen (Teil 30). */
  readonly emails: EmailMemory = new EmailMemory();
  /** Wartezeit der Korrektursuche nach dem letzten Tastendruck; die Tests am Rechner stellen sie auf 0. */
  static correctionDelay: number = CORRECTION_DELAY_MS;
  /** Die drei E-Mail-Vorschläge der Leiste (links, Mitte, rechts), solange sie statt der Wortvorschläge stehen. */
  private emailSlots: Array<EmailHint | undefined> = [undefined, undefined, undefined];
  /** Das Stück Adresse vor dem Cursor, für das emailSlots berechnet wurden. */
  private emailToken: string = '';
  /** Die zuletzt gemerkte Adresse, solange nichts weiter getippt wurde (damit sie am Feldende nicht doppelt zählt). */
  private lastNotedEmail: string = '';
  /** Zeitgeber der aufgeschobenen Korrektursuche, -1 wenn keine ansteht. */
  private correctionTimer: number = -1;
  /** Die letzten Schritte der Umschrift (nur arabisch transkribiert), solange der Text vor dem Cursor noch von ihnen stammt. */
  private translit: TranslitPart[] = [];
  /** Das zuletzt getippte Wort der Umschrift samt seinen Tasten (bleibt über das Leerzeichen hinweg, bis das Wort fertig ist). */
  private arabiziWord: TranslitPart[] = [];
  /** Worterkennung der Umschrift (Wortliste und Suche im arabischen Wörterbuch). */
  private readonly arabizi: ArabiziSession = new ArabiziSession();
  private arabiziKey: string = '';
  private arabiziCached: ArabiziResult | undefined = undefined;
  /** Fehler in der Worterkennung der Umschrift; nach ARABIZI_MAX_FAULTS schreibt die Umschrift nur noch Buchstabe für Buchstabe. */
  private arabiziFaults: number = 0;
  private lastShiftTapAt: number = 0;
  private lastSpaceAt: number = 0;
  /** Stand vor dem Leerzeichen, das lastSpaceAt vermerkt, ein Wort? Nur dann macht ein zweites Leerzeichen „. “ daraus. */
  private spaceFollowsWord: boolean = false;
  private autoShifted: boolean = false;
  /** Die drei Vorschläge der Leiste: links, Mitte (der beste), rechts. */
  private slots: Array<Suggestion | undefined> = [undefined, undefined, undefined];
  /**
   * Wahr, solange der Cursor mitten in einem Wort stehen könnte, das nicht von dieser Tastatur getippt wurde
   * (Feld mit vorhandenem Text, Tippen in den Text). Dann wird kein Wort ergänzt, weil der Rest des Wortes
   * hinter dem Cursor unbekannt ist und stehen bliebe.
   */
  private midWordRisk: boolean = true;
  /** Der letzte Schritt war ein Vorschlag, der ein Leerzeichen angehängt hat. */
  private spaceAfterSuggestion: boolean = false;
  /** Letzte Autokorrektur, solange der Rückschritt sie noch zurücknehmen darf. */
  private lastCorrection: CorrectionRecord | undefined = undefined;
  /** Dieses Wort (Schlüssel) wurde bewusst so geschrieben und wird beim nächsten Mal nicht korrigiert. */
  private protectedKey: string = '';
  private cacheId: string = '';
  private cacheResult: CorrectionResult | undefined = undefined;
  /** Teil 73: Ergebnis der letzten Prüfung, ob ein bekanntes Wort ein billiger Tippfehler eines anderen ist. */
  private overrideId: string = '';
  private overrideResult: CorrectionResult | undefined = undefined;
  /** Der Löschzeitpunkt der App, der in der Tastatur schon berücksichtigt ist (-1: noch nicht gelesen). */
  private erasedSeen: number = -1;
  private readonly metrics: Metrics = Metrics.get();
  /** Die Wortsuche für Wischen (Index je Wörterbuch, Suche). */
  private readonly swipeSearch: SwipeSearch = new SwipeSearch();
  /** Das zuletzt gewischte Wort, solange es am Textende steht (Rückschritt, Alternativen, Lernen). */
  private lastSwipe: SwipeRecord | undefined = undefined;
  /** Die rohen Berührungspunkte des angefangenen Wortes (Grundlage des Tippmodells). */
  readonly trail: TouchTrail = new TouchTrail();
  private readonly evidenceSlot: EvidenceSlot = new EvidenceSlot();
  private readonly choiceSlot: ChoiceRowSlot = new ChoiceRowSlot();
  private readonly choiceSecondSlot: ChoiceRowSlot = new ChoiceRowSlot();
  /** Teil 72: Zeitpunkt des letzten Löschens (Rückschritt); −1, wenn noch keines war. */
  private lastDeleteAt: number = -1;
  /** Teil 72: Wie oft die Tastenwahl eine andere als die getroffene Taste nahm, und bei wie vielen Tastendrücken sie rechnete. */
  keyChoiceChanged: number = 0;
  keyChoiceChecked: number = 0;
  /** Zeitgeber der vorgemerkten Berechnung, -1 wenn keine ansteht. */
  private suggestionTimer: number = -1;
  /** Zeitpunkt des letzten Schrittes beim Wischen auf der Leertaste; −1, wenn gerade kein Weg läuft. */
  private dragAt: number = -1;
  /** Uhrzeit des ersten Tastendrucks, der die vorgemerkte Berechnung ausgelöst hat (0 wenn keine ansteht). */
  private queuedAt: number = 0;
  /** Angefangenes Wort und Vorgänger, für die die Felder der Leiste berechnet wurden. */
  private slotPrefix: string = '';
  private slotPrev: string = '';

  constructor(state: KeyboardState, engine: InputEngine, settings: KeyboardSettings, store: DictionaryStore,
    personal: PersonalDictionary) {
    this.state = state;
    this.engine = engine;
    this.settings = settings;
    this.store = store;
    this.personal = personal;
    this.clipboard = new ClipboardController(state, (text: string): void => {
      this.insertClip(text);
    });
    this.emoji = new EmojiController(state, (text: string): void => {
      this.insertClip(text);
    });
    this.clipOffer = new ClipOffer(new OfferBridge(state, this.clipboard, (text: string): void => {
      this.insertClip(text);
    }));
  }

  /**
   * Ein Finger setzt auf einer Taste auf (der Router ruft das vor allem anderen). Eine aufgeschobene Korrektursuche wartet
   * weiter, damit sie nicht zwischen Aufsetzen und Loslassen rechnet. Zeigt die Leiste den Einfügen-Knopf des Systems oder
   * dessen Meldung, verschwindet er jetzt schon: Solange er steht, liegen die Ebenen für Vorschau und Spur nicht über der
   * Tastatur (der Knopf gälte sonst als verdeckt), und die Vorschau dieser Taste soll erscheinen.
   */
  noteTouchDown(): void {
    if (this.correctionTimer !== -1) {
      this.armCorrections();
    }
    const mode: ClipOfferMode = this.state.clipOfferMode;
    if (mode === ClipOfferMode.BUTTON || mode === ClipOfferMode.FAILED) {
      this.clipOffer.dismiss();
    }
  }

  tapKey(model: KeyModel, touch: TouchPoint | undefined = undefined): void {
    if (model.kind !== KeyKind.SHIFT && model.kind !== KeyKind.CAPS && model.kind !== KeyKind.CHAR &&
      model.kind !== KeyKind.DELETE) {
      // Leerzeichen, Eingabe und Ebenenwechsel beenden das angefangene Wort der Umschrift.
      this.endTranslitWord();
    }
    if ((this.state.toolbarOpen || this.state.languageOpen) && model.kind !== KeyKind.SHIFT &&
      model.kind !== KeyKind.CAPS && model.kind !== KeyKind.LANGUAGE) {
      // Wer tippt, will die Vorschläge sehen: Werkzeugleiste und Sprachauswahl machen ihnen Platz.
      this.state.toolbarOpen = false;
      this.state.languageOpen = false;
    }
    if (this.state.emojiSearching) {
      // In der Emoji-Suche gehören Leertaste und Eingabetaste zur Suche, nicht zum Feld.
      if (model.kind === KeyKind.SPACE) {
        this.searchText(' ');
        return;
      }
      if (model.kind === KeyKind.ENTER) {
        this.emoji.searchEnter();
        return;
      }
    }
    switch (model.kind) {
      case KeyKind.CHAR: {
        const swap: PlacedKey | undefined = this.chosenKey(touch);
        if (swap !== undefined && touch !== undefined) {
          // Die Berührung bleibt dieselbe; sie gehört jetzt zur gewählten Taste (so lernt die Anpassung, wohin der Finger wollte).
          this.commitChar(swap.model.output, new TouchPoint(touch.x, touch.y, swap, touch.board));
        } else {
          this.commitChar(model.output, touch);
        }
        break;
      }
      case KeyKind.SHIFT:
        this.toggleShift();
        break;
      case KeyKind.CAPS:
        this.toggleCapsLock();
        break;
      case KeyKind.DELETE:
        this.backspace();
        break;
      case KeyKind.ENTER:
        this.noteEmailAtCursor();
        this.clipOffer.dismiss();
        this.confirmAdaptation();
        this.engine.sendEnter(this.state.profile.enterInsertsNewline, this.state.profile.enterKeyType);
        this.trail.clear();
        this.lastCorrection = undefined;
        this.lastSpaceAt = 0;
        this.midWordRisk = false;
        this.spaceAfterSuggestion = false;
        this.updateAutoShift();
        this.scheduleSuggestions();
        break;
      case KeyKind.SPACE:
        this.tapSpace();
        break;
      case KeyKind.SYMBOLS:
        this.setLayer(Layer.SYMBOLS_1);
        break;
      case KeyKind.SYMBOLS2:
        this.setLayer(Layer.SYMBOLS_2);
        break;
      case KeyKind.LETTERS:
        this.setLayer(Layer.LETTERS);
        break;
      case KeyKind.TAB:
        // Tabulator der iPad-ähnlichen Tablet-Belegung: ein Tabulatorzeichen an die Stelle des Cursors.
        this.commitChar('\t');
        break;
      case KeyKind.EMOJI:
        this.openEmoji(true);
        break;
      case KeyKind.LANGUAGE:
        this.tapLanguageField();
        break;
      case KeyKind.HIDE:
        this.requestHide();
        break;
      default:
        break;
    }
  }

  /**
   * Teil 72: Die Taste, die statt der getroffenen gelten soll, wenn Berührung und Wörterbuch zusammen eine Nachbartaste
   * vorziehen; undefined, wenn die getroffene Taste bleibt. Die Wahl gilt nur beim Schreiben mit Wörterbuch (Vorschläge
   * an, normales Textfeld, lateinische Schrift) und nicht kurz nach dem Löschen.
   */
  private chosenKey(touch: TouchPoint | undefined): PlacedKey | undefined {
    if (touch === undefined || !this.state.keyChoice || !this.state.suggestions || touch.board !== this.state.board ||
      !this.suggestionsAllowed() || isArabicScript(this.state.language) || letterCode(touch.key) < 0) {
      return undefined;
    }
    if (this.lastDeleteAt >= 0 && Clock.nowMs() - this.lastDeleteAt < KEY_CHOICE_HOLD_MS) {
      return undefined;
    }
    if (this.activeSwipe() !== undefined) {
      return undefined;
    }
    const guess: LanguageGuess = this.sentenceGuess();
    this.store.ensure(guess.language);
    const dict: Dictionary | undefined = this.store.get(guess.language);
    if (dict === undefined) {
      return undefined;
    }
    const context: WordContext = WordContext.parse(this.engine.tail(), this.engine.isComplete());
    if (!context.active) {
      return undefined;
    }
    const position: PositionEvidence | undefined = positionOf(this.state.touchModel,
      new TouchSample(touch.key.model.output, touch));
    if (position === undefined) {
      return undefined;
    }
    this.keyChoiceChecked++;
    const second: Dictionary | undefined = this.secondDict(guess.language);
    const prior: Map<number, number> | undefined = KeyChoice.prior(dict, this.choiceRow(dict, context, this.choiceSlot),
      context, this.personal, second,
      second !== undefined ? this.choiceRow(second, context, this.choiceSecondSlot) : undefined,
      secondWeightFor(guess.lead));
    const code: number = KeyChoice.choose(prior, position);
    if (code === position.typed) {
      return undefined;
    }
    const key: PlacedKey | undefined = findLetterKey(this.state.board, String.fromCharCode(code));
    if (key !== undefined) {
      this.keyChoiceChanged++;
    }
    return key;
  }

  /** Die Sprachmodell-Zeile des Vorgängerworts, solange sie dieselbe bleibt (das ganze Wort über). */
  private choiceRow(dict: Dictionary, context: WordContext, slot: ChoiceRowSlot): ContextRow {
    const key: string = `${context.kind}|${context.prev}|${context.prev2}`;
    const cached: ContextRow | undefined = slot.row;
    if (cached !== undefined && slot.dict === dict && slot.key === key) {
      return cached;
    }
    const row: ContextRow = new ContextRow(dict, context);
    slot.dict = dict;
    slot.key = key;
    slot.row = row;
    return row;
  }

  /** Ein Zeichen eintragen (auch aus der Alternativenleiste, dann ohne Berührungspunkt). */
  commitChar(text: string, touch: TouchPoint | undefined = undefined): void {
    if (this.state.emojiSearching) {
      this.searchText(text);
      return;
    }
    if (this.state.language === LANG_AR_TR && isTranslitInput(text)) {
      this.commitTranslit(text);
      return;
    }
    this.endTranslitWord();
    const out: string = applyCase(text, this.state.shift !== ShiftMode.OFF);
    if (out.length === 1 && !isEmailChar(out.charCodeAt(0))) {
      // Ein Zeichen, das in keiner Adresse vorkommt (Komma, Klammer, Doppelpunkt), beendet eine getippte Adresse.
      this.noteEmailAtCursor();
    } else {
      this.lastNotedEmail = '';
    }
    this.clipOffer.dismiss();
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    const dropSpace: boolean = this.spaceAfterSuggestion && out.length === 1 && CLOSING_PUNCTUATION.includes(out) &&
      this.engine.contextKnown() && this.engine.tail().endsWith(' ');
    if (dropSpace) {
      // „Morgen “ + „.“ ergibt „Morgen.“: das vom Vorschlag angehängte Leerzeichen entfällt.
      this.engine.backspace();
    }
    // Ein Satzzeichen beendet das Wort davor: korrigieren oder lernen. Bei einer Korrektur ist das Zeichen schon geschrieben.
    const written: boolean = !dropSpace && out.length === 1 && WORD_END_CHARS.includes(out) && this.finishWord(out);
    if (!written) {
      this.engine.commitText(out);
    }
    // Ein Zeichen im Wort kommt mit seinem Berührungspunkt in die Spur; alles andere beendet das Wort.
    if (out.length === 1 && this.continuesWord(out.charCodeAt(0))) {
      this.trail.push(new TouchSample(out, touch));
    } else {
      this.trail.clear();
    }
    this.spaceAfterSuggestion = false;
    this.lastSpaceAt = 0;
    if (out.length > 0 && !this.continuesWord(out.charCodeAt(0))) {
      this.midWordRisk = false;
    }
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /** Die Kette der Umschrift, soweit der Text vor dem Cursor noch von ihr stammt (sonst leer). */
  private validChain(): TranslitPart[] {
    const chain: TranslitPart[] = this.translit;
    if (chain.length === 0) {
      return chain;
    }
    return this.engine.contextKnown() && this.engine.tail().endsWith(chainText(chain)) ? chain : [];
  }

  /**
   * Ein Buchstabe der Umschrift (arabisch transkribiert): Die deutsche Taste schreibt den arabischen Buchstaben. Folgen wie
   * „s“ „c“ „h“ werden dabei zu einem Buchstaben (ش); die vorigen Zeichen werden ersetzt. Mit der Umschalttaste kommen die
   * emphatischen Buchstaben (S = ص, T = ط, D = ض, Z = ظ, H = ح).
   */
  private commitTranslit(text: string): void {
    this.clipOffer.dismiss();
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    const result: TranslitResult = transliterateWord(this.validChain(), text, this.state.shift !== ShiftMode.OFF);
    if (result.drop > 0) {
      this.engine.replaceTail(result.drop, result.text);
    } else if (result.text.length > 0) {
      this.engine.commitText(result.text);
    }
    this.translit = result.parts;
    this.arabiziWord = [];
    this.prepareArabizi(this.arabicDict());
    this.trail.clear();
    this.spaceAfterSuggestion = false;
    this.lastSpaceAt = 0;
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /** Das Wort der Umschrift ist zu Ende (Leerzeichen, Satzzeichen, Eingabe): Seine Tasten bleiben für die Worterkennung. */
  private endTranslitWord(): void {
    if (this.translit.length > 0) {
      this.arabiziWord = this.translit;
    }
    this.translit = [];
  }

  /**
   * Der Rückschritt direkt nach einem zusammengezogenen Buchstaben der Umschrift (ش aus „sch“) trennt ihn wieder in die
   * einzelnen Buchstaben (سكه), statt ihn zu löschen: So bleibt ein „th“ in „Fathi“ ein ت und ein ه.
   */
  private undoTranslit(): boolean {
    const chain: TranslitPart[] = this.validChain();
    this.translit = [];
    this.arabiziWord = [];
    if (this.state.language !== LANG_AR_TR || chain.length === 0) {
      return false;
    }
    const last: TranslitPart = chain[chain.length - 1];
    if (!last.merged) {
      if (last.arabic.length === 1) {
        // Der Rückschritt nimmt genau diesen Buchstaben zurück; das Wort davor bleibt für die Worterkennung bekannt.
        this.translit = chain.slice(0, chain.length - 1);
      }
      return false;
    }
    this.engine.replaceTail(last.arabic.length, splitMerged(last));
    this.trail.clear();
    this.updateAutoShift();
    this.scheduleSuggestions();
    return true;
  }

  backspace(): void {
    if (this.state.emojiSearching) {
      this.emoji.searchBackspace();
      return;
    }
    if (this.undoTranslit()) {
      return;
    }
    this.lastDeleteAt = Clock.nowMs();
    this.lastNotedEmail = '';
    this.clipOffer.dismiss();
    // Wird gleich nach einem Wort gelöscht (oder eine Korrektur zurückgenommen), war das Wort nicht so gemeint.
    this.state.adaptation.dropStaged();
    // Gleich nach einem Wischen nimmt der Rückschritt das ganze Wort zurück; es wird nicht gelernt.
    const swiped: SwipeRecord | undefined = this.activeSwipe();
    this.lastSwipe = undefined;
    if (swiped !== undefined) {
      this.removeSwiped(swiped);
      return;
    }
    const record: CorrectionRecord | undefined = this.lastCorrection;
    this.lastCorrection = undefined;
    if (record !== undefined && this.restoreOriginal(record)) {
      return;
    }
    this.engine.backspace();
    this.trail.removeLast();
    this.spaceAfterSuggestion = false;
    this.lastSpaceAt = 0;
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  setLayer(layer: Layer): void {
    if (this.state.layer === layer) {
      return;
    }
    this.trail.clear();
    this.state.layer = layer;
    this.state.relayout();
    this.scheduleSuggestions();
  }

  setLanguage(language: string): void {
    if (this.state.language === language || !isKnownLanguage(language)) {
      return;
    }
    this.trail.clear();
    this.translit = [];
    this.arabiziWord = [];
    if (!isActive(this.state.activeLanguages, language)) {
      // Wer zu einer Sprache wechselt (auch über das System), will sie benutzen: Sie wird dabei aktiv.
      const active: string[] = withActive(this.state.activeLanguages, language, true);
      this.state.activeLanguages = active;
      this.settings.setString(SettingKey.ACTIVE_LANGUAGES, joinActive(active));
    }
    this.state.language = language;
    this.settings.setString(SettingKey.LANGUAGE, language);
    if (!hasShiftKey(language)) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    // Wer die Sprache wechselt, will in der neuen schreiben: Die Wörter davor entscheiden nicht mehr über die Vorschläge.
    this.detector.restart(this.engine.tail());
    this.cacheResult = undefined;
    this.state.relayout();
    this.swipeSearch.prepare(this.layoutDict());
    this.updateAutoShift();
    this.scheduleSuggestions();
    if (this.languageHook !== undefined) {
      this.languageHook(language);
    }
  }

  /** Wechselt zur nächsten aktiven Sprache (Sprachfeld der Leiste). */
  cycleLanguage(): void {
    this.setLanguage(nextLanguage(this.state.activeLanguages, this.state.language));
  }

  /**
   * Tippen auf das Sprachfeld der Leiste: Sind mehrere Sprachen aktiv, geht es zur nächsten; ist nur eine aktiv, gibt es
   * nichts zu wechseln, und die Auswahl aller Sprachen öffnet sich (die gewählte wird dabei aktiv).
   */
  tapLanguageField(): void {
    if (this.state.languageOpen) {
      this.state.languageOpen = false;
      return;
    }
    if (this.state.activeLanguages.length > 1) {
      this.cycleLanguage();
      return;
    }
    this.toggleLanguageChooser();
  }

  /** Öffnet oder schließt die Sprachauswahl anstelle der Vorschlagsfelder (langer Druck auf das Sprachfeld). */
  toggleLanguageChooser(): void {
    if (this.state.languageOpen) {
      this.state.languageOpen = false;
      return;
    }
    if (this.state.editOpen || this.state.clipboardOpen || this.state.emojiOpen) {
      this.state.closeEditing();
    }
    this.state.toolbarOpen = false;
    this.state.languageOpen = true;
  }

  /** Wählt eine Sprache in der Sprachauswahl; die Auswahl schließt, und die Sprache wird bei Bedarf aktiv. */
  chooseLanguage(language: string): void {
    this.state.languageOpen = false;
    this.setLanguage(language);
  }

  /** Wechselt zu einer Sprache und schaltet sie ein, falls sie es nicht ist (zum Beispiel weil das System sie gewählt hat). */
  showLanguage(language: string): void {
    this.setLanguage(language);
  }

  /** Das Wörterbuch der Tastatursprache. */
  private layoutDict(): Dictionary | undefined {
    return this.store.get(this.dictionaryOf(this.state.language));
  }

  /** Kennung des Wörterbuchs der Sprache (Arabisch und die Umschrift teilen sich eines); ohne Wörterbuch die Sprache selbst. */
  private dictionaryOf(language: string): string {
    const dict: string | undefined = dictionaryLanguage(language);
    return dict !== undefined ? dict : language;
  }

  /** Gelten Deutsch und Englisch für Vorschläge zusammen (zweisprachig, und die Tastatursprache ist eine davon)? */
  private bilingualLatin(language: string): boolean {
    return this.state.bilingual && (language === 'de' || language === 'en');
  }

  /**
   * Die Sprache der letzten Wörter vor dem Cursor. Ohne zweisprachige Vorschläge, ohne eines der beiden Wörterbücher
   * oder ohne deutliche Hinweise ist es die Sprache der Tastatur.
   */
  private sentenceGuess(): LanguageGuess {
    const layout: string = this.dictionaryOf(this.state.language);
    if (!this.bilingualLatin(layout)) {
      return new LanguageGuess(layout, 0);
    }
    const de: Dictionary | undefined = this.store.get('de');
    const en: Dictionary | undefined = this.store.get('en');
    if (de === undefined || en === undefined) {
      return new LanguageGuess(layout, 0);
    }
    return this.detector.detect(this.engine.tail(), this.engine.isComplete(), layout, de, en);
  }

  /** Das Wörterbuch der Sprache des Satzes; danach richten sich Vorschläge, Korrektur und Wischen. */
  private textDict(): Dictionary | undefined {
    const language: string = this.sentenceGuess().language;
    this.store.ensure(language);
    return this.store.get(language);
  }

  /** Das zweite Wörterbuch für gemischte Vorschläge: die andere Sprache, solange beide Sprachen zusammen gelten. */
  private secondDict(language: string): Dictionary | undefined {
    return this.bilingualLatin(language) ? this.store.get(language === 'de' ? 'en' : 'de') : undefined;
  }

  /** Zeigt das Fenster des Systems, in dem man eine andere Tastatur wählt (Zeile in den Schnelleinstellungen). */
  showKeyboardPicker(): void {
    if (this.showPicker !== undefined) {
      this.showPicker();
    }
  }

  requestHide(): void {
    if (this.hideKeyboard !== undefined) {
      this.hideKeyboard();
    }
  }

  openQuickSettings(open: boolean): void {
    if (open) {
      this.state.cancelTouches();
      this.state.clearOverlays();
      this.state.toolbarOpen = false;
      this.state.languageOpen = false;
    }
    this.state.quickSettingsOpen = open;
  }

  /** Pfeil „>“ in der Leiste: Werkzeugleiste anstelle der Vorschläge ein- oder ausblenden. */
  toggleToolbar(): void {
    this.state.languageOpen = false;
    if (this.state.editOpen || this.state.clipboardOpen || this.state.emojiOpen) {
      // Eine offene Fläche schließt zuerst; der Pfeil führt dann gleich zur Werkzeugleiste.
      this.state.closeEditing();
      this.state.toolbarOpen = true;
      return;
    }
    this.state.toolbarOpen = !this.state.toolbarOpen;
  }

  /**
   * Teil 63: Knopf „L“ der Werkzeugleiste. Aus (wie bisher): ein Tipp schaltet auf Markieren und überschreiben; an (jede andere Art):
   * ein Tipp schaltet zurück auf wie bisher. Der Wert steht in der Einstellung „Wörter ersetzen“ und bleibt erhalten.
   */
  toggleMarkReplace(): void {
    const next: ReplaceMode = this.state.replaceMode === ReplaceMode.DIRECT ? ReplaceMode.MARK : ReplaceMode.DIRECT;
    this.settings.setNumber(SettingKey.REPLACE_MODE, next);
    this.state.replaceMode = next;
  }

  /**
   * Teil 66: Knopf „Passwort-Tresor“ der Werkzeugleiste. Die Tastatur liest keine Passwörter und füllt nichts aus; sie öffnet nur die
   * System-App, in der man sie ansieht. Die Werkzeugleiste klappt dabei zu.
   */
  openPasswordVault(): void {
    this.state.toolbarOpen = false;
    if (this.vaultHook !== undefined) {
      this.vaultHook();
    }
  }

  /** Öffnet oder schließt die Bearbeitungsfläche (Pfeile, Auswahl, Alles, Ausschneiden, Kopieren, Einfügen). */
  openEdit(open: boolean): void {
    if (open) {
      this.state.cancelTouches();
      this.state.clearOverlays();
      this.state.toolbarOpen = false;
      this.state.languageOpen = false;
      this.state.quickSettingsOpen = false;
      this.state.closeClipboard();
      this.state.closeEmoji();
    }
    this.state.selectMode = false;
    this.state.cursorDrag = false;
    this.state.editOpen = open;
  }

  /**
   * Öffnet oder schließt die Fläche mit dem Verlauf der Zwischenablage. Sie ersetzt die Tasten (wie die
   * Bearbeitungsfläche) und öffnet nur, wenn der Verlauf eingeschaltet ist und das Feld nicht privat ist.
   */
  openClipboard(open: boolean): void {
    if (open) {
      if (!this.state.clipboardAllowed()) {
        return;
      }
      this.state.cancelTouches();
      this.state.clearOverlays();
      this.state.toolbarOpen = false;
      this.state.languageOpen = false;
      this.state.quickSettingsOpen = false;
      this.state.closeEditing();
    }
    this.clipboard.open(open);
  }

  /**
   * Öffnet oder schließt die Emoji-Fläche. Sie ersetzt die Tasten (wie die Bearbeitungsfläche) und öffnet nur in
   * normalen Textfeldern. Aus der Emoji-Suche führt das Öffnen zurück zur Fläche.
   */
  openEmoji(open: boolean): void {
    if (open) {
      if (!this.state.emojiAllowed()) {
        return;
      }
      this.state.cancelTouches();
      this.state.clearOverlays();
      this.state.toolbarOpen = false;
      this.state.languageOpen = false;
      this.state.quickSettingsOpen = false;
      this.state.editOpen = false;
      this.state.selectMode = false;
      this.state.cursorDrag = false;
      this.state.closeClipboard();
    }
    this.emoji.open(open);
  }

  /**
   * Beginnt die Emoji-Suche: Die Buchstabenebene erscheint wieder, die Tasten schreiben in die Suche und die Leiste
   * zeigt die Treffer. Die Eingabe der Suche erreicht das Feld nie.
   */
  startEmojiSearch(): void {
    if (!this.state.emojiAllowed()) {
      return;
    }
    this.state.cancelTouches();
    this.state.clearOverlays();
    this.state.quickSettingsOpen = false;
    this.state.closeEditing();
    this.setLayer(Layer.LETTERS);
    this.emoji.startSearch();
  }

  /** Beendet die Emoji-Suche und kehrt zur Emoji-Fläche zurück. */
  stopEmojiSearch(): void {
    this.emoji.stopSearch();
  }

  /** Ein Zeichen der Tastatur geht in die Suche statt ins Feld. */
  private searchText(text: string): void {
    this.emoji.searchAppend(text);
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
  }

  /** Fügt den Text eines Verlaufseintrags (oder der übernommenen Zwischenablage) an der Cursorstelle ein. */
  private insertClip(text: string): void {
    this.engine.commitText(text);
    this.cursorMoved();
  }

  /** Auswahl-Modus: Die Pfeile erweitern die Auswahl, statt den Cursor zu bewegen. */
  toggleSelectMode(): void {
    this.state.selectMode = !this.state.selectMode;
  }

  /** Pfeiltaste der Bearbeitungsfläche: Cursor bewegen oder (im Auswahl-Modus) die Auswahl erweitern. */
  editMove(move: CursorMove): void {
    if (this.state.selectMode) {
      this.engine.selectMove(move, 1);
    } else {
      // Jeder Klick auf eine Pfeiltaste zählt (anders als das Wischen auf der Leertaste, das in trägen Feldern Schritte verwerfen darf).
      this.engine.moveCursor(move, 1, true);
    }
    this.cursorMoved();
  }

  /** Wie viel mal die übliche Strecke der Finger auf der Leertaste je Zeichen (und je Zeile) wandern muss (siehe CursorPilot.gearing). */
  cursorGearing(): number {
    return this.engine.cursorGearing;
  }

  /** Wischen auf der Leertaste: negative Schritte nach links, positive nach rechts. */
  dragCursor(steps: number): void {
    if (steps === 0) {
      return;
    }
    this.engine.moveCursor(steps < 0 ? CursorMove.LEFT : CursorMove.RIGHT, Math.abs(steps));
    this.dragStep();
  }

  /** Halten und senkrecht wandern auf der Leertaste: negative Zeilen nach oben, positive nach unten. */
  dragCursorLines(lines: number): void {
    if (lines === 0) {
      return;
    }
    this.engine.moveCursor(lines < 0 ? CursorMove.UP : CursorMove.DOWN, Math.abs(lines));
    this.dragStep();
  }

  /**
   * Ein Schritt des Wischens. Die Zustände, die cursorMoved zurücksetzt, ändern sich im weiteren Verlauf nicht mehr; nur der
   * erste Schritt eines Weges setzt sie zurück. Das Wischen erzeugt viele Schritte je Sekunde, und die Berechnung der
   * Vorschläge für einen Text, den es gerade gar nicht gibt, wäre bei jedem davon vergeudet.
   */
  private dragStep(): void {
    const now: number = Clock.nowMs();
    const first: boolean = this.dragAt < 0 || now - this.dragAt > DRAG_GAP_MS;
    this.dragAt = now;
    if (first) {
      this.cursorMoved();
    }
  }

  /** Der Finger hat die Leertaste losgelassen (oder die Berührung wurde abgebrochen): Jetzt zeigt die Leiste wieder Vorschläge. */
  cursorDragEnded(): void {
    if (this.dragAt < 0) {
      return;
    }
    this.dragAt = -1;
    this.scheduleSuggestions();
  }

  /** Alles auswählen, Ausschneiden, Kopieren oder Einfügen: Das Feld führt es selbst aus. */
  editAction(action: EditAction): void {
    this.engine.editAction(action);
    if (action === EditAction.COPY) {
      // Der Text ändert sich nicht.
      return;
    }
    // Nach Ausschneiden und Einfügen gibt es keine Auswahl mehr.
    if (action !== EditAction.SELECT_ALL) {
      this.state.selectMode = false;
    }
    this.cursorMoved();
  }

  /**
   * Der Cursor steht nicht mehr am Textende, das die Tastatur kennt: Berührungsspur, Korrektur und Wischwort gelten
   * nicht mehr, und ein Wort, das gleich korrigiert wird, soll nicht gelernt werden.
   */
  private cursorMoved(): void {
    this.state.adaptation.dropStaged();
    this.trail.clear();
    this.lastCorrection = undefined;
    this.lastSwipe = undefined;
    this.lastSpaceAt = 0;
    this.spaceAfterSuggestion = false;
    this.midWordRisk = true;
    this.cacheResult = undefined;
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /**
   * Zeigt im Overlay des Tippmodells, wohin getippt wurde und welche Tasten dazu passen. Der Router ruft das
   * nach dem Tastendruck auf (außerhalb der Zeitmessung); ohne Entwickleranzeige und Overlay-Schalter geschieht nichts.
   */
  showTouch(point: TouchPoint | undefined): void {
    if (point === undefined || !this.state.overlayActive() || point.board !== this.state.board) {
      return;
    }
    this.state.touchView = buildTouchView(this.state.touchModel, this.trail, this.state.board, point);
  }

  /**
   * Ein Wischen ist zu Ende (der Router hat den Pfad ausgewertet). Die Tastatur sucht die passenden Wörter (Form des
   * Pfads, Sprachmodell mit dem Vorwort, eigene Wörter), fügt das beste samt Leerzeichen ein und zeigt es mit zwei
   * Alternativen in der Leiste. Steht ein Wort davor, wird es zuerst abgeschlossen (Korrektur, Lernen) und ein
   * Leerzeichen eingefügt; nach Leerzeichen, Klammer oder Anführungszeichen schließt das Wort direkt an. Gelernt wird
   * das Wort erst, wenn der Nutzer weiterschreibt. Die Entwickleranzeige enthält Koordinaten, Tasten und Wörter aus
   * dem Wörterbuch, nie Text aus dem Feld.
   */
  onSwipe(result: SwipeResult, analysedMs: number): void {
    const started: number = Clock.nowMs();
    this.lastNotedEmail = '';
    this.clipOffer.dismiss();
    // Das vorige Wischen und das vorige getippte Wort gelten mit diesem Wischen als bestätigt; beide fließen schon
    // in die Suche ein (Wortpaare, Häufigkeit).
    this.confirmAdaptation();
    const lead: SwipeLead = leadFor(this.engine.tail());
    const context: WordContext = this.swipeContext(lead);
    const searchStarted: number = Clock.nowMs();
    const outcome: SwipeOutcome = this.swipeSearch.search(this.textDict(), result, context, this.personal);
    const searchMs: number = Clock.nowMs() - searchStarted;
    if (outcome.status === SearchStatus.READY) {
      this.metrics.swipeSearch.add(searchMs);
    }
    const note: string = this.insertSwiped(outcome, lead, context);
    this.state.swipeInfo = new SwipeInfo(keyLetter(result.startKey()), keyLetter(result.endKey()),
      Math.round(result.lengthVp), Math.round(result.durationMs), result.keysText(), analysedMs,
      outcome.describe(SWIPE_WORDS_SHOWN), searchMs, analysedMs + (Clock.nowMs() - started), note);
  }

  /**
   * Das Umfeld für das Sprachmodell beim Wischen: so, als stünde das Wort schon hinter dem Leerzeichen. Das Wort
   * davor und der Satzanfang zählen nur, wenn dort ein Wort stehen darf; hinter einem Bindestrich, Schrägstrich
   * oder Ähnlichem gilt nur die Häufigkeit des Wortes.
   */
  private swipeContext(lead: SwipeLead): WordContext {
    const context: WordContext = WordContext.parse(this.engine.tail() + lead.text, this.engine.isComplete());
    if (context.active && context.prefix.length === 0) {
      return context;
    }
    return WordContext.parse('', false);
  }

  /**
   * Fügt das beste Wort der Suche ein und gibt einen leeren Text zurück; sonst den Grund, warum nichts eingefügt wurde
   * (kein Treffer, Feldtext unbekannt, Auswahl im Feld, Cursor womöglich in einem Wort). Wartet die Suche noch auf den
   * Index oder gibt es kein Wörterbuch, erklärt das schon die Anzeige der Wörter.
   */
  private insertSwiped(outcome: SwipeOutcome, lead: SwipeLead, context: WordContext): string {
    const matches: SwipeMatches | undefined = outcome.matches;
    if (outcome.status !== SearchStatus.READY || matches === undefined) {
      return '';
    }
    if (matches.list.length === 0) {
      return NOTE_NO_MATCH;
    }
    if (!this.engine.contextKnown()) {
      return NOTE_UNKNOWN_TEXT;
    }
    if (this.engine.hasSelection()) {
      return NOTE_SELECTION;
    }
    if (lead.afterWord && this.midWordRisk) {
      return NOTE_MID_WORD;
    }
    this.lastCorrection = undefined;
    this.protectedKey = '';
    // Steht ein Wort davor, wird es abgeschlossen; eine Korrektur schreibt das Leerzeichen gleich mit.
    const written: boolean = lead.afterWord && this.finishWord(' ');
    if (!written && lead.text.length > 0) {
      this.engine.commitText(lead.text);
    }
    this.trail.clear();
    this.lastCorrection = undefined;
    // Erst jetzt steht fest, ob ein neuer Satz beginnt (nach „.“ und Leerzeichen); die Umschalttaste gilt für das Wort.
    this.updateAutoShift();
    const choices: Suggestion[] = buildChoices(matches, this.state.shift);
    if (choices.length === 0) {
      return NOTE_NO_MATCH;
    }
    this.engine.commitText(choices[0].text + ' ');
    this.lastSwipe = new SwipeRecord(choices[0].text, lead.text, context.prevKey,
      context.kind !== ContextKind.SENTENCE_START, choices);
    this.armDoubleSpace();
    this.spaceAfterSuggestion = true;
    this.midWordRisk = false;
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
    return '';
  }

  /**
   * Das zuletzt gewischte Wort, wenn es noch am Textende steht (samt Leerzeichen davor und dahinter); sonst wird es
   * vergessen. Der Text kann sich von außen geändert haben, die Tastatur gleicht ihn mit ihrer Mitschrift ab.
   */
  private activeSwipe(): SwipeRecord | undefined {
    const record: SwipeRecord | undefined = this.lastSwipe;
    if (record === undefined) {
      return undefined;
    }
    if (!this.engine.contextKnown() || this.engine.hasSelection() || !this.engine.tail().endsWith(record.tailText)) {
      this.lastSwipe = undefined;
      return undefined;
    }
    return record;
  }

  /** Das gewischte Wort bleibt stehen: Es wird gelernt, als hätte man es getippt. */
  private confirmSwipe(): void {
    const record: SwipeRecord | undefined = this.lastSwipe;
    if (record === undefined) {
      return;
    }
    this.lastSwipe = undefined;
    const dict: Dictionary | undefined = this.textDict();
    const known: boolean = dict !== undefined && this.isKnown(keyOf(record.text), dict);
    this.learnWord(record.text, record.prevKey, known, record.midSentence);
  }

  /** Rückschritt direkt nach einem Wischen: Wort samt Leerzeichen davor und dahinter verschwindet, gelernt wird nichts. */
  private removeSwiped(record: SwipeRecord): void {
    this.engine.replaceTail(record.tailText.length, '');
    this.lastCorrection = undefined;
    this.trail.clear();
    this.spaceAfterSuggestion = false;
    this.lastSpaceAt = 0;
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /**
   * Tipp auf ein Feld der Leiste nach einem Wischen. Die Mitte zeigt das eingefügte Wort: Tippen bestätigt es. Links
   * und rechts stehen Alternativen: Sie ersetzen das Wort (das Leerzeichen dahinter bleibt) und werden gelernt, das
   * zuerst eingefügte Wort nicht.
   */
  private applySwipeChoice(choice: Suggestion): void {
    const record: SwipeRecord | undefined = this.activeSwipe();
    if (record === undefined) {
      this.updateSuggestions();
      return;
    }
    this.lastSwipe = undefined;
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    if (choice.text !== record.text) {
      this.replaceBeforeCursor(record.text.length + 1, choice.text + ' ');
    }
    const dict: Dictionary | undefined = this.textDict();
    const known: boolean = dict !== undefined && this.isKnown(keyOf(choice.text), dict);
    this.learnWord(choice.text, record.prevKey, known, record.midSentence);
    this.trail.clear();
    this.armDoubleSpace();
    this.spaceAfterSuggestion = true;
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /**
   * Hat die Einstellungs-App etwas geändert? Dann gilt es sofort: Das Layout wird neu gebaut, die Vorschläge werden neu
   * berechnet, ein Sprachwechsel läuft wie der über die lange Leertaste. Ohne Änderung kostet das nur das Lesen der Datei.
   */
  syncSettings(): void {
    const changed: boolean = this.settings.reloadIfChanged();
    if (this.erasedSeen < 0) {
      // Erster Aufruf nach dem Start: Was die App vorher gelöscht hat, ist beim Laden schon berücksichtigt.
      this.erasedSeen = this.settings.erasedAt;
    }
    if (!changed) {
      return;
    }
    if (this.settings.erasedAt > this.erasedSeen) {
      this.erasedSeen = this.settings.erasedAt;
      this.purgeData();
    }
    this.applySettingsToState();
  }

  /**
   * Die App hat über die Verbindung (PeerLink, Teil 40) Werte geschickt; sie stehen schon in den Einstellungen und der Datei der
   * Tastatur. Hier gelten sie wie nach syncSettings: Layout, Vorschläge, Sprache.
   */
  applyRemoteSettings(): void {
    this.applySettingsToState();
  }

  /**
   * Die App hat „Alle Daten löschen“ ausgeführt und es über die Verbindung gemeldet (Zeitpunkt in Millisekunden). Doppelte oder
   * ältere Meldungen bleiben wirkungslos. true, wenn die Tastatur etwas vergessen hat.
   */
  eraseFromApp(at: number): boolean {
    if (!Number.isFinite(at) || at <= 0 || at <= this.settings.erasedAt) {
      return false;
    }
    this.settings.markErased(at);
    this.erasedSeen = this.settings.erasedAt;
    this.purgeData();
    return true;
  }

  /** Überträgt die Einstellungen auf Oberfläche, Zwischenablage, Vorschläge und Sprache. */
  private applySettingsToState(): void {
    const clipboardWas: boolean = this.state.clipboardOn;
    const offerWas: boolean = this.state.clipSuggest;
    const wanted: string = this.state.applyReloadedSettings(this.settings);
    this.state.adaptation.setGeometry(this.state.keyHeight, this.state.numberRow);
    if (this.state.clipboardOn !== clipboardWas) {
      this.clipboard.setEnabled(this.state.clipboardOn);
    }
    if (this.state.clipSuggest !== offerWas) {
      this.clipOffer.settingChanged();
    }
    if (!this.state.devMode || !this.state.touchOverlay) {
      this.state.touchView = undefined;
      this.state.touchReport = undefined;
    }
    if (!this.state.swipe) {
      this.state.swipeInfo = undefined;
    }
    this.cacheResult = undefined;
    if (wanted !== this.state.language) {
      this.setLanguage(wanted);
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /**
   * Die App hat „Alle Daten löschen“ ausgeführt. Damit die Tastatur nichts aus ihrem Arbeitsspeicher zurückschreibt,
   * vergisst sie hier ebenfalls alles: Wörterbuch, Zwischenablage, zuletzt benutzte Emoji, Tippanpassung, Messwerte.
   */
  private purgeData(): void {
    this.personal.clear();
    this.clipboard.eraseAll();
    this.clipOffer.forget();
    this.emails.clear();
    this.lastNotedEmail = '';
    this.emoji.eraseAll();
    this.state.adaptation.reset();
    this.state.adaptation.dropStaged();
    this.state.applyAdaptation();
    this.evidenceSlot.evidence = undefined;
    this.cacheResult = undefined;
    Metrics.get().resetAll();
  }

  /** Ein Eingabefeld beginnt (Profil ist bereits gesetzt, das Textende gelesen). */
  onFieldStart(): void {
    // Hat die App Einstellungen geändert, gelten sie ab diesem Feld.
    this.syncSettings();
    // Hat die App das persönliche Wörterbuch geändert (Wörter gelöscht, importiert), gilt ab jetzt der neue Stand.
    if (this.personal.reloadIfChanged()) {
      this.cacheResult = undefined;
    }
    // Hat die App die Anpassung geändert (Übung, Zurücksetzen), gelten ab jetzt die neuen Versätze.
    this.state.adaptation.dropStaged();
    if (this.state.adaptation.reloadIfChanged()) {
      this.state.applyAdaptation();
      this.evidenceSlot.evidence = undefined;
      this.cacheResult = undefined;
    }
    // Hat die App gemerkte Adressen gelöscht, gilt das ab diesem Feld.
    this.emails.reloadIfChanged();
    this.lastNotedEmail = '';
    this.translit = [];
    this.arabiziWord = [];
    this.trail.clear();
    this.state.shift = ShiftMode.OFF;
    this.autoShifted = false;
    this.lastSpaceAt = 0;
    this.midWordRisk = true;
    this.spaceAfterSuggestion = false;
    this.lastCorrection = undefined;
    this.lastSwipe = undefined;
    this.protectedKey = '';
    this.cacheResult = undefined;
    this.detector.clear();
    this.spaceFollowsWord = false;
    this.updateAutoShift(true);
    this.updateSuggestions(true);
    // Zuletzt: Wurde etwas kopiert, bietet die Leiste es in diesem Feld an (nie in einem Passwortfeld).
    this.clipOffer.fieldStarted();
  }

  /**
   * Das Feld endet gleich (das System meldet das Ende der Eingabe oder blendet die Tastatur aus). Solange das Textende noch
   * bekannt ist, wird eine fertig getippte E-Mail-Adresse gemerkt; danach schreibt die Tastatur ihre Liste.
   */
  beforeFieldEnds(): void {
    this.noteEmailAtCursor();
    this.emails.flush();
  }

  /** Das Feld ist zu Ende: Die Leiste bietet nichts mehr an, die Adressen sind gesichert. */
  onFieldStop(): void {
    this.cancelPending();
    this.clipOffer.fieldStopped();
    this.emails.flush();
    this.emailSlots = [undefined, undefined, undefined];
    this.emailToken = '';
  }

  /** Die Tastatur wird beendet: keine Zeitgeber mehr, nichts mehr im Arbeitsspeicher, was nicht gesichert ist. */
  shutdown(): void {
    this.cancelPending();
    this.swipeSearch.dispose();
    this.clipOffer.forget();
    this.emails.flush();
  }

  /** Das Textende hat sich von außen geändert oder das Feld seine Eigenschaften. */
  onContextChanged(): void {
    // Auch wenn die Tastatur den Text selbst mitführt (Feld nicht lesbar), bleibt nach einer Cursorbewegung von
    // außen offen, ob der Cursor mitten in einem Wort steht.
    const lost: boolean = this.engine.takeInvalidated();
    if (!this.engine.contextKnown() || lost) {
      // Der Cursor wurde von außen bewegt oder das Feld hat sich geändert: Wortmitte nicht ausgeschlossen.
      this.trail.clear();
      this.midWordRisk = true;
      this.spaceAfterSuggestion = false;
      this.lastCorrection = undefined;
      this.lastSwipe = undefined;
    } else if (this.midWordRisk && (this.cursorAtBoundary() || (this.engine.isBlind() && this.engine.isComplete()))) {
      // Führt die Tastatur den Text selbst mit und kennt sie ihn von Anfang an, stammt auch das angefangene Wort von ihr.
      this.midWordRisk = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /** Das Feld hat seine Art geändert (zum Beispiel von Passwort auf Text): Das Angebot der Leiste richtet sich danach. */
  onProfileChanged(): void {
    if (this.state.clipOfferAllowed()) {
      this.clipOffer.fieldStarted();
    } else {
      this.clipOffer.fieldStopped();
    }
    this.onContextChanged();
  }

  /** Ein Wörterbuch ist fertig geladen. */
  onDictionariesChanged(): void {
    this.swipeSearch.prepare(this.layoutDict());
    this.scheduleSuggestions();
  }

  /** Das Feld endet: eine vorgemerkte Berechnung hat keinen Sinn mehr. */
  cancelPending(): void {
    if (this.suggestionTimer !== -1) {
      clearTimeout(this.suggestionTimer);
      this.suggestionTimer = -1;
    }
    this.cancelCorrections();
    this.queuedAt = 0;
  }

  /** Rechnet eine vorgemerkte Berechnung sofort, auch eine aufgeschobene Korrektursuche (Tests, und wenn der Nutzer auf ein Feld tippt). */
  flushSuggestions(): void {
    if (this.suggestionTimer !== -1 || this.correctionTimer !== -1) {
      this.updateSuggestions(true);
    }
  }

  private cancelCorrections(): void {
    if (this.correctionTimer !== -1) {
      clearTimeout(this.correctionTimer);
      this.correctionTimer = -1;
    }
  }

  /** Stellt die Uhr der aufgeschobenen Korrektursuche (neu): Sie läuft, sobald so lange keine Taste mehr kam. */
  private armCorrections(): void {
    this.cancelCorrections();
    this.correctionTimer = Safe.later('Korrektur', (): void => {
      this.correctionTimer = -1;
      this.updateSuggestions(true);
    }, KeyActions.correctionDelay);
  }

  /** Tippen auf eines der drei Vorschlagsfelder (0 links, 1 Mitte, 2 rechts). */
  applySuggestion(slot: number): void {
    const hint: EmailHint | undefined = this.emailSlots[slot];
    if (hint !== undefined) {
      this.applyEmailHint(hint);
      return;
    }
    if (this.slotPrefix === STALE_SLOT) {
      // Die Leiste zeigt noch den vorigen Stand (die Korrektursuche war aufgeschoben): erst rechnen. Steht im getippten Feld
      // danach etwas anderes, gilt das Tippen nicht; der Nutzer sieht den neuen Stand und wählt daraus.
      const seen: string = this.shownText(slot);
      this.updateSuggestions(true);
      if (this.shownText(slot) !== seen) {
        return;
      }
    }
    const suggestion: Suggestion | undefined = this.slots[slot];
    if (suggestion === undefined || this.shownText(slot).length === 0) {
      return;
    }
    if (!this.engine.contextKnown() || this.engine.hasSelection()) {
      this.updateSuggestions(true);
      return;
    }
    if (suggestion.kind === SuggestionKind.SWIPE) {
      this.applySwipeChoice(suggestion);
      return;
    }
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    const context: WordContext = WordContext.parse(this.engine.tail(), this.engine.isComplete());
    const replaces: boolean = suggestion.kind !== SuggestionKind.NEXT_WORD;
    // Die Leiste kann um wenige Millisekunden hinterherhinken: gilt der Vorschlag nicht mehr für den Text, wird nichts ersetzt.
    if (context.prefix !== this.slotPrefix || context.prevKey !== this.slotPrev ||
      (replaces && (!context.active || context.prefix.length !== suggestion.replaceLength))) {
      this.updateSuggestions(true);
      return;
    }
    const dict: Dictionary | undefined = this.textDict();
    const midSentence: boolean = context.kind !== ContextKind.SENTENCE_START;
    if (suggestion.kind === SuggestionKind.VERBATIM) {
      // Das Getippte bleibt stehen und gilt als bewusst geschrieben (wird gelernt, nicht mehr korrigiert).
      const key: string = context.prefixKey;
      const known: boolean = dict !== undefined && this.isKnown(key, dict);
      this.learnWord(context.prefix, context.prevKey, known, midSentence);
      this.learnConfirmed(context.prefix, known);
      this.protectedKey = '';
      this.engine.commitText(' ');
    } else {
      if (replaces) {
        this.replaceBeforeCursor(suggestion.replaceLength, suggestion.text + ' ');
      } else {
        this.engine.commitText(suggestion.text + ' ');
      }
      const known: boolean = dict !== undefined && this.isKnown(keyOf(suggestion.text), dict);
      this.learnWord(suggestion.text, context.prevKey, known, midSentence);
    }
    this.trail.clear();
    this.armDoubleSpace();
    this.spaceAfterSuggestion = true;
    this.midWordRisk = false;
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /**
   * Langer Druck auf ein Vorschlagsfeld: Das Wort wird dauerhaft ausgeblendet, also weder vorgeschlagen noch
   * als Korrektur eingesetzt. Das Getippte in Anführungszeichen gehört dem Nutzer und lässt sich nicht ausblenden, die
   * Alternativen nach einem Wischen auch nicht.
   * Rückgängig macht man das in der App unter „Eigenes Wörterbuch“.
   */
  hideSuggestion(slot: number): boolean {
    const hint: EmailHint | undefined = this.emailSlots[slot];
    if (hint !== undefined) {
      // Eine gemerkte Adresse wird vergessen; Domains gehören zur festen Liste und bleiben.
      if (hint.kind !== EmailHintKind.ADDRESS || !this.emails.remove(hint.address)) {
        return false;
      }
      this.emails.flush();
      this.updateSuggestions(true);
      return true;
    }
    const suggestion: Suggestion | undefined = this.slots[slot];
    if (suggestion === undefined || suggestion.kind === SuggestionKind.VERBATIM ||
      suggestion.kind === SuggestionKind.SWIPE || this.shownText(slot).length === 0) {
      return false;
    }
    if (!this.personal.hide(suggestion.text)) {
      return false;
    }
    this.cacheResult = undefined;
    this.updateSuggestions(true);
    return true;
  }

  /** Stärke der Autokorrektur ändern. */
  setAutocorrect(level: AutocorrectLevel): void {
    if (level === this.state.autocorrect) {
      return;
    }
    this.settings.setNumber(SettingKey.AUTOCORRECT, autocorrectValueOf(level));
    this.state.autocorrect = level;
    this.cacheResult = undefined;
    this.scheduleSuggestions();
  }

  setFlag(key: SettingKey, value: boolean): void {
    this.settings.setBool(key, value);
    switch (key) {
      case SettingKey.NUMBER_ROW:
        this.state.numberRow = value;
        this.state.relayout();
        this.state.adaptation.setGeometry(this.state.keyHeight, value);
        break;
      case SettingKey.KEY_PREVIEW:
        this.state.keyPreview = value;
        break;
      case SettingKey.HAPTICS:
        this.state.haptics = value;
        break;
      case SettingKey.DOUBLE_SPACE:
        this.state.doubleSpace = value;
        break;
      case SettingKey.HOLD_SPACES:
        this.state.holdSpaces = value;
        break;
      case SettingKey.AUTO_CAP:
        this.state.autoCap = value;
        this.updateAutoShift();
        break;
      case SettingKey.SUGGESTIONS:
        this.state.suggestions = value;
        this.updateSuggestions(true);
        break;
      case SettingKey.LEARNING:
        this.state.learning = value;
        break;
      case SettingKey.DEV_MODE:
        this.state.devMode = value;
        if (!value) {
          this.state.touchView = undefined;
          this.state.touchReport = undefined;
        }
        break;
      case SettingKey.TOUCH_OVERLAY:
        this.state.touchOverlay = value;
        if (!value) {
          this.state.touchView = undefined;
          this.state.touchReport = undefined;
        }
        break;
      case SettingKey.SWIPE:
        this.state.swipe = value;
        if (!value) {
          this.state.swipeInfo = undefined;
        }
        break;
      case SettingKey.SPACE_CURSOR:
        this.state.spaceCursor = value;
        break;
      case SettingKey.KEY_CHOICE:
        this.state.keyChoice = value;
        break;
      case SettingKey.BILINGUAL:
        this.state.bilingual = value;
        this.cacheResult = undefined;
        this.scheduleSuggestions();
        break;
      case SettingKey.CLIPBOARD:
        this.clipboard.setEnabled(value);
        break;
      case SettingKey.CLIP_SUGGEST:
        this.state.clipSuggest = value;
        this.clipOffer.settingChanged();
        break;
      case SettingKey.EMAIL_MEMORY:
        this.state.emailMemoryOn = value;
        this.updateSuggestions(true);
        break;
      case SettingKey.FOLLOW_IMMERSIVE:
        // Wirkt ab dem nächsten Eingabefeld; ImeController liest den Wert beim Start eines Feldes.
        this.state.followImmersive = value;
        break;
      default:
        break;
    }
  }

  setKeyHeight(percent: number): void {
    const stepped: number = Math.round(percent / KEY_HEIGHT_STEP) * KEY_HEIGHT_STEP;
    const value: number = Math.min(KEY_HEIGHT_MAX, Math.max(KEY_HEIGHT_MIN, stepped));
    if (value === this.state.keyHeight) {
      return;
    }
    this.settings.setNumber(SettingKey.KEY_HEIGHT, value);
    this.state.keyHeight = value;
    this.state.relayout();
    this.state.adaptation.setGeometry(value, this.state.numberRow);
  }

  /** Feststelltaste des Tablet-Layouts: ein Tipp schaltet die Großschreibung fest ein, der nächste wieder aus. */
  private toggleCapsLock(): void {
    this.state.shift = this.state.shift === ShiftMode.LOCK ? ShiftMode.OFF : ShiftMode.LOCK;
    this.lastShiftTapAt = 0;
    this.autoShifted = false;
  }

  /** Einmal tippen: nächster Buchstabe groß. Schnell zweimal: Feststelltaste. Dann wieder aus. */
  private toggleShift(): void {
    const now: number = Date.now();
    const current: ShiftMode = this.state.shift;
    if (current === ShiftMode.LOCK) {
      this.state.shift = ShiftMode.OFF;
    } else if (current === ShiftMode.ONCE) {
      this.state.shift = (!this.autoShifted && now - this.lastShiftTapAt <= DOUBLE_TAP_SHIFT_MS) ?
        ShiftMode.LOCK : ShiftMode.OFF;
    } else {
      this.state.shift = ShiftMode.ONCE;
    }
    this.lastShiftTapAt = now;
    this.autoShifted = false;
  }

  /**
   * Ein Leerzeichen hinter einem Wort ist geschrieben (von der Leertaste, einem Vorschlag oder einem Wischen): Ein
   * zweites Leerzeichen kurz danach macht daraus „. “.
   */
  private armDoubleSpace(): void {
    this.lastSpaceAt = this.state.doubleSpace ? Date.now() : 0;
    this.spaceFollowsWord = true;
  }

  /**
   * Endet der Text vor dem Cursor mit einem Wort? Kennt die Tastatur das Textende nicht oder liefert das Feld nichts
   * (Apps mit eigenem Eingabefeld, die ihre Antworten verzögern oder Cursorereignisse verspätet melden), zeigt die
   * Berührungsspur, ob gerade ein Wort getippt wurde.
   */
  private wordEndsAtCursor(): boolean {
    if (this.engine.contextKnown()) {
      const tail: string = this.engine.tail();
      if (tail.length > 0) {
        return isWordChar(tail.charCodeAt(tail.length - 1));
      }
    }
    return this.trail.size() > 0;
  }

  /**
   * Widerspricht das bekannte Textende dem Leerzeichen, das die Tastatur eben hinter ein Wort geschrieben hat? Nur dann
   * bleibt es bei einem Leerzeichen. Ist das Textende unbekannt, leer oder zu kurz, um etwas zu sagen, gilt, was die Tastatur
   * selbst geschrieben hat: Apps mit eigenem Eingabefeld melden den Cursor oft verspätet, und die Mitschrift ist dann leer.
   */
  private doubleSpaceContradicted(): boolean {
    if (!this.engine.contextKnown()) {
      return false;
    }
    const tail: string = this.engine.tail();
    if (tail.length === 0) {
      return false;
    }
    if (tail.charCodeAt(tail.length - 1) !== 32) {
      return true;
    }
    return tail.length >= 2 && !allowsDoubleSpace(tail);
  }

  private tapSpace(): void {
    const now: number = Date.now();
    const profile = this.state.profile;
    this.noteEmailAtCursor();
    this.clipOffer.dismiss();
    // Das zweite Leerzeichen kurz nach dem ersten, das hinter einem Wort stand. Das Textende muss nur widersprechen dürfen:
    // Ist es unbekannt oder leer (das Feld antwortet langsam oder meldet den Cursor spät), genügt, was die Tastatur selbst
    // geschrieben hat.
    const quick: boolean = this.lastSpaceAt > 0 && now - this.lastSpaceAt <= DOUBLE_SPACE_MS && this.spaceFollowsWord;
    const allow: boolean = this.state.doubleSpace && !profile.privateInput && quick && !this.doubleSpaceContradicted();
    const wordBefore: boolean = !allow && this.wordEndsAtCursor();
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    // Das Leerzeichen beendet das Wort davor: korrigieren oder lernen. Bei einer Korrektur ist es schon geschrieben.
    // Die Berührungspunkte des Wortes werden dafür noch gebraucht und erst danach verworfen.
    const written: boolean = !allow && this.finishWord(' ');
    this.trail.clear();
    if (!written) {
      // Hinter einem Wort kann ein zweites Leerzeichen ein „. “ daraus machen; träge Felder bekommen es dann in einem Aufruf.
      this.engine.commitSpace(allow, wordBefore && this.state.doubleSpace && !profile.privateInput, this.state.holdSpaces);
    }
    this.lastSpaceAt = allow ? 0 : now;
    this.spaceFollowsWord = wordBefore;
    this.midWordRisk = false;
    this.spaceAfterSuggestion = false;
    // Auf der Zahlen- und Symbolebene führt die Leertaste zu den Buchstaben zurück (Zahlen- und Telefonfelder haben keine).
    if (this.state.layer !== Layer.LETTERS && profile.pad === PadKind.LETTERS) {
      this.setLayer(Layer.LETTERS);
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /** Gehört das Zeichen zu einem Wort (Buchstabe, Ziffer, Apostroph)? Alles andere beendet das Wort. */
  private continuesWord(code: number): boolean {
    return isWordChar(code) || code === 39 || code === 0x2019;
  }

  /** Steht der Cursor nach einem Leerzeichen, einem Satzzeichen oder in einem leeren Feld? */
  private cursorAtBoundary(): boolean {
    const tail: string = this.engine.tail();
    if (tail.length === 0) {
      return this.engine.isComplete();
    }
    return !this.continuesWord(tail.charCodeAt(tail.length - 1));
  }

  /** Vorschläge nur in normalen Textfeldern mit Buchstabentastatur; nie in Passwort-, Zahlen-, E-Mail- und URL-Feldern. */
  private suggestionsAllowed(): boolean {
    const profile = this.state.profile;
    return !profile.privateInput && profile.pad === PadKind.LETTERS && profile.variant === LetterVariant.PLAIN &&
      this.state.layer === Layer.LETTERS && !this.state.emojiSearching && this.engine.contextKnown() &&
      !this.engine.hasSelection() && dictionaryLanguage(this.state.language) !== undefined;
  }

  private shownText(slot: number): string {
    if (slot === SLOT_LEFT) {
      return this.state.sugLeft;
    }
    return slot === SLOT_MID ? this.state.sugMid : this.state.sugRight;
  }

  /**
   * Merkt die Berechnung der Vorschläge vor, statt sie im Tastendruck selbst zu erledigen. So kehrt der
   * Tastendruck sofort zurück, und mehrere schnelle Tasten kosten nur eine Berechnung.
   */
  private scheduleSuggestions(): void {
    // Eine aufgeschobene Korrektursuche gilt dem vorigen Stand; die neue Berechnung stellt sie bei Bedarf wieder.
    this.cancelCorrections();
    if (this.suggestionTimer !== -1) {
      return;
    }
    this.queuedAt = Clock.nowMs();
    this.suggestionTimer = Safe.later('Vorschläge', (): void => {
      this.suggestionTimer = -1;
      this.updateSuggestions();
    }, SUGGESTION_DELAY_MS);
  }

  /**
   * Vorschläge neu berechnen und in die Leiste schreiben (sofort; die Tasten nutzen scheduleSuggestions). Ohne „complete“
   * wird die teure Korrektursuche für ein unbekanntes Wort aufgeschoben, wenn ihr Ergebnis nicht schon vorliegt: Die Leiste
   * behält so lange ihren vorigen Stand (ein Tippen darauf rechnet zuerst), und die Suche läuft, sobald
   * CORRECTION_DELAY_MS lang keine Taste kam.
   */
  private updateSuggestions(complete: boolean = false): void {
    const started: number = Clock.nowMs();
    const queued: number = this.queuedAt > 0 ? this.queuedAt : started;
    this.cancelPending();
    let list: Suggestion[] = [];
    let report: TouchReport | undefined = undefined;
    let deferred: boolean = false;
    this.slotPrefix = '';
    this.slotPrev = '';
    if (this.showEmailHints()) {
      this.showReport(undefined);
      const finishedEarly: number = Clock.nowMs();
      this.metrics.suggestionCompute.add(finishedEarly - started);
      this.metrics.suggestionDelay.add(finishedEarly - queued);
      return;
    }
    if (this.state.suggestions && this.suggestionsAllowed()) {
      const guess: LanguageGuess = this.sentenceGuess();
      const language: string = guess.language;
      this.store.ensure(language);
      const dict: Dictionary | undefined = this.store.get(language);
      // Gleich nach einem Wischen zeigt die Leiste das eingefügte Wort und die Alternativen, bis weitergeschrieben wird.
      const swiped: SwipeRecord | undefined = this.activeSwipe();
      if (swiped !== undefined) {
        list = swiped.choices;
      } else if (dict !== undefined) {
        const context: WordContext = WordContext.parse(this.engine.tail(), this.engine.isComplete());
        this.slotPrefix = context.prefix;
        this.slotPrev = context.prevKey;
        if (context.active && (context.prefix.length === 0 || !this.midWordRisk)) {
          const evidence: TouchEvidence | undefined = this.evidenceFor(context.prefix);
          list = BilingualSuggester.suggest(dict, this.secondDict(language), context, this.personal, evidence,
            secondWeightFor(guess.lead));
          const recognised: Suggestion[] = this.arabiziSuggestions(context, dict);
          if (recognised.length > 0) {
            list = KeyActions.mergeSuggestions(recognised, list);
          } else if (list.length === 0 && context.prefix.length > 0 && this.isCorrectable(context, dict)) {
            if (complete || KeyActions.correctionDelay <= 0 || this.correctionCached(dict, context)) {
              list = this.correctionSuggestions(dict, context);
            } else {
              deferred = true;
            }
          } else if (list.length > 0 && this.state.autocorrect !== AutocorrectLevel.OFF && this.isOverridable(context, dict)) {
            // Ein bekanntes Wort, das ein billiger Tippfehler sein kann: Die Leiste bleibt zuerst, wie sie ist; nach einer
            // kurzen Pause steht das Ersatzwort in der Mitte und das Getippte in Anführungszeichen daneben.
            if (complete || KeyActions.correctionDelay <= 0 || this.overrideCached(dict, context)) {
              list = this.withOverride(dict, context, list);
            } else {
              this.armCorrections();
            }
          }
          if (this.state.overlayActive()) {
            report = this.reportFor(dict, context, list, evidence);
          }
        }
      }
    }
    if (deferred) {
      // Die Leiste bleibt, wie sie ist (kein Aufblitzen leerer Felder); was sie zeigt, gilt als veraltet, bis gerechnet ist.
      this.slotPrefix = STALE_SLOT;
      this.armCorrections();
      const waiting: number = Clock.nowMs();
      this.metrics.suggestionCompute.add(waiting - started);
      this.metrics.suggestionDelay.add(waiting - queued);
      return;
    }
    this.showReport(report);
    // Der beste Vorschlag steht in der Mitte, der zweite links, der dritte rechts.
    this.slots = [list.length > 1 ? list[1] : undefined, list.length > 0 ? list[0] : undefined,
      list.length > 2 ? list[2] : undefined];
    this.state.setSuggestions(this.slotText(SLOT_LEFT), this.slotText(SLOT_MID), this.slotText(SLOT_RIGHT));
    const finished: number = Clock.nowMs();
    this.metrics.suggestionCompute.add(finished - started);
    this.metrics.suggestionDelay.add(finished - queued);
  }

  /**
   * Die Berührungsangaben zu den Buchstaben des angefangenen Wortes, wenn die Spur zum Wort passt und auf der
   * aktuellen Tastenfläche entstanden ist; sonst undefined (dann gelten die festen Kosten für Tippfehler).
   */
  private evidenceFor(prefix: string): TouchEvidence | undefined {
    if (prefix.length === 0 || isArabicScript(this.state.language)) {
      return undefined;
    }
    const board: Board = this.state.board;
    const samples: TouchSample[] | undefined = this.trail.forWord(prefix, board);
    if (samples === undefined) {
      return undefined;
    }
    const last: TouchSample = samples[samples.length - 1];
    const slot: EvidenceSlot = this.evidenceSlot;
    if (slot.evidence !== undefined && slot.board === board && slot.last === last && slot.prefix === prefix &&
      slot.size === samples.length) {
      return slot.evidence;
    }
    const evidence: TouchEvidence = buildEvidence(this.state.touchModel, samples);
    slot.prefix = prefix;
    slot.size = samples.length;
    slot.last = last;
    slot.board = board;
    slot.evidence = evidence;
    return evidence;
  }

  /**
   * Zeilen der Entwickleranzeige: die wahrscheinlichsten Wörter mit ihrem Anteil unter den Kandidaten, und für
   * die zuletzt getippte Taste die Wahrscheinlichkeit aus Berührung und Sprachmodell zusammen.
   */
  private reportFor(dict: Dictionary, context: WordContext, list: Suggestion[], evidence: TouchEvidence | undefined):
    TouchReport | undefined {
    const words: string[] = [];
    for (let i: number = 0; i < list.length && words.length < REPORT_COUNT; i++) {
      if (list[i].kind !== SuggestionKind.VERBATIM && list[i].share > 0) {
        words.push(`${list[i].text} ${formatPercent(list[i].share)}`);
      }
    }
    const letters: string[] = [];
    const length: number = context.prefix.length;
    if (evidence !== undefined && length > 0 && evidence.positions.length === length) {
      const position: PositionEvidence | undefined = evidence.positions[length - 1];
      if (position !== undefined) {
        const row: ContextRow = new ContextRow(dict, context);
        const posterior: LetterShare[] = NextLetters.posterior(dict, row, context.prefixKey.substring(0, length - 1),
          position);
        for (let i: number = 0; i < posterior.length && letters.length < REPORT_COUNT; i++) {
          letters.push(`${posterior[i].letter} ${formatPercent(posterior[i].share)}`);
        }
      }
    }
    if (words.length === 0 && letters.length === 0) {
      return undefined;
    }
    return new TouchReport(words.join(' \u00B7 '), letters.join(' \u00B7 '));
  }

  /** Setzt die Zeilen der Entwickleranzeige in den Zustand; gleiche Zeilen lösen keine Neuzeichnung aus. */
  private showReport(report: TouchReport | undefined): void {
    const shown: TouchReport | undefined = this.state.overlayActive() ? report : undefined;
    const current: TouchReport | undefined = this.state.touchReport;
    if (shown === undefined && current === undefined) {
      return;
    }
    if (shown !== undefined && current !== undefined && shown.words === current.words &&
      shown.letters === current.letters) {
      return;
    }
    this.state.touchReport = shown;
  }

  /**
   * Vorschläge für ein unbekanntes Wort ohne Ergänzungen: die Korrekturen. Wird das Wort beim nächsten
   * Leerzeichen ersetzt, steht links das Getippte in Anführungszeichen (Tippen behält es).
   */
  private correctionSuggestions(dict: Dictionary, context: WordContext): Suggestion[] {
    const result: CorrectionResult = this.correctionFor(dict, context);
    const out: Suggestion[] = [];
    if (result.ranked.length === 0) {
      return out;
    }
    const length: number = context.prefix.length;
    out.push(new Suggestion(result.ranked[0].text, SuggestionKind.CORRECTION, length, result.shares[0]));
    if (result.applies) {
      out.push(new Suggestion(context.prefix, SuggestionKind.VERBATIM, length));
    }
    for (let i: number = 1; i < result.ranked.length; i++) {
      out.push(new Suggestion(result.ranked[i].text, SuggestionKind.CORRECTION, length, result.shares[i]));
    }
    return out;
  }

  /** Teil 73: Das Ersatzwort für ein bekanntes Wort zuerst, das Getippte in Anführungszeichen daneben, dann die übrigen Vorschläge. */
  private withOverride(dict: Dictionary, context: WordContext, list: Suggestion[]): Suggestion[] {
    const result: CorrectionResult = this.overrideFor(dict, context);
    if (!result.applies || result.ranked.length === 0) {
      return list;
    }
    const length: number = context.prefix.length;
    const out: Suggestion[] = [new Suggestion(result.ranked[0].text, SuggestionKind.CORRECTION, length, result.shares[0]),
      new Suggestion(context.prefix, SuggestionKind.VERBATIM, length)];
    for (let i: number = 0; i < list.length && out.length < SLOT_COUNT; i++) {
      if (list[i].text !== out[0].text && list[i].text !== context.prefix) {
        out.push(list[i]);
      }
    }
    return out;
  }

  private slotText(slot: number): string {
    const suggestion: Suggestion | undefined = this.slots[slot];
    if (suggestion === undefined) {
      return '';
    }
    return suggestion.kind === SuggestionKind.VERBATIM ? `\u201E${suggestion.text}\u201C` : suggestion.text;
  }

  // --- E-Mail-Adressen (Teil 30) --------------------------------------------------------------

  /** Liest die Tastatur in diesem Feld mit und darf sie dort Adressen vorschlagen und merken? Nie in Passwortfeldern. */
  private emailContext(): boolean {
    const profile = this.state.profile;
    return profile.readsText && !profile.passwordField && profile.pad === PadKind.LETTERS &&
      !this.state.emojiSearching && this.engine.contextKnown() && !this.engine.hasSelection();
  }

  /** Feld für eine Adresse (E-Mail, Benutzername oder Buchstabentastatur mit „@“-Taste)? */
  private inEmailField(): boolean {
    return this.state.profile.emailField || this.state.profile.variant === LetterVariant.EMAIL;
  }

  /**
   * Zeigt in der Leiste gemerkte Adressen und Domains, wenn gerade eine E-Mail-Adresse getippt wird. Ergebnis: wahr, wenn die
   * Leiste jetzt E-Mail-Vorschläge zeigt (dann gibt es keine Wortvorschläge).
   */
  private showEmailHints(): boolean {
    let hints: EmailHint[] = [];
    let token: string = '';
    if (this.state.suggestions && this.emailContext()) {
      const tail: string = this.engine.tail();
      token = emailTokenOf(tail);
      if (token.length === 0 || !this.midWordRisk) {
        hints = EmailSuggest.hints(tail, this.engine.isComplete(), this.state.emailMemoryOn ? this.emails : EMPTY_EMAILS,
          this.inEmailField());
      }
    }
    if (hints.length === 0) {
      if (this.emailToken.length > 0 || this.emailSlots[SLOT_MID] !== undefined) {
        this.emailSlots = [undefined, undefined, undefined];
        this.emailToken = '';
      }
      return false;
    }
    this.emailToken = token;
    this.emailSlots = [hints.length > 1 ? hints[1] : undefined, hints[0], hints.length > 2 ? hints[2] : undefined];
    this.slots = [undefined, undefined, undefined];
    this.state.setSuggestions(hints.length > 1 ? hints[1].label : '', hints[0].label,
      hints.length > 2 ? hints[2].label : '');
    return true;
  }

  /** Tippen auf einen E-Mail-Vorschlag: Die Adresse oder Domain ersetzt, was davon schon dasteht. */
  private applyEmailHint(hint: EmailHint): void {
    if (!this.emailContext() || emailTokenOf(this.engine.tail()) !== this.emailToken) {
      // Die Leiste hinkt dem Text hinterher: nichts ersetzen, neu rechnen.
      this.updateSuggestions(true);
      return;
    }
    this.confirmAdaptation();
    this.lastCorrection = undefined;
    // In einem Adressfeld steht nur die Adresse; im Fließtext folgt ihr wie nach jedem Vorschlag ein Leerzeichen.
    const spaced: boolean = !this.inEmailField();
    this.replaceBeforeCursor(hint.replaceLength, spaced ? hint.insert + ' ' : hint.insert);
    this.rememberEmail(hint.address);
    this.trail.clear();
    this.midWordRisk = false;
    this.spaceAfterSuggestion = spaced;
    this.lastSpaceAt = 0;
    if (this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
    this.updateAutoShift();
    this.scheduleSuggestions();
  }

  /** Merkt eine Adresse, solange das Gedächtnis eingeschaltet ist. */
  private rememberEmail(address: string): void {
    if (!this.state.emailMemoryOn || !isEmailAddress(address)) {
      return;
    }
    if (address.toLowerCase() === this.lastNotedEmail) {
      return;
    }
    if (this.emails.note(address, Date.now())) {
      this.lastNotedEmail = address.toLowerCase();
    }
  }

  /**
   * Steht direkt vor dem Cursor eine vollständige E-Mail-Adresse, wird sie gemerkt. Das geschieht, wenn die Adresse fertig ist:
   * bei Leerzeichen, Eingabetaste, einem Zeichen, das in keiner Adresse vorkommt, und am Ende des Feldes. Punkte am Ende
   * (Satzende) gehören nicht zur Adresse.
   */
  private noteEmailAtCursor(): void {
    if (!this.state.emailMemoryOn || !this.emailContext()) {
      return;
    }
    const tail: string = this.engine.tail();
    let token: string = emailTokenOf(tail);
    if (token.length === tail.length && !this.engine.isComplete()) {
      // Der Anfang des Stücks liegt außerhalb des mitgelesenen Textendes: Die Adresse wäre abgeschnitten.
      return;
    }
    while (token.length > 0 && token.charCodeAt(token.length - 1) === 46) {
      token = token.substring(0, token.length - 1);
    }
    this.rememberEmail(token);
  }

  // --- Worterkennung der Umschrift (Teil 58) --------------------------------------------------------------------------

  /** Das arabische Wörterbuch, sobald es geladen ist (die Umschrift schreibt arabische Schrift). */
  private arabicDict(): Dictionary | undefined {
    const language: string | undefined = dictionaryLanguage(this.state.language);
    if (language === undefined) {
      return undefined;
    }
    this.store.ensure(language);
    return this.store.get(language);
  }

  /**
   * Die Tasten des Wortes vor dem Cursor: aus dem Mitschreiben der Umschrift, solange der Text dazu passt; sonst aus den
   * arabischen Buchstaben zurückgerechnet (dann ohne die getippten Vokale).
   */
  private arabiziParts(prefix: string): TranslitPart[] {
    const live: TranslitPart[] = this.validChain();
    if (live.length > 0 && chainText(live) === prefix) {
      return live;
    }
    if (this.arabiziWord.length > 0 && chainText(this.arabiziWord) === prefix) {
      return this.arabiziWord;
    }
    return partsFromArabic(prefix);
  }

  /** Startet den Aufbau des Index der Worterkennung; ein Fehler dort lässt die Tastatur weiterlaufen (ohne Erkennung). */
  private prepareArabizi(dict: Dictionary | undefined): void {
    if (this.arabiziFaults >= ARABIZI_MAX_FAULTS) {
      return;
    }
    try {
      this.arabizi.prepare(dict);
    } catch (e) {
      this.noteArabiziFault('Umschrift: Index', e as Error);
    }
  }

  private noteArabiziFault(where: string, err: Error): void {
    this.arabiziFaults++;
    this.arabiziCached = undefined;
    Safe.report(where, err);
  }

  /** Die Erkennung für das Wort vor dem Cursor; das letzte Ergebnis wird für dasselbe Wort wiederverwendet. */
  private arabiziResult(context: WordContext, dict: Dictionary | undefined): ArabiziResult | undefined {
    if (this.state.language !== LANG_AR_TR || context.prefix.length === 0 || this.arabiziFaults >= ARABIZI_MAX_FAULTS) {
      return undefined;
    }
    try {
      return this.arabiziResultUnsafe(context, dict);
    } catch (e) {
      this.noteArabiziFault('Umschrift: Erkennung', e as Error);
      return undefined;
    }
  }

  private arabiziResultUnsafe(context: WordContext, dict: Dictionary | undefined): ArabiziResult | undefined {
    const parts: TranslitPart[] = this.arabiziParts(context.prefix);
    if (parts.length === 0) {
      return undefined;
    }
    this.arabizi.prepare(dict);
    const id: string = `${context.prefix}|${autocorrectValueOf(this.state.autocorrect)}|${this.arabizi.isReady(dict)}|` +
      `${this.personal.version}|${parts.length}`;
    if (this.arabiziCached !== undefined && this.arabiziKey === id) {
      return this.arabiziCached;
    }
    const known: number = dict !== undefined ? dict.findKey(context.prefixKey) : -1;
    let frequency: number = known >= 0 && dict !== undefined ? dict.frequency(known) : 0;
    if (frequency <= 0 && this.personal.isLearned(context.prefixKey)) {
      frequency = ARABIZI_LEARNED_FREQUENCY;
    }
    const result: ArabiziResult = this.arabizi.convert(parts, dict, this.state.autocorrect, frequency);
    this.arabiziKey = id;
    this.arabiziCached = result;
    return result;
  }

  /**
   * Das Wort vor dem Cursor ist fertig: Erkennt die Umschrift das gemeinte Wort (shukran: شكرا), ersetzt es das getippte samt
   * trigger. Der Rückschritt danach bringt das Getippte zurück. Ergebnis: wahr, wenn ersetzt wurde.
   */
  private convertArabizi(context: WordContext, dict: Dictionary | undefined, trigger: string): boolean {
    if (this.state.autocorrect === AutocorrectLevel.OFF || context.prefixKey === this.protectedKey ||
      this.personal.isLearned(context.prefixKey) || !this.startsWord(context.prefix.length)) {
      return false;
    }
    const result: ArabiziResult | undefined = this.arabiziResult(context, dict);
    if (result === undefined || !result.applies || result.hits.length === 0) {
      return false;
    }
    const best: string = result.hits[0].text;
    if (best === context.prefix) {
      return false;
    }
    this.replaceBeforeCursor(context.prefix.length, best + trigger);
    this.lastCorrection = new CorrectionRecord(context.prefix, best, trigger);
    this.learnWord(best, context.prevKey, true, context.kind !== ContextKind.SENTENCE_START);
    this.arabiziWord = [];
    this.protectedKey = '';
    return true;
  }

  /** Die Vorschläge der Leiste für das angefangene Wort der Umschrift (leer, wenn nichts erkannt wird). */
  private arabiziSuggestions(context: WordContext, dict: Dictionary): Suggestion[] {
    const out: Suggestion[] = [];
    const result: ArabiziResult | undefined = this.arabiziResult(context, dict);
    if (result === undefined) {
      return out;
    }
    const length: number = context.prefix.length;
    for (let i: number = 0; i < result.hits.length && out.length < 3; i++) {
      const hit: ArabiziHit = result.hits[i];
      if (hit.text === context.prefix) {
        continue;
      }
      out.push(new Suggestion(hit.text, SuggestionKind.CORRECTION, length));
      if (out.length === 1 && result.applies) {
        // Wird das Wort beim Leerzeichen ersetzt, steht daneben das Getippte in Anführungszeichen (Tippen behält es).
        out.push(new Suggestion(context.prefix, SuggestionKind.VERBATIM, length));
      }
    }
    return out;
  }

  /** Die erkannten Wörter zuerst, danach die übrigen Vorschläge ohne Doppelte. */
  private static mergeSuggestions(first: Suggestion[], rest: Suggestion[]): Suggestion[] {
    const out: Suggestion[] = first.slice();
    for (let i: number = 0; i < rest.length; i++) {
      let known: boolean = false;
      for (let k: number = 0; k < out.length; k++) {
        if (out[k].text === rest[i].text) {
          known = true;
          break;
        }
      }
      if (!known) {
        out.push(rest[i]);
      }
    }
    return out;
  }

  // --- Autokorrektur und Lernen ---------------------------------------------------------------

  /** Steht das Wort in einem Wörterbuch (beider Sprachen), ist es ein Kompositum oder ein eigenes Wort? */
  private isKnown(key: string, dict: Dictionary): boolean {
    if (dict.findKey(key) >= 0 || this.personal.isLearned(key) || Compounds.isCompound(dict, key)) {
      return true;
    }
    // Ein Wort der anderen Sprache gilt nur bei zweisprachigen Vorschlägen als bekannt; sonst würde ein Tippfehler,
    // der zufällig ein englisches Wort ergibt, im deutschen Text nicht korrigiert.
    if (this.otherLanguageKnows(key, dict)) {
      return true;
    }
    // Mit zwei Sprachen gelten deutsche Zusammensetzungen auch in einem englischen Satz als Wörter.
    const german: Dictionary | undefined = this.store.get('de');
    return this.state.bilingual && dict.language !== 'de' && german !== undefined && Compounds.isCompound(german, key);
  }

  /** Steht das Wort im Wörterbuch der anderen Sprache und sind zweisprachige Vorschläge an? */
  private otherLanguageKnows(key: string, dict: Dictionary): boolean {
    const other: Dictionary | undefined = this.bilingualLatin(dict.language) ?
      this.store.get(dict.language === 'de' ? 'en' : 'de') : undefined;
    return other !== undefined && other.findKey(key) >= 0;
  }

  /** Beginnt das Wort an einer Stelle, an der ein Wort stehen darf (nicht hinter @, /, -, # oder einem Punkt)? */
  private startsWord(prefixLength: number): boolean {
    const tail: string = this.engine.tail();
    const index: number = tail.length - prefixLength - 1;
    if (index < 0) {
      return this.engine.isComplete();
    }
    const c: number = tail.charCodeAt(index);
    const space: boolean = c === 32 || c === 9 || c === 10 || c === 160;
    return space || OPENING_CHARS.includes(tail.charAt(index));
  }

  /** Ist das angefangene Wort ein unbekanntes, schlichtes Wort, das korrigiert werden dürfte? */
  private isCorrectable(context: WordContext, dict: Dictionary): boolean {
    const prefix: string = context.prefix;
    if (!context.active || prefix.length < 2 || context.style === CaseStyle.ALL_CAPS) {
      return false;
    }
    if (!isPlainWord(prefix) || hasInnerUpper(prefix) || !this.startsWord(prefix.length)) {
      return false;
    }
    const key: string = context.prefixKey;
    if (key === this.protectedKey || NEVER_CORRECT.includes(key)) {
      return false;
    }
    return !this.isKnown(key, dict);
  }

  /**
   * Teil 73: Steht das angefangene Wort im Wörterbuch und darf es ersetzt werden, wenn ein billiger Tippfehler daraus ein
   * viel wahrscheinlicheres Wort macht („Dre“ → „Der“)? Nicht bei eigenen Wörtern, bei Wörtern der zweiten Sprache und
   * nach einem Rückschritt auf das Original.
   */
  private isOverridable(context: WordContext, dict: Dictionary): boolean {
    const prefix: string = context.prefix;
    if (!context.active || prefix.length < OVERRIDE_MIN_PREFIX || context.style === CaseStyle.ALL_CAPS ||
      isArabicScript(this.state.language) || dictionaryLanguage(this.state.language) === undefined) {
      return false;
    }
    if (!isPlainWord(prefix) || hasInnerUpper(prefix) || !this.startsWord(prefix.length)) {
      return false;
    }
    const key: string = context.prefixKey;
    if (key === this.protectedKey || NEVER_CORRECT.includes(key) || this.personal.isLearned(key)) {
      return false;
    }
    return dict.findKey(key) >= 0 && !this.otherLanguageKnows(key, dict);
  }

  /** Das Ergebnis der Prüfung auf ein billiges Missgeschick bei einem bekannten Wort; dasselbe Wort rechnet nur einmal. */
  private overrideFor(dict: Dictionary, context: WordContext): CorrectionResult {
    const evidence: TouchEvidence | undefined = this.evidenceFor(context.prefix);
    const id: string = this.correctionId(dict, context, evidence);
    const cached: CorrectionResult | undefined = this.overrideResult;
    if (cached !== undefined && this.overrideId === id) {
      return cached;
    }
    const result: CorrectionResult = Corrector.override(dict, context, this.personal, this.state.autocorrect, evidence);
    this.overrideId = id;
    this.overrideResult = result;
    return result;
  }

  /** Liegt das Ergebnis der Prüfung für dieses Wort schon vor? */
  private overrideCached(dict: Dictionary, context: WordContext): boolean {
    return this.overrideResult !== undefined &&
      this.overrideId === this.correctionId(dict, context, this.evidenceFor(context.prefix));
  }

  /** Kennung einer Korrektursuche: Alles, wovon ihr Ergebnis abhängt. */
  private correctionId(dict: Dictionary, context: WordContext, evidence: TouchEvidence | undefined): string {
    const translit: boolean = this.state.language === LANG_AR_TR;
    return `${dict.language}|${translit}|${autocorrectValueOf(this.state.autocorrect)}|${context.prevKey}|` +
      `${context.prefix}|${this.personal.version}|${evidence !== undefined ? evidence.id : 0}`;
  }

  /** Liegt das Ergebnis der Korrektursuche für dieses Wort schon vor? */
  private correctionCached(dict: Dictionary, context: WordContext): boolean {
    return this.cacheResult !== undefined &&
      this.cacheId === this.correctionId(dict, context, this.evidenceFor(context.prefix));
  }

  /**
   * Kandidaten für das angefangene Wort; das letzte Ergebnis wird für dasselbe Wort wiederverwendet. Mit live (Teil 50: der
   * Aufruf kommt aus dem Tastendruck) werden die Suchen gezählt und die Zeit der Suchen ohne fertiges Ergebnis gemessen.
   */
  private correctionFor(dict: Dictionary, context: WordContext, live: boolean = false): CorrectionResult {
    const evidence: TouchEvidence | undefined = this.evidenceFor(context.prefix);
    const translit: boolean = this.state.language === LANG_AR_TR;
    const id: string = this.correctionId(dict, context, evidence);
    const cached: CorrectionResult | undefined = this.cacheResult;
    if (live) {
      this.metrics.lookups++;
    }
    if (cached !== undefined && this.cacheId === id) {
      return cached;
    }
    const began: number = live ? Clock.nowMs() : 0;
    const result: CorrectionResult = Corrector.find(dict, context, this.personal, this.state.autocorrect, evidence,
      translit);
    if (live) {
      this.metrics.misses++;
      this.metrics.correctionLive.add(Clock.nowMs() - began);
    }
    this.cacheId = id;
    this.cacheResult = result;
    return result;
  }

  /** Ersetzt die letzten count Zeichen vor dem Cursor durch text; im Feld ändert sich nur, was sich ändern muss. */
  private replaceBeforeCursor(count: number, text: string): void {
    this.engine.replaceTail(count, text);
  }

  /**
   * Das Wort vor dem Cursor ist fertig, weil trigger (Leerzeichen oder Satzzeichen) folgt. Ist das Wort
   * unbekannt und gibt es einen klaren Kandidaten, wird es samt trigger ersetzt (Ergebnis: wahr). Sonst wird
   * das Wort nur gezählt, damit es nach mehrmaliger Nutzung als eigenes Wort gilt.
   */
  private finishWord(trigger: string): boolean {
    if (!this.suggestionsAllowed() || this.midWordRisk) {
      return false;
    }
    const context: WordContext = WordContext.parse(this.engine.tail(), this.engine.isComplete());
    const dict: Dictionary | undefined = this.textDict();
    if (!context.active || context.prefix.length === 0) {
      return false;
    }
    if (this.state.language === LANG_AR_TR && this.convertArabizi(context, dict, trigger)) {
      return true;
    }
    if (dict === undefined) {
      return false;
    }
    const midSentence: boolean = context.kind !== ContextKind.SENTENCE_START;
    if (this.state.autocorrect !== AutocorrectLevel.OFF) {
      let result: CorrectionResult | undefined = undefined;
      if (this.isCorrectable(context, dict)) {
        result = this.correctionFor(dict, context, true);
      } else if (this.isOverridable(context, dict)) {
        result = this.overrideFor(dict, context);
      }
      const best: Correction | undefined = result !== undefined ? result.best : undefined;
      if (result !== undefined && result.applies && best !== undefined) {
        this.replaceBeforeCursor(context.prefix.length, best.text + trigger);
        // Wurde nur ein Buchstabe ersetzt, zeigt der Berührungspunkt, wo der Finger die gemeinte Taste trifft.
        if (substitutions(context.prefix, best.text) === 1) {
          this.stageAdaptation(context.prefix, best.text);
        }
        this.lastCorrection = new CorrectionRecord(context.prefix, best.text, trigger);
        this.learnWord(best.text, context.prevKey, true, midSentence);
        this.protectedKey = '';
        return true;
      }
    }
    // Teile von Adressen (hinter @, /, -, # oder einem Punkt) werden nicht gelernt.
    if (this.startsWord(context.prefix.length)) {
      const known: boolean = this.isKnown(context.prefixKey, dict);
      this.learnWord(context.prefix, context.prevKey, known, midSentence);
      // Ein bekanntes Wort, das so stehen bleibt, bestätigt die Tasten, die der Finger getroffen hat.
      if (known) {
        this.stageAdaptation(context.prefix, context.prefix);
      }
    }
    this.protectedKey = '';
    return false;
  }

  /**
   * Der Nutzer schreibt weiter: Ein gewischtes Wort gilt als bestätigt (wird gelernt), und die vorgemerkten
   * Berührungen des fertigen Wortes gehen in die Anpassung und wirken sofort im Tippmodell.
   */
  private confirmAdaptation(): void {
    this.confirmSwipe();
    if (this.state.adaptation.confirmStaged()) {
      this.state.applyAdaptation();
      this.evidenceSlot.evidence = undefined;
    }
  }

  /**
   * Merkt die Berührungspunkte des fertigen Wortes für die Anpassung vor, bezogen auf die Tasten des gemeinten
   * Wortes. Sie gelten erst, wenn der Nutzer weiterschreibt. Wie das Lernen von Wörtern nur in Feldern mit Feldtyp
   * und nur mit eingeschaltetem Lernen; die Spur enthält Koordinaten, nie Text.
   */
  private stageAdaptation(typed: string, intended: string): void {
    const state: KeyboardState = this.state;
    if (!state.learning || !state.profile.learns || !state.adaptation.passive || typed.length < 2) {
      return;
    }
    const trail: TouchSample[] | undefined = this.trail.forWord(typed, state.board);
    if (trail === undefined) {
      return;
    }
    state.adaptation.stage(state.adaptationKey(), samplesForWord(state.board, trail, intended, PASSIVE_WEIGHT));
  }

  /**
   * Zählt ein getipptes Wort im persönlichen Wörterbuch, solange „Lernen“ eingeschaltet ist und das Feld seinen
   * Typ angibt (in Feldern ohne Feldtyp könnte ein Passwort stehen).
   */
  private learnWord(word: string, prevKey: string, inSystem: boolean, midSentence: boolean): void {
    if (this.state.learning && this.state.profile.learns) {
      this.personal.noteWord(word, prevKey, inSystem, midSentence);
    }
  }

  /** Wie learnWord, für ein Wort, das der Nutzer bewusst gegen eine Korrektur behalten hat. */
  private learnConfirmed(word: string, inSystem: boolean): void {
    if (this.state.learning && this.state.profile.learns) {
      this.personal.noteConfirmed(word, inSystem);
    }
  }

  /** Rückschritt direkt nach einer Korrektur: das Original steht wieder da (ohne Leerzeichen/Satzzeichen). */
  private restoreOriginal(record: CorrectionRecord): boolean {
    const done: string = record.corrected + record.trailing;
    if (!this.engine.contextKnown() || this.engine.hasSelection() || !this.engine.tail().endsWith(done)) {
      return false;
    }
    this.replaceBeforeCursor(done.length, record.original);
    this.trail.clear();
    this.protectedKey = keyOf(record.original);
    this.learnConfirmed(record.original, false);
    this.spaceAfterSuggestion = false;
    this.lastSpaceAt = 0;
    this.updateAutoShift();
    this.scheduleSuggestions();
    return true;
  }

  /**
   * Setzt die Umschalttaste nach dem Textende (Satzanfang) und nimmt sie zurück, wenn sie nur automatisch kam.
   * Mit assumeStart gilt beim Öffnen eines Feldes, dessen Text noch nicht gelesen ist, ein Satzanfang als wahrscheinlich
   * (leeres Feld, neue Zeile): Die Taste steht sofort richtig, und zeigt das Lesen etwas anderes, geht sie wieder zurück.
   */
  private updateAutoShift(assumeStart: boolean = false): void {
    if (!this.state.autoCap || !this.state.profile.autoCapitalize || !hasCaseAutomation(this.state.language)) {
      if (this.autoShifted && this.state.shift === ShiftMode.ONCE) {
        this.state.shift = ShiftMode.OFF;
      }
      this.autoShifted = false;
      return;
    }
    if (this.state.shift === ShiftMode.LOCK) {
      return;
    }
    const known: boolean = this.engine.contextKnown();
    if (!known && !assumeStart) {
      return;
    }
    const wanted: boolean = known ? startsSentence(this.engine.tail(), this.engine.isComplete()) : true;
    if (wanted && this.state.shift === ShiftMode.OFF) {
      this.state.shift = ShiftMode.ONCE;
      this.autoShifted = true;
    } else if (!wanted && this.autoShifted && this.state.shift === ShiftMode.ONCE) {
      this.state.shift = ShiftMode.OFF;
      this.autoShifted = false;
    }
  }
}
