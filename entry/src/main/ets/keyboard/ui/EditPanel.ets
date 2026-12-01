import { KeyActions } from '../KeyActions';
import { CursorMove, EditAction } from '../InputEngine';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { KeyRepeater } from '../KeyRepeater';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** Die Tasten der Bearbeitungsfläche. */
enum EditKeyId {
  UP = 0,
  DOWN = 1,
  LEFT = 2,
  RIGHT = 3,
  SELECT = 4,
  ALL = 5,
  CUT = 6,
  COPY = 7,
  PASTE = 8,
  BACK = 9
}

/** Abstand zwischen Pfeilblock und Aktionstasten. */
const GROUP_GAP: number = 12;
/** Anteil der Breite für den Pfeilblock. */
const ARROW_SHARE: number = 0.46;
/** Keine Taste gedrückt. */
const NONE: number = -1;

/** Welche Cursorrichtung gehört zu einer Pfeiltaste? Ergebnis -1, wenn die Taste kein Pfeil ist. */
function moveIndex(id: EditKeyId): number {
  switch (id) {
    case EditKeyId.UP:
      return CursorMove.UP;
    case EditKeyId.DOWN:
      return CursorMove.DOWN;
    case EditKeyId.LEFT:
      return CursorMove.LEFT;
    case EditKeyId.RIGHT:
      return CursorMove.RIGHT;
    default:
      return -1;
  }
}

/**
 * Die Bearbeitungsfläche ersetzt die Tasten, solange sie offen ist: links ein Kreuz aus vier Pfeilen mit der
 * Auswahl-Taste in der Mitte, rechts Alles, Ausschneiden, Kopieren, Einfügen und die Taste zurück zu den Buchstaben.
 * Die Pfeile wirken beim Aufsetzen und wiederholen sich beim Halten; die anderen Tasten wirken beim Tippen.
 * Ausschneiden, Kopieren und Einfügen führt das Eingabefeld selbst aus, die Tastatur braucht keinen Zugriff auf
 * die Zwischenablage.
 */
@ComponentV2
export struct EditPanel {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;
  @Local pressed: number = NONE;
  private readonly repeater: KeyRepeater = new KeyRepeater();

  aboutToDisappear(): void {
    this.repeater.stop();
  }

  build() {
    Row() {
      this.Arrows()
      Row().width(GROUP_GAP).height(1)
      this.Commands()
    }
    .width(this.state.board.width)
    .height(this.panelHeight())
    .margin({ top: this.state.metrics.topPad })
    .alignItems(VerticalAlign.Top)
  }

  /** Sichtbare Höhe: Wie bei den Tasten gehört die letzte Lücke nicht dazu. */
  private panelHeight(): number {
    return this.state.board.height - this.state.metrics.rowGap;
  }

  private cellHeight(): number {
    return (this.panelHeight() - 2 * this.state.metrics.rowGap) / 3;
  }

  private arrowsWidth(): number {
    return Math.floor((this.state.board.width - GROUP_GAP) * ARROW_SHARE);
  }

  private arrowCellWidth(): number {
    return (this.arrowsWidth() - 2 * this.state.metrics.keyGap) / 3;
  }

  private commandsWidth(): number {
    return this.state.board.width - GROUP_GAP - this.arrowsWidth();
  }

  private commandCellWidth(): number {
    return (this.commandsWidth() - this.state.metrics.keyGap) / 2;
  }

