/**
 * Was für ein Feld gerade bearbeitet wird. Die Zahlenwerte folgen inputMethod.TextInputType und
 * inputMethod.EnterKeyType aus der Huawei-Dokumentation; ich habe sie nicht auf dem Gerät geprüft.
 * Unbekannte Werte werden wie private Felder behandelt (keine Vorschläge, kein Lernen).
 * Ausnahme ist „kein Muster“ (-1, PATTERN_NULL): Apps mit eigenem Eingabefeld (Web, Flutter, Spiele-Engines)
 * geben oft keinen Feldtyp an. Dort wird wie in einem Textfeld vorgeschlagen und korrigiert, aber nichts gelernt,
 * weil es auch ein Passwortfeld sein könnte, das seinen Typ nicht meldet.
 */
export enum PadKind {
  LETTERS = 0,
  NUMBER = 1,
  PHONE = 2
}

export enum LetterVariant {
  PLAIN = 0,
  EMAIL = 1,
  URL = 2
}

/** Die App hat keinen Feldtyp angegeben (PATTERN_NULL). */
export const PATTERN_UNSPECIFIED: number = -1;
const PATTERN_TEXT: number = 0;
const PATTERN_MULTILINE: number = 1;
const PATTERN_NUMBER: number = 2;
const PATTERN_PHONE: number = 3;
const PATTERN_EMAIL: number = 5;
const PATTERN_URL: number = 6;
const PATTERN_VISIBLE_PASSWORD: number = 7;
const PATTERN_NUMBER_PASSWORD: number = 8;
const PATTERN_SCREEN_LOCK_PASSWORD: number = 9;
const PATTERN_USER_NAME: number = 10;
const PATTERN_NEW_PASSWORD: number = 11;
const PATTERN_NUMBER_DECIMAL: number = 12;
/** Feld für einen Bestätigungscode (ab API 20, Wert 13 laut Huawei-Dokumentation; nicht auf dem Gerät geprüft). */
const PATTERN_ONE_TIME_CODE: number = 13;

const ENTER_UNSPECIFIED: number = 0;
const ENTER_NONE: number = 1;
const ENTER_GO: number = 2;
const ENTER_SEARCH: number = 3;
const ENTER_SEND: number = 4;
const ENTER_NEXT: number = 5;
const ENTER_DONE: number = 6;
const ENTER_PREVIOUS: number = 7;
const ENTER_NEW_LINE: number = 8;

function padFor(pattern: number): PadKind {
  if (pattern === PATTERN_NUMBER || pattern === PATTERN_NUMBER_DECIMAL || pattern === PATTERN_NUMBER_PASSWORD ||
    pattern === PATTERN_ONE_TIME_CODE) {
    return PadKind.NUMBER;
  }
  if (pattern === PATTERN_PHONE) {
    return PadKind.PHONE;
  }
  return PadKind.LETTERS;
}

function variantFor(pattern: number): LetterVariant {
  if (pattern === PATTERN_EMAIL) {
    return LetterVariant.EMAIL;
  }
  if (pattern === PATTERN_URL) {
    return LetterVariant.URL;
  }
  return LetterVariant.PLAIN;
}

function labelFor(enterKeyType: number): Resource | undefined {
  if (enterKeyType === ENTER_GO) {
    return $r('app.string.enter_go');
  }
  if (enterKeyType === ENTER_SEARCH) {
    return $r('app.string.enter_search');
  }
  if (enterKeyType === ENTER_SEND) {
    return $r('app.string.enter_send');
  }
  if (enterKeyType === ENTER_NEXT) {
    return $r('app.string.enter_next');
  }
  if (enterKeyType === ENTER_DONE) {
    return $r('app.string.enter_done');
  }
  if (enterKeyType === ENTER_PREVIOUS) {
    return $r('app.string.enter_previous');
  }
  return undefined;
}

