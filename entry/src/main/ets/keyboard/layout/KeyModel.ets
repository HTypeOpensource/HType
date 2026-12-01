export enum KeyKind {
  CHAR = 0,
  SHIFT = 1,
  DELETE = 2,
  ENTER = 3,
  SPACE = 4,
  SYMBOLS = 5,
  SYMBOLS2 = 6,
  LETTERS = 7,
  /** Feststelltaste des Tablet-Layouts (links neben der mittleren Reihe): schaltet Großbuchstaben fest ein und aus. */
  CAPS = 8,
  /** Tabulator (Tablet-Layout, links neben der obersten Buchstabenreihe, wie bei der iPad-Tastatur). */
  TAB = 9,
  /** Öffnet die Emoji-Fläche (Tablet-Layout, unten links; nur in normalen Textfeldern). */
  EMOJI = 10,
  /** Wechselt die Sprache, wie das Sprachfeld der Leiste (Tablet-Layout, unten; die Beschriftung ist das Kürzel der Sprache). */
  LANGUAGE = 11,
  /** Blendet die Tastatur aus (Tablet-Layout, unten rechts). */
  HIDE = 12,
  /**
   * Rückgängig-Taste der Zahlenansicht im Tablet-Layout (links in der zweiten Reihe, wie bei der iPad-Tastatur). Sie steht
   * ausgegraut da und löst nichts aus: Eine Rückgängig-Aktion für Tastaturen ist mir in der Eingabemethoden-Schnittstelle
   * von HarmonyOS nicht bekannt (HType nutzt dort nur Alles auswählen, Ausschneiden, Kopieren und Einfügen).
   */
  UNDO = 13
}

export enum KeyStyle {
  LETTER = 0,
  FUNCTION = 1,
  ACCENT = 2
}

/**
 * Großschreibung nur für einzelne Zeichen (Buchstaben mit Akzent inklusive). Längere Texte wie „.com“
 * bleiben unverändert, und „ß“ bleibt „ß“, weil toUpperCase daraus „SS“ machen würde.
 */
export function applyCase(text: string, upper: boolean): string {
  if (!upper || text.length === 0 || text.length > 2 || text === 'ß') {
    return text;
  }
  return text.toUpperCase();
}

@ObservedV2
export class KeyModel {
  readonly id: string;
  readonly kind: KeyKind;
  readonly style: KeyStyle;
  readonly label: string;
  readonly upperLabel: string;
  readonly output: string;
  readonly weight: number;
  /** Alternativen bei langem Druck; die erste ist vorgewählt. */
  popup: string[] = [];
  /** Langer Druck öffnet die Emoji-Ebene (Komma-Taste in normalen Textfeldern) statt der Alternativenleiste. */
  opensEmoji: boolean = false;
  smallLabel: boolean = false;
  /**
   * Leerer Raum rechts neben der Taste in Tasteneinheiten (Teil 70: Lücke zwischen dem letzten Buchstaben und der Löschtaste der
   * arabischen Tastatur). Er gehört zur Trefferzelle der Taste, wird aber nicht gezeichnet; die sichtbare Taste bleibt „weight“
   * breit.
   */
  trailingGap: number = 0;
  /**
   * Zweitzeichen (Tablet-Layout, wie bei der iPad-Tastatur): steht klein über dem Buchstaben, und ein kurzer Wisch nach
   * unten schreibt es statt des Buchstabens. Leer: die Taste hat keines.
   */
  hint: string = '';
  @Trace pressed: boolean = false;
  /** Stelle der Berührung in der Taste (vom Tastenrand gerechnet); die Welle der Gboard-Animation geht von hier aus. */
  pressX: number = 0;
  pressY: number = 0;

  constructor(id: string, kind: KeyKind, style: KeyStyle, label: string, output: string, weight: number) {
    this.id = id;
    this.kind = kind;
    this.style = style;
    this.label = label;
    this.upperLabel = applyCase(label, true);
    this.output = output;
    this.weight = weight;
  }
}
