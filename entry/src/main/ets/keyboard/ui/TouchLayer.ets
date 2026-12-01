import { KeyboardState } from '../KeyboardState';
import { SwipeInfo } from '../swipe/SwipeResult';
import { KeyTag, TouchDot } from '../touch/TouchView';

const NO_TAGS: KeyTag[] = [];
const NO_DOTS: TouchDot[] = [];
const DOT_SIZE: number = 6;
const NEWEST_DOT_SIZE: number = 10;
/** Höhe der Zeile mit Wörtern und Tasten; sie liegt am unteren Rand der Vorschlagsleiste. */
const REPORT_HEIGHT: number = 14;
/** Abstand zwischen der Zeile des Tippmodells und der des letzten Wischens. */
const REPORT_GAP: number = 2;

/**
 * Overlay des Tippmodells (Entwickleranzeige): Die Punkte zeigen, wohin im aktuellen Wort getippt wurde (der
 * letzte größer), und die drei wahrscheinlichsten Tasten des letzten Tippens tragen einen Rahmen und ihren
 * Prozentwert. Eine Zeile am unteren Rand der Vorschlagsleiste nennt die wahrscheinlichsten Wörter und die
 * wahrscheinlichsten Tasten unter Einbezug des Sprachmodells. Mit eingeschalteter Entwickleranzeige steht darüber
 * eine zweite Zeile zum letzten Wischen: links die besten Wörter mit ihren Anteilen, rechts die Zeiten für
 * Auswertung und Wortsuche, Start- und Endtaste, Länge, Dauer und die Tasten entlang des Pfads. Die Ebene reagiert nicht auf Berührung (HitTestMode.None). Wie bei Vorschau und Alternativenleiste
 * liest sie ihren Zustand direkt aus „state“, damit sie sich aktualisiert. „originY“ ist der obere Rand der Tastenfläche.
 *
 * ForEach baut einen Eintrag mit gleichem Schlüssel nicht neu. Deshalb stehen Prozentwert und Position der Punkte
 * im Schlüssel; sonst bliebe die Anzeige beim nächsten Tippen auf dieselbe Taste stehen.
 */
@ComponentV2
export struct TouchLayer {
  @Require @Param state: KeyboardState;
  @Require @Param originY: number;

