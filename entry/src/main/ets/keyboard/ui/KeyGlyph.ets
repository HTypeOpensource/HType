export enum GlyphKind {
  SHIFT = 0,
  DELETE = 1,
  ENTER = 2,
  GLOBE = 3,
  CHEVRON_DOWN = 4,
  SLIDERS = 5,
  CHEVRON_LEFT = 6,
  CHEVRON_RIGHT = 7,
  CHEVRON_UP = 8,
  TEXT_CURSOR = 9,
  CLIPBOARD = 10,
  PIN = 11,
  CLOSE = 12,
  SMILEY = 13,
  RECENT = 14,
  PEOPLE = 15,
  NATURE = 16,
  FOOD = 17,
  TRAVEL = 18,
  ACTIVITIES = 19,
  OBJECTS = 20,
  SYMBOLS = 21,
  FLAGS = 22,
  SEARCH = 23,
  EXPAND = 24,
  CAPS = 25,
  TAB = 26,
  KEYBOARD_HIDE = 27,
  /** Teil 63: Der Buchstabe L als Linienzeichen (Knopf „Markieren und überschreiben“ in der Werkzeugleiste). */
  LETTER_L = 28,
  /** Teil 66: Ein Schlüssel als Linienzeichen (Knopf „Passwort-Tresor“ in der Werkzeugleiste). */
  KEY = 29,
  /** Teil 69: Gebogener Rückwärtspfeil (Rückgängig-Taste der Zahlenansicht im Tablet-Layout). */
  UNDO = 30
}

/**
 * Alle Symbole liegen auf einem 24x24-Raster und werden als Linien mit runden Enden gezeichnet.
 *
 * Wichtig für Größe und Linienstärke: Die Befehle eines Path rechnet ArkUI in Pixeln, die Maße von Shape und viewPort in
 * vp. Der viewPort ist darum 24 Pixel groß, ausgedrückt in vp (24 geteilt durch die Dichte des Geräts); dann füllt das
 * Raster die Fläche genau. Das Shape skaliert dabei auch die Linienstärke mit dem Faktor Fläche zu viewPort (auf einem
 * Handy mit Dichte 3 und 22 vp Kantenlänge das 2,75-Fache). Die Stärke steht deshalb ebenfalls in Rasterschritten zu
 * einem Pixel, also in vp geteilt durch die Dichte. Vorher stand dort 2 vp: Die Linien waren 5,5 vp dick und füllten die
 * Symbole zu Klumpen.
 */