export class EditorProfile {
  readonly pattern: number;
  readonly enterKeyType: number;
  readonly pad: PadKind;
  readonly variant: LetterVariant;
  /** Keine Wortvorschläge, keine Korrektur, kein Lernen von Wörtern (Passwort-, Zahlen-, E-Mail- und Adressfelder). */
  readonly privateInput: boolean;
  /**
   * Feld für eine E-Mail-Adresse oder einen Benutzernamen (Teil 29): Hier bietet die Leiste gemerkte Adressen und nach dem
   * „@“ gängige Domains an. Dafür liest die Tastatur das Textende mit, obwohl das Feld sonst als privat gilt.
   */
  readonly emailField: boolean;
  /** Passwortfeld (sichtbar, Zahlen, Sperrbildschirm, neues Passwort): nie mitlesen, nichts anbieten, auch nichts aus der Zwischenablage. */
  readonly passwordField: boolean;
  /** Die Tastatur liest das Textende vor dem Cursor mit (normale Textfelder und E-Mail-Felder). */
  readonly readsText: boolean;
  /** Getippte Wörter dürfen ins eigene Wörterbuch gelernt werden (nicht bei Feldern ohne Feldtyp). */
  readonly learns: boolean;
  readonly forceNumberRow: boolean;
  readonly autoCapitalize: boolean;
  readonly enterInsertsNewline: boolean;
  /** Beschriftung der Enter-Taste; undefined bedeutet: Pfeilsymbol. */
  readonly enterLabel: Resource | undefined;

  constructor(pattern: number, enterKeyType: number) {
    const declaredText: boolean = pattern === PATTERN_TEXT || pattern === PATTERN_MULTILINE;
    const textLike: boolean = declaredText || pattern === PATTERN_UNSPECIFIED;
    this.pattern = pattern;
    this.enterKeyType = enterKeyType;
    this.pad = padFor(pattern);
    this.variant = variantFor(pattern);
    this.privateInput = !textLike;
    this.emailField = pattern === PATTERN_EMAIL || pattern === PATTERN_USER_NAME;
    this.passwordField = pattern === PATTERN_VISIBLE_PASSWORD || pattern === PATTERN_NUMBER_PASSWORD ||
      pattern === PATTERN_SCREEN_LOCK_PASSWORD || pattern === PATTERN_NEW_PASSWORD;
    this.readsText = textLike || this.emailField;
    this.learns = declaredText;
    this.forceNumberRow = pattern === PATTERN_VISIBLE_PASSWORD || pattern === PATTERN_SCREEN_LOCK_PASSWORD ||
      pattern === PATTERN_USER_NAME || pattern === PATTERN_NEW_PASSWORD;
    this.autoCapitalize = textLike;
    // Zeilenumbruch: (1) Meldet das Feld „Zeilenumbruch“ (8) als Typ seiner Eingabetaste, dann gilt das in jedem Buchstabenfeld,
    // auch ohne Feldtyp oder mit einem unbekannten. So melden sich die Mehrzeilenfelder von ArkUI (TextArea und RichEditor,
    // etwa in den Notizen); ihr Standard ist „Zeilenumbruch“. (2) Meldet ein Feld mit Feldtyp Text oder Mehrzeilig keinen
    // Aktionstyp (nichts, keine Funktion), ist die Eingabetaste ein Zeilenumbruch. In Feldern ohne Feldtyp und ohne
    // Zeilenumbruch-Typ bleibt es bei der Aktion des Feldes (Suchen, Senden, Fertig), wie in Web-Feldern und Suchleisten.
    const lettersField: boolean = this.pad === PadKind.LETTERS && !this.passwordField;
    const newLineType: boolean = enterKeyType === ENTER_NEW_LINE;
    this.enterInsertsNewline = (lettersField && newLineType) ||
      (declaredText && (enterKeyType === ENTER_UNSPECIFIED || enterKeyType === ENTER_NONE));
    this.enterLabel = labelFor(enterKeyType);
  }
}
