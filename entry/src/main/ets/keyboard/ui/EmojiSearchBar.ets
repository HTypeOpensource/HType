import { EmojiCell, EmojiStatus } from '../emoji/EmojiCatalog';
import { KeyActions } from '../KeyActions';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** Anteile von Eingabe und Treffern an der Breite der Leiste. */
const QUERY_WEIGHT: number = 4;
const RESULTS_WEIGHT: number = 6;

/**
 * Die Leiste während der Emoji-Suche (sie ersetzt die Vorschlagsleiste): links der Pfeil zurück zur Emoji-Fläche, dann
 * die Eingabe, die über die Tasten darunter getippt wird, und die Treffer als waagerechte Reihe. Ein Tippen auf einen
 * Treffer fügt das Emoji ein; die Suche bleibt offen. Ohne Eingabe stehen hier die zuletzt benutzten Emoji. Rechts
 * blendet der Pfeil die Tastatur aus.
 */
@ComponentV2
export struct EmojiSearchBar {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  private resultWidth(): number {
    return this.state.metrics.tablet ? 48 : 40;
  }

  private resultFont(): number {
    return this.state.metrics.tablet ? 28 : 24;
  }

  /** Was anstelle der Treffer steht, wenn es keine gibt. */
  private emptyText(): Resource {
    if (this.state.emojiStatus === EmojiStatus.LOADING) {
      return $r('app.string.emoji_loading');
    }
    if (this.state.emojiStatus === EmojiStatus.FAILED) {
      return $r('app.string.emoji_failed_title');
    }
    return this.state.emojiQuery.trim().length === 0 ? $r('app.string.emoji_search_prompt') :
      $r('app.string.emoji_no_results');
  }

  build() {
    Row() {
      Column() {
        KeyGlyph({ glyph: GlyphKind.CHEVRON_LEFT, glyphSize: this.state.metrics.iconSize })
      }
      .width(40)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText($r('app.string.emoji_search_back'))
      .onClick((): void => {
        this.tick();
        this.actions.stopEmojiSearch();
      })

      Row({ space: 6 }) {
        KeyGlyph({
          glyph: GlyphKind.SEARCH,
          glyphSize: this.state.metrics.iconSize - 6,
          tint: $r('sys.color.font_secondary')
        })
        if (this.state.emojiQuery.length > 0) {
          Text(this.state.emojiQuery)
            .fontSize(16)
            .fontColor($r('sys.color.font_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        } else {
          Text($r('app.string.emoji_search'))
            .fontSize(15)
            .fontColor($r('sys.color.font_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
      }
      .layoutWeight(QUERY_WEIGHT)
      .height(this.state.metrics.barHeight - 12)
      .padding({ left: 10, right: 10 })
      .backgroundColor($r('app.color.chip_bg'))
      .borderRadius((this.state.metrics.barHeight - 12) / 2)
      .margin({ left: 2, right: 6 })

      if (this.state.emojiResults.length > 0) {
        List() {
          ForEach(this.state.emojiResults, (cell: EmojiCell) => {
            ListItem() {
              Column() {
                Text(cell.text)
                  .fontSize(this.resultFont())
                  .maxLines(1)
              }
              .width(this.resultWidth())
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .accessibilityText(cell.name.length > 0 ? cell.name : cell.text)
              .onClick((): void => {
                this.tick();
                this.actions.emoji.tap(cell);
              })
            }
          }, (cell: EmojiCell): string => cell.text)
        }
        .listDirection(Axis.Horizontal)
        .layoutWeight(RESULTS_WEIGHT)
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      } else {
        Text(this.emptyText())
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
          .layoutWeight(RESULTS_WEIGHT)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .minFontSize(10)
          .maxFontSize(14)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      Column() {
        KeyGlyph({ glyph: GlyphKind.CHEVRON_DOWN, glyphSize: this.state.metrics.iconSize })
      }
      .width(42)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .onClick((): void => {
        this.actions.requestHide();
      })
    }
    .width('100%')
    .height(this.state.metrics.barHeight)
    .alignItems(VerticalAlign.Center)
  }
}