  build() {
    Stack() {
      ForEach(this.state.touchView?.tags ?? NO_TAGS, (tag: KeyTag) => {
        Column() {
          Text(tag.percent)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.font_primary'))
            .hitTestBehavior(HitTestMode.None)
        }
        .width(tag.w)
        .height(tag.h)
        .justifyContent(FlexAlign.End)
        .padding({ bottom: 2 })
        .borderRadius(this.state.metrics.cornerRadius)
        .borderWidth(tag.rank === 0 ? 2 : 1)
        .borderColor(tag.rank === 0 ? $r('sys.color.brand') : $r('sys.color.font_secondary'))
        .position({ x: this.state.metrics.boardLeft + tag.x, y: this.originY + tag.y })
        .hitTestBehavior(HitTestMode.None)
      }, (tag: KeyTag): string => `${tag.id}:${tag.percent}`)

      if (this.state.touchReport !== undefined) {
        Row({ space: 6 }) {
          Text($r('app.string.touch_label_words'))
            .fontSize(10)
            .fontColor($r('sys.color.font_secondary'))
            .hitTestBehavior(HitTestMode.None)
          Text(this.state.touchReport?.words ?? '')
            .fontSize(10)
            .fontColor($r('sys.color.font_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(3)
            .hitTestBehavior(HitTestMode.None)
          if ((this.state.touchReport?.letters ?? '').length > 0) {
            Text($r('app.string.touch_label_key'))
              .fontSize(10)
              .fontColor($r('sys.color.font_secondary'))
              .hitTestBehavior(HitTestMode.None)
            Text(this.state.touchReport?.letters ?? '')
              .fontSize(10)
              .fontColor($r('sys.color.font_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(2)
              .hitTestBehavior(HitTestMode.None)
          }
        }
        .width(this.state.metrics.boardWidth)
        .height(REPORT_HEIGHT)
        .padding({ left: 6, right: 6 })
        .borderRadius(4)
        .backgroundColor($r('app.color.popup_bg'))
        .position({ x: this.state.metrics.boardLeft, y: this.state.metrics.barHeight - REPORT_HEIGHT })
        .hitTestBehavior(HitTestMode.None)
      }

      if (this.state.devMode && this.state.swipeInfo !== undefined) {
        Row({ space: 6 }) {
          Text($r('app.string.swipe_label'))
            .fontSize(10)
            .fontColor($r('sys.color.font_secondary'))
            .hitTestBehavior(HitTestMode.None)
          Text(this.swipeWords())
            .fontSize(10)
            .fontColor($r('sys.color.font_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(3)
            .hitTestBehavior(HitTestMode.None)
          Text(this.swipeDetail())
            .fontSize(10)
            .fontColor($r('sys.color.font_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(2)
            .hitTestBehavior(HitTestMode.None)
        }
        .width(this.state.metrics.boardWidth)
        .height(REPORT_HEIGHT)
        .padding({ left: 6, right: 6 })
        .borderRadius(4)
        .backgroundColor($r('app.color.popup_bg'))
        .position({
          x: this.state.metrics.boardLeft,
          y: this.state.metrics.barHeight - REPORT_HEIGHT -
            (this.state.touchReport !== undefined ? REPORT_HEIGHT + REPORT_GAP : 0)
        })
        .hitTestBehavior(HitTestMode.None)
      }

      ForEach(this.state.touchView?.dots ?? NO_DOTS, (dot: TouchDot) => {
        Column()
          .width(dot.newest ? NEWEST_DOT_SIZE : DOT_SIZE)
          .height(dot.newest ? NEWEST_DOT_SIZE : DOT_SIZE)
          .borderRadius(dot.newest ? NEWEST_DOT_SIZE / 2 : DOT_SIZE / 2)
          .backgroundColor(dot.newest ? $r('sys.color.brand') : $r('sys.color.font_secondary'))
          .borderWidth(dot.newest ? 1.5 : 0)
          .borderColor($r('app.color.preview_bg'))
          .position({
            x: this.state.metrics.boardLeft + dot.x - (dot.newest ? NEWEST_DOT_SIZE : DOT_SIZE) / 2,
            y: this.originY + dot.y - (dot.newest ? NEWEST_DOT_SIZE : DOT_SIZE) / 2
          })
          .hitTestBehavior(HitTestMode.None)
      }, (dot: TouchDot, index: number): string => `${index}:${dot.newest ? 'n' : 'o'}:${Math.round(dot.x)}:${Math.round(dot.y)}`)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }

  /** Die besten Wörter des letzten Wischens, „heute 62 %  ·  heut 20 %“, und falls nichts eingefügt wurde der Grund. */
  private swipeWords(): string {
    const info: SwipeInfo | undefined = this.state.swipeInfo;
    if (info === undefined) {
      return '';
    }
    return info.note.length > 0 ? `${info.words}  \u00B7  ${info.note}` : info.words;
  }

  /**
   * Zeiten und Pfad des letzten Wischens: „0,4 + 3,1 = 3,9 ms  ·  h → e  ·  312 vp  ·  540 ms  ·  h g t r e“ (Auswertung
   * + Suche = gesamte Zeit bis das Wort an das Eingabefeld übergeben ist, einschließlich Einfügen).
   */
  private swipeDetail(): string {
    const info: SwipeInfo | undefined = this.state.swipeInfo;
    if (info === undefined) {
      return '';
    }
    return `${this.ms(info.finishMs)} + ${this.ms(info.searchMs)} = ${this.ms(info.totalMs)} ms  \u00B7  ` +
      `${info.start} \u2192 ${info.end}  \u00B7  ${Math.round(info.lengthVp)} vp  \u00B7  ` +
      `${Math.round(info.durationMs)} ms  \u00B7  ${info.keys}`;
  }

  /** Millisekunden mit Komma, zwei Nachkommastellen unter 10 ms, sonst eine. */
  private ms(value: number): string {
    return value.toFixed(value < 10 ? 2 : 1).replace('.', ',');
  }
}