  /** Kreuz: oben hoch, Mitte links – Auswahl – rechts, unten runter. */
  @Builder
  Arrows() {
    Column() {
      Row() {
        Row().width(this.arrowCellWidth()).height(1)
        this.EditKey(EditKeyId.UP, undefined, GlyphKind.CHEVRON_UP, this.arrowCellWidth(), false)
        Row().width(this.arrowCellWidth()).height(1)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      Row() {
        this.EditKey(EditKeyId.LEFT, undefined, GlyphKind.CHEVRON_LEFT, this.arrowCellWidth(), false)
        this.EditKey(EditKeyId.SELECT, $r('app.string.edit_select'), undefined, this.arrowCellWidth(),
          this.state.selectMode)
        this.EditKey(EditKeyId.RIGHT, undefined, GlyphKind.CHEVRON_RIGHT, this.arrowCellWidth(), false)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      Row() {
        Row().width(this.arrowCellWidth()).height(1)
        this.EditKey(EditKeyId.DOWN, undefined, GlyphKind.CHEVRON_DOWN, this.arrowCellWidth(), false)
        Row().width(this.arrowCellWidth()).height(1)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width(this.arrowsWidth())
    .height('100%')
    .justifyContent(FlexAlign.SpaceBetween)
  }

  @Builder
  Commands() {
    Column() {
      Row() {
        this.EditKey(EditKeyId.ALL, $r('app.string.edit_all'), undefined, this.commandCellWidth(), false)
        this.EditKey(EditKeyId.CUT, $r('app.string.edit_cut'), undefined, this.commandCellWidth(), false)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      Row() {
        this.EditKey(EditKeyId.COPY, $r('app.string.edit_copy'), undefined, this.commandCellWidth(), false)
        this.EditKey(EditKeyId.PASTE, $r('app.string.edit_paste'), undefined, this.commandCellWidth(), false)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      Row() {
        this.EditKey(EditKeyId.BACK, $r('app.string.edit_back'), undefined, this.commandsWidth(), false)
      }
      .width('100%')
    }
    .width(this.commandsWidth())
    .height('100%')
    .justifyContent(FlexAlign.SpaceBetween)
  }

  /** Eine Taste mit Beschriftung oder Symbol; „active“ färbt sie mit der Akzentfarbe (Auswahl-Modus). */
  @Builder
  EditKey(id: EditKeyId, label: Resource | undefined, glyph: GlyphKind | undefined, keyWidth: number,
    active: boolean) {
    Stack() {
      if (glyph !== undefined) {
        KeyGlyph({ glyph: glyph, glyphSize: this.state.metrics.iconSize })
      } else if (label !== undefined) {
        Text(label)
          .fontSize(this.state.metrics.smallLabelSize)
          .fontWeight(FontWeight.Medium)
          .fontColor(active ? $r('sys.color.font_on_primary') : $r('sys.color.font_primary'))
          .maxLines(1)
          .minFontSize(10)
          .maxFontSize(this.state.metrics.smallLabelSize)
          .heightAdaptivePolicy(TextHeightAdaptivePolicy.MAX_LINES_FIRST)
          .padding({ left: 4, right: 4 })
      }
    }
    .width(keyWidth)
    .height(this.cellHeight())
    .backgroundColor(this.fillOf(id, active))
    .borderRadius(this.state.metrics.cornerRadius)
    .borderWidth(0.5)
    .borderColor($r('app.color.key_edge'))
    .onTouch((event: TouchEvent): void => {
      this.onKeyTouch(id, event);
    })
    .onClick((): void => {
      this.onKeyClick(id);
    })
  }

  private fillOf(id: EditKeyId, active: boolean): ResourceColor {
    if (active) {
      return this.state.accent;
    }
    const down: boolean = this.pressed === id;
    const arrow: boolean = moveIndex(id) >= 0;
    if (arrow) {
      return down ? $r('app.color.key_letter_pressed') : $r('app.color.key_letter');
    }
    return down ? $r('app.color.key_function_pressed') : $r('app.color.key_function');
  }

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  private onKeyTouch(id: EditKeyId, event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      this.pressed = id;
      this.tick();
      const move: number = moveIndex(id);
      if (move >= 0) {
        this.arrow(move);
        this.repeater.start((): void => {
          this.arrow(move);
        });
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.repeater.stop();
      if (this.pressed === id) {
        this.pressed = NONE;
      }
    }
  }

  /** Aktionstasten wirken beim Tippen (nicht beim Aufsetzen), damit ein abgleitender Finger nichts auslöst. */
  private onKeyClick(id: EditKeyId): void {
    switch (id) {
      case EditKeyId.SELECT:
        this.actions.toggleSelectMode();
        break;
      case EditKeyId.ALL:
        this.actions.editAction(EditAction.SELECT_ALL);
        break;
      case EditKeyId.CUT:
        this.actions.editAction(EditAction.CUT);
        break;
      case EditKeyId.COPY:
        this.actions.editAction(EditAction.COPY);
        break;
      case EditKeyId.PASTE:
        this.actions.editAction(EditAction.PASTE);
        break;
      case EditKeyId.BACK:
        this.actions.openEdit(false);
        break;
      default:
        break;
    }
  }

  private arrow(move: number): void {
    switch (move) {
      case CursorMove.UP:
        this.actions.editMove(CursorMove.UP);
        break;
      case CursorMove.DOWN:
        this.actions.editMove(CursorMove.DOWN);
        break;
      case CursorMove.LEFT:
        this.actions.editMove(CursorMove.LEFT);
        break;
      default:
        this.actions.editMove(CursorMove.RIGHT);
        break;
    }
  }
}
