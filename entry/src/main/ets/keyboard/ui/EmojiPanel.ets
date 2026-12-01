import { EmojiCatalog, EmojiCell, EmojiStatus } from '../emoji/EmojiCatalog';
import { KeyActions } from '../KeyActions';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** Die Reiter: 0 zuletzt benutzt, 1 bis 9 die Kategorien in der Reihenfolge der Emoji-Datei. */
const TABS: number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
/** Abstand zwischen Reitern, Raster und unterer Reihe. */
const PANEL_GAP: number = 4;
/** Ungefähre Breite eines Emoji im Raster. */
const CELL_TARGET_PHONE: number = 42;
const CELL_TARGET_TABLET: number = 52;
const MIN_COLUMNS: number = 6;
const MAX_COLUMNS: number = 18;
const CELL_HEIGHT_MIN: number = 38;
const CELL_HEIGHT_MAX: number = 50;
/** So lange muss ein Emoji gedrückt bleiben, damit die Auswahl des Hautons erscheint. */
const LONG_PRESS_MS: number = 380;
/** Breite der Tasten „ABC“, Hautton und Löschen in der unteren Reihe. */
const BACK_WIDTH: number = 64;
const TONE_KEY_WIDTH: number = 48;
const DELETE_WIDTH: number = 56;

/** Das Symbol des Reiters. */
export function tabGlyph(tab: number): GlyphKind {
  switch (tab) {
    case 0:
      return GlyphKind.RECENT;
    case 1:
      return GlyphKind.SMILEY;
    case 2:
      return GlyphKind.PEOPLE;
    case 3:
      return GlyphKind.NATURE;
    case 4:
      return GlyphKind.FOOD;
    case 5:
      return GlyphKind.TRAVEL;
    case 6:
      return GlyphKind.ACTIVITIES;
    case 7:
      return GlyphKind.OBJECTS;
    case 8:
      return GlyphKind.SYMBOLS;
    default:
      return GlyphKind.FLAGS;
  }
}

/** Der Name des Reiters für die Sprachausgabe. */
export function tabName(tab: number): Resource {
  switch (tab) {
    case 0:
      return $r('app.string.emoji_tab_recent');
    case 1:
      return $r('app.string.emoji_tab_smileys');
    case 2:
      return $r('app.string.emoji_tab_people');
    case 3:
      return $r('app.string.emoji_tab_nature');
    case 4:
      return $r('app.string.emoji_tab_food');
    case 5:
      return $r('app.string.emoji_tab_travel');
    case 6:
      return $r('app.string.emoji_tab_activities');
    case 7:
      return $r('app.string.emoji_tab_objects');
    case 8:
      return $r('app.string.emoji_tab_symbols');
    default:
      return $r('app.string.emoji_tab_flags');
  }
}

/** Der Name des Hautons für die Sprachausgabe: 0 gelb, 1 bis 5 von hell bis dunkel. */
export function toneName(tone: number): Resource {
  switch (tone) {
    case 0:
      return $r('app.string.emoji_tone_0');
    case 1:
      return $r('app.string.emoji_tone_1');
    case 2:
      return $r('app.string.emoji_tone_2');
    case 3:
      return $r('app.string.emoji_tone_3');
    case 4:
      return $r('app.string.emoji_tone_4');
    default:
      return $r('app.string.emoji_tone_5');
  }
}

/**
 * Die Emoji-Fläche ersetzt die Tasten, solange sie offen ist. Oben die Reiter (zuletzt benutzt und neun Kategorien),
 * darin das Raster der Emoji des Reiters (scrollbar), unten „ABC“ (zurück zu den Tasten), die Suche, der Knopf für den
 * Hautton und der Rückschritt. Ein Tippen auf ein Emoji fügt es ein, die Fläche bleibt offen. Langer Druck auf ein
 * Emoji mit Hautton zeigt die Auswahl; der gewählte Ton gilt danach für alle Emoji, die Hauttöne kennen. Die
 * Emoji sind Text und werden vom Systemfont gezeichnet; es gibt keine Bilddateien.
 */
@ComponentV2
export struct EmojiPanel {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;
  /** Das Emoji, dessen Hautton-Auswahl gerade oben steht (statt der Reiter). */
  @Local toneCell: EmojiCell | undefined = undefined;
  /** Fügt die Auswahl des Hautons das Emoji zugleich ein (langer Druck) oder stellt sie nur den Ton ein (Knopf unten)? */
  @Local toneInsert: boolean = false;

  build() {
    Column({ space: PANEL_GAP }) {
      if (this.toneCell !== undefined) {
        this.ToneRow()
      } else {
        this.Tabs()
      }
      this.Content()
      this.Bottom()
    }
    .width(this.state.board.width)
    .height(this.panelHeight())
    .margin({ top: this.state.metrics.topPad })
  }

