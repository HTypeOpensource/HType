import { KeyboardState, PreviewInfo } from '../KeyboardState';
import { KeyAnimSpec, keyAnimSpecOf } from '../look/Appearance';

const NO_OPTIONS: string[] = [];

/**
 * Vorschau und Alternativenleiste liegen über der ganzen Tastatur und reagieren nicht auf Berührung
 * (HitTestMode.None); die Berührung gehört der Tastenfläche. „originY“ ist der obere Rand der Tastenfläche.
 *
 * Wichtig für die Aktualisierung: Die Elemente sind immer vorhanden und lesen ihren Zustand direkt aus
 * „state“ (nicht über einen @Builder-Parameter). Ein Zustand, der einem @Builder als Wert übergeben wird,
 * aktualisiert die Oberfläche nicht; deshalb blieb die Vorschau vorher unsichtbar. Ohne Inhalt sind die
 * Elemente nur ausgeblendet.
 */
/** Leere Vorschau für die Zeit vor der ersten Berührung (die Blase ist dann unsichtbar). */
const NO_PREVIEW: PreviewInfo = new PreviewInfo('', 0, 0, 0, 0, 0, 0, 0, 0);

/** Abstand zwischen der schwebenden Blase (Gboard) und der Taste. */
const FLOAT_GAP: number = 6;

/**
 * Tastenvorschau, je nach Tastenanimation (Teil 25).
 * - iOS (Voreinstellung): Beim Aufsetzen erscheint sofort eine Blase mit dem vergrößerten Buchstaben über der Taste. Sie reicht
 *   in die Taste hinein (der Buchstabe steht mittig über dem Teil oberhalb der Taste), und die Taste wird in der Farbe der Blase
 *   darübergelegt, so wirken beide wie eine Fläche. Die Blase erscheint beim Aufsetzen sofort, bleibt mindestens 70 ms stehen
 *   und blendet nach dem Loslassen in 60 ms aus (Teil 29; vorher war sie im selben Bild weg).
 * - Sanft: dieselbe Blase, die beim Erscheinen von 90 % auf 100 % wächst und beim Verschwinden in 120 ms ausblendet.
 * - Gboard: Die Blase schwebt als eigene Fläche über der Taste (ohne Hals) und deckt sie nicht ab. Sie wächst in 50 ms von
 *   80 % auf 100 % (erst schnell, dann langsamer), bleibt nach dem Loslassen 70 ms stehen und schrumpft und verblasst in 60 ms.
 * Die Mindestdauer (holdMs ab dem Aufsetzen) hält der TouchRouter ein: Er nimmt „preview“ erst zurück, wenn sie um ist
 * (das Verweilen dieser Ebene zählt mit), und nur für die Taste des Fingers, der losgelassen hat (beim Tippen mit zwei
 * Daumen bleibt die Blase des nächsten Fingers stehen).
 * Die Größenänderung geht vom oberen Rand der Taste in der Mitte aus. Die Maße der letzten Vorschau bleiben stehen
 * (previewLast); sichtbar ist die Blase nur, solange preview gesetzt ist.
 *
 * Wichtig für die Berührung: HitTestMode.None gilt nur für das Element selbst, nicht für seine Kinder (laut Dokumentation
 * „antworten Kinder und Geschwister weiterhin“). Ein Kind im Standardmodus blockiert die Tastenfläche darunter, und die
 * Blase bleibt auch unsichtbar (Deckkraft 0) an der Stelle der letzten Taste stehen. Deshalb hat jedes Element dieser Ebene,
 * auch der Text in der Blase, selbst HitTestMode.None; sonst ging das Tippen auf die Taste über der zuletzt getippten
 * verloren („l“, dann „o“).
 */
@ComponentV2
export struct PreviewLayer {
  @Require @Param state: KeyboardState;
  @Require @Param originY: number;

  private info(): PreviewInfo {
    return this.state.previewLast ?? NO_PREVIEW;
  }

  private shown(): boolean {
    return this.state.preview !== undefined;
  }

  private spec(): KeyAnimSpec {
    return keyAnimSpecOf(this.state.keyAnimation);
  }

  /** Größe der ganzen Ebene: Sichtbar ist 1, unsichtbar die Startgröße der Animation (iOS: ebenfalls 1). */
  private zoom(): number {
    return this.shown() ? 1 : this.spec().bubbleStartScale;
  }

