import { KeyboardState, ShiftMode } from '../KeyboardState';
import { languageTag } from '../lang/Languages';
import { PlacedKey } from '../layout/Board';
import { KeyKind, KeyModel, KeyStyle } from '../layout/KeyModel';
import { edgeWidthOf, EdgeLevel, glassSpecOf, KeyAnimSpec, keyAnimSpecOf } from '../look/Appearance';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** Die Welle der Gboard-Animation beginnt in dieser Größe und wächst in rippleGrowMs (KeyAnimSpec) auf die volle Größe. */
const RIPPLE_START_SCALE: number = 0.25;
/** Deckkraft der Welle auf der Taste in der Akzentfarbe (dort ist die Fläche schon farbig, die Welle ist weiß). */
const RIPPLE_ACCENT_ALPHA: number = 0.3;
/** Abstand des Zweitzeichens vom oberen Tastenrand (vp). */
const HINT_TOP_VP: number = 4;
/** So viel Oberrand (vp, die Schrift rückt um die Hälfte nach unten) bekommt der Buchstabe, wenn ein Zweitzeichen darüber steht. */
const HINT_LABEL_SHIFT_VP: number = 12;
/** Rand (vp, insgesamt) links und rechts, den ein arabischer Buchstabe frei lässt; breite Formen wie „ض“ und „ص“ schrumpfen, bis sie so in die Taste passen. */
const ARABIC_LABEL_PADDING_VP: number = 4;
/** Kleinster Anteil der Schriftgröße, auf den ein arabischer Buchstabe schrumpfen darf. */
const ARABIC_LABEL_MIN_SCALE: number = 0.5;

/** Ist das erste Zeichen der Beschriftung ein Buchstabe aus dem Unicode-Block „Arabisch“? */
function isArabicLabel(label: string): boolean {
  if (label.length === 0) {
    return false;
  }
  const code: number = label.charCodeAt(0);
  return code >= 0x0600 && code <= 0x06FF;
}

/**
 * Eine Taste im Stil der iOS-Tastatur: flache Flächen in einer Farbe für alle Tasten, große Rundung, keine Schatten.
 * Position und Größe kommen aus der Layout-Engine; dieselben Rechtecke benutzt der Touch-Router.
 * Der Gedrückt-Zustand folgt der gewählten Tastenanimation (Teil 25, in Teil 29 überarbeitet). „iOS“ (Voreinstellung): Die
 * Fläche wechselt beim Aufsetzen sofort die Farbe und blendet beim Loslassen in 90 ms zurück, ohne Skalierung oder Schatten.
 * „Sanft“: Die Fläche blendet beim Loslassen in 160 ms zurück. „Gboard“: Statt die Fläche umzufärben, läuft von der
 * Berührungsstelle eine Welle über die Taste (sie wächst in 150 ms, erst schnell, dann langsamer, und blendet beim Loslassen
 * in 180 ms aus). In allen drei Fällen bleibt der Gedrückt-Zustand mindestens so lange stehen, wie die Animation vorgibt
 * (holdMs; der TouchRouter nimmt ihn erst danach zurück), damit auch ein sehr kurzes Tippen zu sehen ist. Die Füllung liegt als eigene Fläche unter der
 * Beschriftung, damit die Glas-Stärke sie durchsichtig machen kann, ohne die Schrift mit zu verblassen. Rand und Akzentfarbe folgen den Einstellungen des
 * Erscheinungsbilds. Die Leertaste zeigt unten rechts das Kürzel der Sprache, wie bei iOS.
 */
@ComponentV2
export struct KeyCap {
  @Require @Param placed: PlacedKey;
  @Require @Param state: KeyboardState;