  /** Sichtbare Höhe: Wie bei den Tasten gehört die letzte Lücke nicht dazu. */
  private panelHeight(): number {
    return this.state.board.height - this.state.metrics.rowGap;
  }

  private tabHeight(): number {
    return Math.max(28, Math.min(36, Math.round(this.panelHeight() * 0.17)));
  }

  private bottomHeight(): number {
    return Math.max(30, Math.min(42, Math.round(this.panelHeight() * 0.19)));
  }

  private columns(): number {
    const target: number = this.state.metrics.tablet ? CELL_TARGET_TABLET : CELL_TARGET_PHONE;
    return Math.max(MIN_COLUMNS, Math.min(MAX_COLUMNS, Math.floor(this.state.board.width / target)));
  }

  private columnsTemplate(): string {
    let template: string = '';
    const count: number = this.columns();
    for (let i: number = 0; i < count; i++) {
      template += i === 0 ? '1fr' : ' 1fr';
    }
    return template;
  }

  private cellHeight(): number {
    const width: number = Math.floor(this.state.board.width / this.columns());
    return Math.max(CELL_HEIGHT_MIN, Math.min(CELL_HEIGHT_MAX, width));
  }

  private emojiFont(): number {
    return Math.round(Math.min(32, this.cellHeight() * 0.62));
  }

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  private toneForms(): string[] {
    const cell: EmojiCell | undefined = this.toneCell;
    return cell === undefined ? [] : EmojiCatalog.toneForms(cell);
  }

  /** Das Beispiel am Knopf des Hautons: die winkende Hand im eingestellten Ton; leer, solange die Datei fehlt. */
  private toneSampleText(): string {
    if (this.state.emojiStatus !== EmojiStatus.READY) {
      return '';
    }
    const sample: EmojiCell | undefined = this.actions.emoji.toneSample();
    return sample === undefined ? '' : sample.text;
  }

  private onTap(cell: EmojiCell): void {
    this.tick();
    this.actions.emoji.tap(cell);
  }

  /** Langer Druck: bei Emoji mit Hautton die Auswahl der Töne, sonst wie ein Tippen. */
  private onLong(cell: EmojiCell): void {
    this.tick();
    if (cell.hasTones()) {
      this.toneInsert = true;
      this.toneCell = cell;
    } else {
      this.actions.emoji.tap(cell);
    }
  }

  private openToneSample(): void {
    this.tick();
    const sample: EmojiCell | undefined = this.actions.emoji.toneSample();
    if (sample !== undefined) {
      this.toneInsert = false;
      this.toneCell = sample;
    }
  }

  private pickTone(tone: number): void {
    this.tick();
    const cell: EmojiCell | undefined = this.toneCell;
    const insert: boolean = this.toneInsert;
    this.toneCell = undefined;
    this.actions.emoji.chooseTone(tone, insert ? cell : undefined);
  }

  @Builder
  Tabs() {
    Row() {
      ForEach(TABS, (tab: number) => {
        Column() {
          KeyGlyph({
            glyph: tabGlyph(tab),
            glyphSize: Math.min(this.state.metrics.iconSize, this.tabHeight() - 10),
            tint: tab === this.state.emojiTab ? this.state.accent : $r('sys.color.font_secondary')
          })
        }
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(tab === this.state.emojiTab ? $r('app.color.chip_bg') : Color.Transparent)
        .borderRadius(this.state.metrics.cornerRadius)
        .accessibilityText(tabName(tab))
        .onClick((): void => {
          this.tick();
          this.actions.emoji.selectTab(tab);
        })
      }, (tab: number): string => `${tab}`)
    }
    .width('100%')
    .height(this.tabHeight())
  }

  /** Statt der Reiter: die sechs Fassungen des Emoji (gelb und fünf Hauttöne) und ein Kreuz zum Schließen. */
  @Builder
  ToneRow() {
    Row() {
      ForEach(this.toneForms(), (form: string, index: number) => {
        Column() {
          Text(form)
            .fontSize(Math.round(Math.min(28, this.tabHeight() * 0.72)))
            .maxLines(1)
        }
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(index === this.state.emojiTone ? $r('app.color.chip_bg') : Color.Transparent)
        .borderRadius(this.state.metrics.cornerRadius)
        .accessibilityText(toneName(index))
        .onClick((): void => {
          this.pickTone(index);
        })
      }, (form: string, index: number): string => `${index}:${form}`)

      Column() {
        KeyGlyph({
          glyph: GlyphKind.CLOSE,
          glyphSize: Math.min(this.state.metrics.iconSize, this.tabHeight() - 10),
          tint: $r('sys.color.font_secondary')
        })
      }
      .width(40)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText($r('app.string.emoji_tone_close'))
      .onClick((): void => {
        this.tick();
        this.toneCell = undefined;
      })
    }
    .width('100%')
    .height(this.tabHeight())
  }