function pathFor(glyph: GlyphKind, locked: boolean): string {
  switch (glyph) {
    case GlyphKind.SHIFT:
      return locked ? 'M12 3.2 L3.8 11.6 H8.4 V16.4 H15.6 V11.6 H20.2 Z M8.4 20.6 H15.6' :
        'M12 3.8 L3.8 12.4 H8.4 V19.6 H15.6 V12.4 H20.2 Z';
    case GlyphKind.CAPS:
      return 'M12 3.2 L3.8 11.6 H8.4 V16.4 H15.6 V11.6 H20.2 Z M8.4 20.6 H15.6';
    case GlyphKind.DELETE:
      return 'M8.6 5.8 H19.2 A2.3 2.3 0 0 1 21.5 8.1 V15.9 A2.3 2.3 0 0 1 19.2 18.2 H8.6 L2.6 12 Z ' +
        'M12.7 9.6 L17.3 14.4 M17.3 9.6 L12.7 14.4';
    case GlyphKind.ENTER:
      return 'M19.5 5.5 V12 H5 M9.5 7.5 L5 12 L9.5 16.5';
    case GlyphKind.GLOBE:
      return 'M3 12 A9 9 0 1 0 21 12 A9 9 0 1 0 3 12 M3 12 H21 M12 3 C8 7 8 17 12 21 C16 17 16 7 12 3';
    case GlyphKind.CHEVRON_DOWN:
      return 'M6 9.5 L12 15.5 L18 9.5';
    case GlyphKind.SLIDERS:
      return 'M4 7 H11 M15 7 H20 M4 12 H8 M12 12 H20 M4 17 H13 M17 17 H20 ' +
        'M11 7 A2 2 0 1 0 15 7 A2 2 0 1 0 11 7 M8 12 A2 2 0 1 0 12 12 A2 2 0 1 0 8 12 ' +
        'M13 17 A2 2 0 1 0 17 17 A2 2 0 1 0 13 17';
    case GlyphKind.CHEVRON_LEFT:
      return 'M15 5.5 L8.5 12 L15 18.5';
    case GlyphKind.CHEVRON_RIGHT:
      return 'M9 5.5 L15.5 12 L9 18.5';
    case GlyphKind.CHEVRON_UP:
      return 'M6 14.5 L12 8.5 L18 14.5';
    case GlyphKind.TEXT_CURSOR:
      return 'M8.5 4.5 H15.5 M8.5 19.5 H15.5 M12 4.5 V19.5';
    case GlyphKind.CLIPBOARD:
      return 'M8.5 5.5 H6 A1.5 1.5 0 0 0 4.5 7 V19 A1.5 1.5 0 0 0 6 20.5 H18 A1.5 1.5 0 0 0 19.5 19 V7 ' +
        'A1.5 1.5 0 0 0 18 5.5 H15.5 M9 3.5 H15 V7.5 H9 Z M8 12.5 H16 M8 16 H13';
    case GlyphKind.PIN:
      return 'M9 3.5 H15 L14 9.5 L17 13 H7 L10 9.5 Z M12 13 V20.5';
    case GlyphKind.CLOSE:
      return 'M6.5 6.5 L17.5 17.5 M17.5 6.5 L6.5 17.5';
    case GlyphKind.SMILEY:
      return 'M3 12 A9 9 0 1 0 21 12 A9 9 0 1 0 3 12 M8.8 9.6 V10.4 M15.2 9.6 V10.4 M8 14.2 C9.2 16.8 14.8 16.8 16 14.2';
    case GlyphKind.RECENT:
      return 'M3 12 A9 9 0 1 0 21 12 A9 9 0 1 0 3 12 M12 7.2 V12 L15.2 14';
    case GlyphKind.PEOPLE:
      return 'M8.8 8 A3.2 3.2 0 1 0 15.2 8 A3.2 3.2 0 1 0 8.8 8 M5 20 C5 15.6 8 13.8 12 13.8 C16 13.8 19 15.6 19 20';
    case GlyphKind.NATURE:
      return 'M5 19 C4.5 10 9.5 5 19.5 4.5 C19.5 14.5 14.5 19.5 5 19 Z M5 19 L12.5 11.5';
    case GlyphKind.FOOD:
      return 'M5 9 H16 V14 A4 4 0 0 1 12 18 H9 A4 4 0 0 1 5 14 Z M16 10.5 H17.5 A2.2 2.2 0 0 1 17.5 14.9 H15.6 ' +
        'M8 3.8 V6 M12 3.8 V6';
    case GlyphKind.TRAVEL:
      return 'M3.5 16.5 V12.2 L6 7.5 H18 L20.5 12.2 V16.5 Z M3.5 12.2 H20.5 M7 16.5 V19 M17 16.5 V19';
    case GlyphKind.ACTIVITIES:
      return 'M8 4.5 H16 V10.2 A4 4 0 0 1 8 10.2 Z M8 6.2 H5 V8 A3 3 0 0 0 8 11 M16 6.2 H19 V8 A3 3 0 0 1 16 11 ' +
        'M12 14.2 V17.2 M8.5 19.5 H15.5 M9.5 17.2 H14.5';
    case GlyphKind.OBJECTS:
      return 'M9.2 17.5 H14.8 M10.2 20.5 H13.8 M12 3.5 A5.6 5.6 0 0 0 8.9 13.8 C9.7 14.5 10.1 15.3 10.1 16.1 V17.5 ' +
        'H13.9 V16.1 C13.9 15.3 14.3 14.5 15.1 13.8 A5.6 5.6 0 0 0 12 3.5 Z';
    case GlyphKind.SYMBOLS:
      return 'M12 20.5 C5 15.5 3.5 11.5 3.5 9 A4.6 4.6 0 0 1 12 7.2 A4.6 4.6 0 0 1 20.5 9 C20.5 11.5 19 15.5 12 20.5 Z';
    case GlyphKind.FLAGS:
      return 'M6 21 V4 M6 5 H18 L15.5 9 L18 13 H6';
    case GlyphKind.SEARCH:
      return 'M4 11 A7 7 0 1 0 18 11 A7 7 0 1 0 4 11 M16 16 L20.5 20.5';
    case GlyphKind.EXPAND:
      return 'M3.5 12 H20.5 M7.5 8 L3.5 12 L7.5 16 M16.5 8 L20.5 12 L16.5 16';
    case GlyphKind.TAB:
      return 'M3.5 12 H15.5 M11 7.5 L15.5 12 L11 16.5 M20 6.5 V17.5';
    case GlyphKind.KEYBOARD_HIDE:
      return 'M4.5 4.5 H19.5 A2 2 0 0 1 21.5 6.5 V14 A2 2 0 0 1 19.5 16 H4.5 A2 2 0 0 1 2.5 14 V6.5 A2 2 0 0 1 4.5 4.5 Z ' +
        'M6.5 8.2 H6.6 M10 8.2 H10.1 M14 8.2 H14.1 M17.5 8.2 H17.6 M7.5 12 H16.5 M9 19 L12 21.8 L15 19';
    case GlyphKind.UNDO:
      return 'M8 5 L3.5 9.5 L8 14 M3.5 9.5 H15 A5 5 0 0 1 15 19.5 H9';
    case GlyphKind.LETTER_L:
      return 'M8.5 4.5 V19.5 H16.5';
    case GlyphKind.KEY:
      return 'M3.5 8.5 A5 5 0 1 0 13.5 8.5 A5 5 0 1 0 3.5 8.5 M12 12 L20.5 20.5 M16.5 16.5 L19.5 13.5 M14 14 L16 12';
    default:
      return '';
  }
}