  private fadeMs(): number {
    const spec: KeyAnimSpec = this.spec();
    return this.shown() ? spec.bubbleInMs : spec.bubbleOutMs;
  }

  /** Verweilen nach dem Loslassen, bevor die Blase ausblendet. */
  private lingerMs(): number {
    return this.shown() ? 0 : this.spec().bubbleLingerMs;
  }

  private pivotX(): number {
    return this.info().keyLeft + this.info().keyWidth / 2;
  }

  private pivotY(): number {
    return this.originY + this.info().keyTop;
  }

  private floatingHeight(): number {
    return Math.max(0, this.info().keyTop - this.info().y - FLOAT_GAP);
  }

  build() {
    Stack() {
      if (this.spec().floating) {
        this.FloatingBubble()
      } else {
        this.AttachedBubble()
      }
    }
    .width('100%')
    .height('100%')
    .opacity(this.shown() ? 1 : 0)
    .scale({ x: this.zoom(), y: this.zoom(), centerX: this.pivotX(), centerY: this.pivotY() })
    .animation({
      duration: this.fadeMs(),
      delay: this.lingerMs(),
      curve: this.shown() ? Curve.LinearOutSlowIn : Curve.FastOutLinearIn
    })
    .hitTestBehavior(HitTestMode.None)
  }

  /** Blase mit Hals, die in die Taste hineinreicht (iOS und Sanft). */
  @Builder
  AttachedBubble() {
    Column() {
      Text(this.info().text)
        .fontSize(this.state.metrics.previewSize)
        .fontColor($r('app.color.key_label'))
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .width('100%')
        .height(Math.max(0, this.info().keyTop - this.info().y))
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.info().width)
    .height(this.info().height)
    .borderRadius(this.state.metrics.cornerRadius + 4)
    .backgroundColor($r('app.color.preview_bg'))
    .shadow({ radius: 10, color: '#33000000', offsetY: 2 })
    .position({ x: this.info().x, y: this.originY + this.info().y })
    .hitTestBehavior(HitTestMode.None)

    Column()
      .width(this.info().keyWidth)
      .height(this.info().keyHeight)
      .borderRadius(this.state.metrics.cornerRadius)
      .backgroundColor($r('app.color.preview_bg'))
      .position({ x: this.info().keyLeft, y: this.originY + this.info().keyTop })
      .hitTestBehavior(HitTestMode.None)
  }

  /** Eigene Fläche über der Taste, ohne Hals (Gboard). */
  @Builder
  FloatingBubble() {
    Column() {
      Text(this.info().text)
        .fontSize(this.state.metrics.previewSize)
        .fontColor($r('app.color.key_label'))
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .width('100%')
        .height(this.floatingHeight())
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.info().width)
    .height(this.floatingHeight())
    .borderRadius(this.state.metrics.cornerRadius + 4)
    .backgroundColor($r('app.color.preview_bg'))
    .shadow({ radius: 10, color: '#33000000', offsetY: 2 })
    .position({ x: this.info().x, y: this.originY + this.info().y })
    .hitTestBehavior(HitTestMode.None)
  }
}

@ComponentV2
export struct PopupLayer {
  @Require @Param state: KeyboardState;
  @Require @Param originY: number;

  build() {
    Stack() {
      Row() {
        ForEach(this.state.popup?.options ?? NO_OPTIONS, (option: string, index: number) => {
          Text(option)
            .fontSize(this.state.metrics.labelSize + 2)
            .fontColor(index === this.state.popup?.selected ? $r('sys.color.font_on_primary') :
              $r('sys.color.font_primary'))
            .textAlign(TextAlign.Center)
            .width(this.state.popup?.cellWidth ?? 0)
            .height((this.state.popup?.height ?? 6) - 6)
            .borderRadius(this.state.metrics.cornerRadius)
            .backgroundColor(index === this.state.popup?.selected ? this.state.accent : Color.Transparent)
            .hitTestBehavior(HitTestMode.None)
        }, (option: string, index: number): string => `${index}:${option}`)
      }
      .padding(3)
      .borderRadius(this.state.metrics.cornerRadius + 4)
      .backgroundColor($r('app.color.popup_bg'))
      .shadow({ radius: 14, color: '#26000000', offsetY: 3 })
      .position({ x: (this.state.popup?.left ?? 0) - 3, y: this.originY + (this.state.popup?.top ?? 0) - 3 })
      .visibility(this.state.popup === undefined ? Visibility.Hidden : Visibility.Visible)
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }
}