  @Builder
  Content() {
    if (this.state.emojiTab !== 0 && this.state.emojiStatus === EmojiStatus.LOADING) {
      this.Hint($r('app.string.emoji_loading'), undefined)
    } else if (this.state.emojiTab !== 0 && this.state.emojiStatus === EmojiStatus.FAILED) {
      this.Hint($r('app.string.emoji_failed_title'), $r('app.string.emoji_failed_hint'))
    } else if (this.state.emojiCells.length === 0) {
      this.Hint($r('app.string.emoji_recent_empty_title'), $r('app.string.emoji_recent_empty_hint'))
    } else {
      this.Cells()
    }
  }

  /**
   * Das Raster. Es hängt an einer ForEach-Schleife über den gewählten Reiter: Beim Wechsel des Reiters entsteht es
   * neu und steht wieder ganz oben; bei einer Änderung des Hautons bleibt es, wo es ist.
   */
  @Builder
  Cells() {
    ForEach([this.state.emojiTab], (tab: number) => {
      Grid() {
        ForEach(this.state.emojiCells, (cell: EmojiCell) => {
          GridItem() {
            this.CellView(cell)
          }
        }, (cell: EmojiCell): string => `${tab}:${cell.text}`)
      }
      .columnsTemplate(this.columnsTemplate())
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }, (tab: number): string => `${tab}`)
  }

  @Builder
  CellView(cell: EmojiCell) {
    Column() {
      Text(cell.text)
        .fontSize(this.emojiFont())
        .maxLines(1)
    }
    .width('100%')
    .height(this.cellHeight())
    .justifyContent(FlexAlign.Center)
    .accessibilityText(cell.name.length > 0 ? cell.name : cell.text)
    .gesture(GestureGroup(GestureMode.Exclusive,
      LongPressGesture({ repeat: false, duration: LONG_PRESS_MS })
        .onAction((): void => {
          this.onLong(cell);
        }),
      TapGesture({ count: 1 })
        .onAction((): void => {
          this.onTap(cell);
        })))
  }

  @Builder
  Hint(title: Resource, note: Resource | undefined) {
    Column({ space: 6 }) {
      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .textAlign(TextAlign.Center)
      if (note !== undefined) {
        Text(note)
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .textAlign(TextAlign.Center)
          .maxLines(3)
          .minFontSize(10)
          .maxFontSize(13)
          .heightAdaptivePolicy(TextHeightAdaptivePolicy.MAX_LINES_FIRST)
      }
    }
    .layoutWeight(1)
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ left: 20, right: 20 })
  }

  @Builder
  Bottom() {
    Row({ space: this.state.metrics.keyGap }) {
      Text($r('app.string.edit_back'))
        .fontSize(this.state.metrics.smallLabelSize)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .maxLines(1)
        .textAlign(TextAlign.Center)
        .width(BACK_WIDTH)
        .height('100%')
        .backgroundColor($r('app.color.key_function'))
        .borderRadius(this.state.metrics.cornerRadius)
        .borderWidth(0.5)
        .borderColor($r('app.color.key_edge'))
        .onClick((): void => {
          this.tick();
          this.actions.openEmoji(false);
        })

      Row({ space: 8 }) {
        KeyGlyph({
          glyph: GlyphKind.SEARCH,
          glyphSize: this.state.metrics.iconSize - 2,
          tint: $r('sys.color.font_secondary')
        })
        Text($r('app.string.emoji_search'))
          .fontSize(this.state.metrics.smallLabelSize)
          .fontColor($r('sys.color.font_secondary'))
          .maxLines(1)
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.key_letter'))
      .borderRadius(this.state.metrics.cornerRadius)
      .borderWidth(0.5)
      .borderColor($r('app.color.key_edge'))
      .accessibilityText($r('app.string.emoji_search'))
      .onClick((): void => {
        this.tick();
        this.actions.startEmojiSearch();
      })

      if (this.toneSampleText().length > 0) {
        Column() {
          Text(this.toneSampleText())
            .fontSize(Math.round(Math.min(24, this.bottomHeight() * 0.6)))
            .maxLines(1)
        }
        .width(TONE_KEY_WIDTH)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.key_letter'))
        .borderRadius(this.state.metrics.cornerRadius)
        .borderWidth(0.5)
        .borderColor($r('app.color.key_edge'))
        .accessibilityText($r('app.string.emoji_tone'))
        .onClick((): void => {
          this.openToneSample();
        })
      }

      Column() {
        KeyGlyph({ glyph: GlyphKind.DELETE, glyphSize: this.state.metrics.iconSize })
      }
      .width(DELETE_WIDTH)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.key_function'))
      .borderRadius(this.state.metrics.cornerRadius)
      .borderWidth(0.5)
      .borderColor($r('app.color.key_edge'))
      .accessibilityText($r('app.string.emoji_delete'))
      .onClick((): void => {
        this.tick();
        this.actions.backspace();
      })
    }
    .width('100%')
    .height(this.bottomHeight())
  }
}