  build() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.fillColor())
        .borderRadius(this.state.metrics.cornerRadius)
        .opacity(this.fillOpacity())
        .animation({ duration: this.fadeMs(), curve: this.placed.model.pressed ? Curve.Linear : Curve.EaseOut })
      if (this.rippleVisible()) {
        Column()
          .width(this.rippleSize())
          .height(this.rippleSize())
          .borderRadius(this.rippleSize() / 2)
          .backgroundColor(this.rippleColor())
          .opacity(this.rippleAlpha())
          .position({
            x: this.placed.model.pressX - this.rippleSize() / 2,
            y: this.placed.model.pressY - this.rippleSize() / 2
          })
          .transition(this.rippleEffect())
          .hitTestBehavior(HitTestMode.None)
      }
      this.Face()
    }
    .width(this.placed.w)
    .height(this.placed.h)
    .position({ x: this.placed.x, y: this.placed.y })
    .borderRadius(this.state.metrics.cornerRadius)
    .clip(this.anim().ripple)
    .borderWidth(edgeWidthOf(this.state.edge))
    .borderColor(this.state.edge === EdgeLevel.STRONG ? $r('app.color.key_edge_strong') : $r('app.color.key_edge'))
  }

  @Builder
  Face() {
    if (this.placed.model.kind === KeyKind.CHAR) {
      if (this.placed.model.hint.length > 0) {
        // Wie bei der iPad-Tastatur: Das Zweitzeichen steht klein oben, der Buchstabe sitzt etwas tiefer.
        Text(this.placed.model.hint)
          .width('100%')
          .textAlign(TextAlign.Center)
          .fontSize(this.state.metrics.hintSize)
          .fontColor($r('sys.color.font_tertiary'))
          .maxLines(1)
          .position({ x: 0, y: HINT_TOP_VP })
          .opacity(this.state.cursorDrag ? 0.25 : 1)
          .hitTestBehavior(HitTestMode.None)
      }
      if (isArabicLabel(this.placed.model.label)) {
        // Arabische Buchstaben sind unterschiedlich breit; zu breite Formen („ض“, „ص“) verkleinern sich, statt über den Tastenrand zu ragen.
        Text(this.state.caseText(this.placed.model.label))
          .fontSize(this.labelSizeOf())
          .minFontSize(this.labelSizeOf() * ARABIC_LABEL_MIN_SCALE)
          .maxFontSize(this.labelSizeOf())
          .fontColor($r('app.color.key_label'))
          .maxLines(1)
          .textAlign(TextAlign.Center)
          .width(this.placed.w - ARABIC_LABEL_PADDING_VP)
          .margin({ top: this.placed.model.hint.length > 0 ? HINT_LABEL_SHIFT_VP : 0 })
          .opacity(this.state.cursorDrag ? 0.25 : 1)
      } else {
        Text(this.state.caseText(this.placed.model.label))
          .fontSize(this.labelSizeOf())
          .fontColor($r('app.color.key_label'))
          .maxLines(1)
          .margin({ top: this.placed.model.hint.length > 0 ? HINT_LABEL_SHIFT_VP : 0 })
          .opacity(this.state.cursorDrag ? 0.25 : 1)
      }
    } else if (this.placed.model.kind === KeyKind.SPACE) {
      if (this.state.cursorDrag) {
        KeyGlyph({ glyph: GlyphKind.TEXT_CURSOR, glyphSize: this.state.metrics.iconSize })
      } else {
        Stack({ alignContent: Alignment.BottomEnd }) {
          Text(languageTag(this.state.language))
            .fontSize(this.state.metrics.smallLabelSize - 4)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.font_tertiary'))
            .maxLines(1)
            .margin({ right: 10, bottom: 5 })
        }
        .width('100%')
        .height('100%')
      }
    } else if (this.placed.model.kind === KeyKind.SHIFT) {
      KeyGlyph({
        glyph: GlyphKind.SHIFT,
        glyphSize: this.state.metrics.iconSize,
        filled: this.shiftShown() !== ShiftMode.OFF,
        locked: this.shiftShown() === ShiftMode.LOCK,
        tint: this.shiftTint()
      })
    } else if (this.placed.model.kind === KeyKind.CAPS) {
      KeyGlyph({
        glyph: GlyphKind.CAPS,
        glyphSize: this.state.metrics.iconSize,
        filled: this.state.shift === ShiftMode.LOCK,
        tint: this.state.shift === ShiftMode.LOCK ? $r('sys.color.font_on_primary') : $r('sys.color.font_primary')
      })
    } else if (this.placed.model.kind === KeyKind.DELETE) {
      KeyGlyph({ glyph: GlyphKind.DELETE, glyphSize: this.state.metrics.iconSize })
    } else if (this.placed.model.kind === KeyKind.TAB) {
      KeyGlyph({ glyph: GlyphKind.TAB, glyphSize: this.state.metrics.iconSize })
    } else if (this.placed.model.kind === KeyKind.UNDO) {
      // Wie bei der iPad-Tastatur ohne Änderung zum Rückgängigmachen: blass, ohne Wirkung.
      KeyGlyph({ glyph: GlyphKind.UNDO, glyphSize: this.state.metrics.iconSize, tint: $r('sys.color.font_tertiary') })
    } else if (this.placed.model.kind === KeyKind.EMOJI) {
      KeyGlyph({ glyph: GlyphKind.SMILEY, glyphSize: this.state.metrics.iconSize })
    } else if (this.placed.model.kind === KeyKind.HIDE) {
      KeyGlyph({ glyph: GlyphKind.KEYBOARD_HIDE, glyphSize: this.state.metrics.iconSize })
    } else if (this.placed.model.kind === KeyKind.ENTER) {
      this.EnterFace(this.state.profile.enterLabel)
    } else {
      Text(this.placed.model.label)
        .fontSize(this.state.metrics.smallLabelSize)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.key_label'))
        .maxLines(1)
    }
  }

  @Builder
  EnterFace(label: Resource | undefined) {
    if (label !== undefined) {
      // Wörter wie „Suchen“ passen nicht immer in die Taste; die Schrift verkleinert sich, statt abgeschnitten zu werden.
      Text(label)
        .fontSize(this.state.metrics.smallLabelSize)
        .minFontSize(10)
        .maxFontSize(this.state.metrics.smallLabelSize)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_on_primary'))
        .maxLines(1)
        .textAlign(TextAlign.Center)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width(this.placed.w - 8)
    } else {
      KeyGlyph({
        glyph: GlyphKind.ENTER,
        glyphSize: this.state.metrics.iconSize,
        tint: $r('sys.color.font_on_primary')
      })
    }
  }

  /**
   * Deckkraft der Füllung: Buchstaben- und Funktionstasten folgen der Glas-Stärke, die Taste in der Akzentfarbe bleibt
   * deckend (gedrückt etwas heller).
   */
  private fillOpacity(): number {
    const model: KeyModel = this.placed.model;
    if (model.style === KeyStyle.ACCENT) {
      return this.tinted() ? 0.82 : 1;
    }
    if (this.lockedKey(model)) {
      return 1;
    }
    return glassSpecOf(this.state.glass).keyAlpha;
  }

  /** Schriftgröße der Buchstaben auf dieser Taste. */
  private labelSizeOf(): number {
    return this.placed.model.smallLabel ? this.state.metrics.smallLabelSize : this.state.metrics.labelSize;
  }

  /**
   * Zustand, den die Umschalttaste zeigt. Im Tablet-Layout meldet die Feststelltaste die feste Umschaltung; die beiden
   * Umschalttasten zeigen sie dann wie ein einzelnes Großschreiben, damit nicht drei Tasten in der Akzentfarbe stehen.
   */
  private shiftShown(): ShiftMode {
    const mode: ShiftMode = this.state.shift;
    return mode === ShiftMode.LOCK && this.state.metrics.tablet ? ShiftMode.ONCE : mode;
  }

  /** Steht diese Taste in der Akzentfarbe, weil die Großschreibung fest eingeschaltet ist? */
  private lockedKey(model: KeyModel): boolean {
    if (model.kind === KeyKind.CAPS) {
      return this.state.shift === ShiftMode.LOCK;
    }
    return model.kind === KeyKind.SHIFT && this.shiftShown() === ShiftMode.LOCK;
  }

  /** Pfeil der Umschalttaste: bei fester Umschaltung weiß auf der Akzentfarbe, bei einmaliger dunkel auf heller Fläche. */
  private shiftTint(): Resource {
    const mode: ShiftMode = this.shiftShown();
    if (mode === ShiftMode.LOCK) {
      return $r('sys.color.font_on_primary');
    }
    return mode === ShiftMode.ONCE ? $r('app.color.key_shift_on_glyph') : $r('sys.color.font_primary');
  }

  private fillColor(): ResourceColor {
    const model: KeyModel = this.placed.model;
    if (model.style === KeyStyle.ACCENT) {
      return this.state.keyAccent();
    }
    const down: boolean = this.tinted();
    if (this.lockedKey(model)) {
      return this.state.keyAccent();
    }
    if (model.kind === KeyKind.SHIFT && this.shiftShown() === ShiftMode.ONCE) {
      return $r('app.color.key_shift_on');
    }
    if (model.style === KeyStyle.FUNCTION) {
      return down ? $r('app.color.key_function_pressed') : $r('app.color.key_function');
    }
    // Wie bei iOS verdeckt die Blase eine gedrückte Buchstabentaste; sie selbst ändert die Farbe nicht.
    if (down && !this.bubbleCoversKey(model)) {
      return $r('app.color.key_letter_pressed');
    }
    return $r('app.color.key_letter');
  }

  /** Für diese Taste zeichnet die Tastenvorschau die Blase (sie deckt die Taste ab; die schwebende Blase von Gboard nicht). */
  private bubbleCoversKey(model: KeyModel): boolean {
    return this.state.keyPreview && model.kind === KeyKind.CHAR && model.label.length <= 2 && !this.anim().floating;
  }

  private anim(): KeyAnimSpec {
    return keyAnimSpecOf(this.state.keyAnimation);
  }

  /** Färbt die gedrückte Taste ihre Fläche um? Bei der Welle von Gboard nicht, dort zeigt die Welle den Druck. */
  private tinted(): boolean {
    return this.placed.model.pressed && !this.anim().ripple;
  }

  /** Dauer der Überblendung der Fläche: beim Aufsetzen und beim Loslassen verschieden (iOS: beide 0). */
  private fadeMs(): number {
    const spec: KeyAnimSpec = this.anim();
    return this.placed.model.pressed ? spec.pressMs : spec.releaseMs;
  }

  private rippleVisible(): boolean {
    return this.anim().ripple && this.placed.model.pressed;
  }

  /** Durchmesser der Welle: Sie reicht von der Berührungsstelle bis in die am weitesten entfernte Ecke der Taste. */
  private rippleSize(): number {
    const model: KeyModel = this.placed.model;
    const dx: number = Math.max(model.pressX, this.placed.w - model.pressX);
    const dy: number = Math.max(model.pressY, this.placed.h - model.pressY);
    return 2 * Math.sqrt(dx * dx + dy * dy);
  }

  private rippleColor(): ResourceColor {
    const model: KeyModel = this.placed.model;
    if (model.style === KeyStyle.ACCENT) {
      return Color.White;
    }
    return model.style === KeyStyle.FUNCTION ? $r('app.color.key_function_pressed') : $r('app.color.key_letter_pressed');
  }

  private rippleAlpha(): number {
    return this.placed.model.style === KeyStyle.ACCENT ? RIPPLE_ACCENT_ALPHA : 1;
  }

  /** Die Welle wächst beim Erscheinen von klein auf voll und blendet beim Verschwinden aus (ohne weiter zu wachsen oder zu schrumpfen). */
  private rippleEffect(): TransitionEffect {
    const spec: KeyAnimSpec = this.anim();
    const appear: TransitionEffect = TransitionEffect.scale({ x: RIPPLE_START_SCALE, y: RIPPLE_START_SCALE })
      .animation({ duration: spec.rippleGrowMs, curve: Curve.LinearOutSlowIn })
      .combine(TransitionEffect.OPACITY.animation({ duration: spec.pressMs, curve: Curve.Linear }));
    const disappear: TransitionEffect = TransitionEffect.OPACITY.animation({ duration: spec.releaseMs, curve: Curve.EaseOut });
    return TransitionEffect.asymmetric(appear, disappear);
  }
}