/** Kantenlänge des Zeichenrasters in Rasterschritten (die Pfade unten gehen von 0 bis 24). */
const GRID: number = 24;
/** Linienstärke in Rasterschritten (bei 22 vp Kantenlänge rund 1,6 vp), ähnlich den Symbolen der iOS-Tastatur. */
const STROKE: number = 1.75;

@ComponentV2
export struct KeyGlyph {
  @Require @Param glyph: GlyphKind;
  @Param glyphSize: number = 22;
  @Param filled: boolean = false;
  @Param locked: boolean = false;
  @Param tint: ResourceColor = $r('app.color.key_label');

  /** Pixel je vp; ist die Dichte nicht lesbar, gilt 1. */
  private pixelsPerVp(): number {
    const value: number = this.getUIContext().vp2px(1);
    return value > 0 ? value : 1;
  }

  /** Größe des 24-Pixel-Rasters in vp. */
  private gridVp(): number {
    return GRID / this.pixelsPerVp();
  }

  /** Linienstärke im Maß des viewPort (ein Rasterschritt ist ein Pixel). */
  private strokeVp(): number {
    return STROKE / this.pixelsPerVp();
  }

  build() {
    Shape() {
      Path()
        .commands(pathFor(this.glyph, this.locked))
        .fill(this.filled ? this.tint : Color.Transparent)
        .stroke(this.tint)
        .strokeWidth(this.strokeVp())
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
    }
    .viewPort({ x: 0, y: 0, width: this.gridVp(), height: this.gridVp() })
    .width(this.glyphSize)
    .height(this.glyphSize)
  }
}
