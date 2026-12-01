import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { ClipItem, ClipNotice } from '../clip/ClipboardHistory';
import { ClipboardReader, ClipRead } from '../clip/ClipboardReader';
import { KeyActions } from '../KeyActions';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** So viele Zeilen der Tastenfläche teilen sich die Kopfzeile und die Einträge (die Liste scrollt darüber hinaus). */
const SLOTS: number = 4;
/** Der Einfügen-Knopf des Systems braucht Platz, damit sein Text ganz zu sehen ist (sonst gibt das System nichts frei). */
const HEADER_MIN_HEIGHT: number = 44;
const ROW_MIN_HEIGHT: number = 40;
/** Breite der Tasten „Leeren“ und „ABC“ in der Kopfzeile. */
const CLEAR_WIDTH: number = 76;
const BACK_WIDTH: number = 64;
/** Breite der beiden Symbolknöpfe (Fixieren, Löschen) eines Eintrags. */
const ACTION_WIDTH: number = 40;

/** Die Meldung der Leiste zur Zwischenablage; ohne Meldung der Titel. */
export function clipNoticeText(notice: ClipNotice): Resource {
  switch (notice) {
    case ClipNotice.EMPTY:
      return $r('app.string.clip_notice_empty');
    case ClipNotice.TOO_LONG:
      return $r('app.string.clip_notice_too_long');
    case ClipNotice.READ_FAILED:
      return $r('app.string.clip_notice_read_failed');
    case ClipNotice.PIN_LIMIT:
      return $r('app.string.clip_notice_pin_limit');
    case ClipNotice.KEPT_PINNED:
      return $r('app.string.clip_notice_kept_pinned');
    case ClipNotice.STORED:
      return $r('app.string.clip_notice_stored');
    default:
      return $r('app.string.clip_title');
  }
}

/** Ein Eintrag der Liste: links der Text (Tippen fügt ihn ein), rechts Nadel und Kreuz. */
@ComponentV2
struct ClipRow {
  @Require @Param item: ClipItem;
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;
  @Require @Param rowHeight: number;

  build() {
    Row() {
      Column() {
        Text(this.item.preview)
          .fontSize(15)
          .fontColor($r('sys.color.font_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Start)
          .width('100%')
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ left: 14, right: 6 })
      .onClick((): void => {
        this.tick();
        this.actions.clipboard.insertEntry(this.item.id);
      })

      Column() {
        KeyGlyph({
          glyph: GlyphKind.PIN,
          glyphSize: this.state.metrics.iconSize - 2,
          filled: this.item.pinned,
          tint: this.item.pinned ? this.state.accent : $r('sys.color.font_secondary')
        })
      }
      .width(ACTION_WIDTH)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText(this.item.pinned ? $r('app.string.clip_unpin') : $r('app.string.clip_pin'))
      .onClick((): void => {
        this.tick();
        this.actions.clipboard.togglePin(this.item.id);
      })

      Column() {
        KeyGlyph({
          glyph: GlyphKind.CLOSE,
          glyphSize: this.state.metrics.iconSize - 2,
          tint: $r('sys.color.font_secondary')
        })
      }
      .width(ACTION_WIDTH)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText($r('app.string.clip_delete'))
      .onClick((): void => {
        this.tick();
        this.actions.clipboard.remove(this.item.id);
      })
    }
    .width('100%')
    .height(this.rowHeight)
    .backgroundColor($r('app.color.key_letter'))
    .borderRadius(this.state.metrics.cornerRadius)
    .borderWidth(0.5)
    .borderColor($r('app.color.key_edge'))
  }

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }
}

/**
 * Die Fläche mit dem Verlauf der Zwischenablage ersetzt die Tasten, solange sie offen ist. Oben steht der
 * Einfügen-Knopf des Systems (PasteButton), daneben „Leeren“ und „ABC“ (zurück zu den Tasten); darunter die
 * Einträge, fixierte zuerst. Ein Tippen auf einen Eintrag fügt ihn ein, die Nadel fixiert ihn, das Kreuz löscht ihn.
 *
 * Der Einfügen-Knopf holt den Text der Zwischenablage in den Verlauf (Teil 29: nur dorthin, er wird nicht von selbst
 * eingefügt; ein Tippen auf den Eintrag fügt ihn ein). Das System gibt der Tastatur mit dem Tippen auf den Knopf das Recht
 * zu lesen, auch ohne Berechtigung. Hat die Tastatur die Berechtigung, füllt sich der Verlauf zusätzlich von selbst, und die
 * Leiste bietet kopierten Text direkt an (siehe SuggestionBar). Der Knopf muss deutlich lesbar sein und von nichts verdeckt
 * werden; deshalb liegen die Ebenen für Spur, Vorschau und Alternativen nicht über der Fläche, solange sie offen ist
 * (siehe KeyboardPage). Sieht das System den Knopf als verdeckt oder unleserlich an, meldet es einen Fehler, und die
 * Leiste sagt „Einfügen nicht freigegeben“.
 */
@ComponentV2
export struct ClipboardPanel {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;

  build() {
    Column({ space: this.state.metrics.rowGap }) {
      this.Header()
      if (this.state.clipList.length === 0) {
        this.EmptyHint()
      } else {
        List({ space: this.state.metrics.rowGap }) {
          ForEach(this.state.clipList, (item: ClipItem) => {
            ListItem() {
              ClipRow({ item: item, state: this.state, actions: this.actions, rowHeight: this.rowHeight() })
            }
          }, (item: ClipItem): string => `${item.id}:${item.pinned ? 1 : 0}`)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width(this.state.board.width)
    .height(this.panelHeight())
    .margin({ top: this.state.metrics.topPad })
  }

  /** Sichtbare Höhe: Wie bei den Tasten gehört die letzte Lücke nicht dazu. */
  private panelHeight(): number {
    return this.state.board.height - this.state.metrics.rowGap;
  }

  private cellHeight(): number {
    return (this.panelHeight() - (SLOTS - 1) * this.state.metrics.rowGap) / SLOTS;
  }

  private headerHeight(): number {
    return Math.max(this.cellHeight(), HEADER_MIN_HEIGHT);
  }

  private rowHeight(): number {
    return Math.max(this.cellHeight(), ROW_MIN_HEIGHT);
  }

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  @Builder
  Header() {
    Row({ space: this.state.metrics.keyGap }) {
      PasteButton({ icon: PasteIconStyle.LINES, text: PasteDescription.PASTE, buttonType: ButtonType.Capsule })
        .backgroundColor(this.state.accent)
        .fontColor($r('sys.color.font_on_primary'))
        .iconColor($r('sys.color.font_on_primary'))
        .fontSize(15)
        .padding({ left: 14, right: 16, top: 8, bottom: 8 })
        .onClick((event: ClickEvent, result: PasteButtonOnClickResult, error?: BusinessError<void>): void => {
          this.onPaste(result, error);
        })

      Blank()

      this.TextKey($r('app.string.clip_clear'), CLEAR_WIDTH, (): void => {
        this.tick();
        this.actions.clipboard.clear();
      })
      this.TextKey($r('app.string.edit_back'), BACK_WIDTH, (): void => {
        this.tick();
        this.actions.openClipboard(false);
      })
    }
    .width('100%')
    .height(this.headerHeight())
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  TextKey(label: Resource, keyWidth: number, onTap: () => void) {
    Text(label)
      .fontSize(this.state.metrics.smallLabelSize)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('sys.color.font_primary'))
      .maxLines(1)
      .textAlign(TextAlign.Center)
      .width(keyWidth)
      .height(this.headerHeight() - 6)
      .backgroundColor($r('app.color.key_function'))
      .borderRadius(this.state.metrics.cornerRadius)
      .borderWidth(0.5)
      .borderColor($r('app.color.key_edge'))
      .onClick(onTap)
  }

  @Builder
  EmptyHint() {
    Column({ space: 6 }) {
      Text($r('app.string.clip_empty_title'))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      Text(this.state.clipReadable ? $r('app.string.clip_empty_hint_auto') : $r('app.string.clip_empty_hint'))
        .fontSize(13)
        .fontColor($r('sys.color.font_secondary'))
        .textAlign(TextAlign.Center)
        .maxLines(4)
        .minFontSize(10)
        .maxFontSize(13)
        .heightAdaptivePolicy(TextHeightAdaptivePolicy.MAX_LINES_FIRST)
    }
    .layoutWeight(1)
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ left: 20, right: 20 })
  }

  /**
   * Der Einfügen-Knopf wurde getippt. Bei SUCCESS hat die Tastatur für diesen Moment das Recht, die Zwischenablage
   * zu lesen; der Text kommt in den Verlauf (und nur dorthin). Sonst meldet die Leiste den Fehler (der Code steht
   * im Protokoll, nie der Inhalt).
   */
  private onPaste(result: PasteButtonOnClickResult, error: BusinessError<void> | undefined): void {
    this.tick();
    if (result !== PasteButtonOnClickResult.SUCCESS) {
      Log.warn('Zwischenablage', `Freigabe verweigert (Code ${error === undefined ? 0 : error.code})`);
      this.actions.clipboard.readFailed();
      return;
    }
    ClipboardReader.readText().then((read: ClipRead): void => {
      if (read.ok) {
        this.actions.clipboard.captured(read.text);
      } else {
        this.actions.clipboard.readFailed();
      }
    }).catch((err: Error): void => {
      Log.fail('Zwischenablage', 'Lesen nicht abgeschlossen', err);
      this.actions.clipboard.readFailed();
    });
  }
}
