import { ClipOfferMode } from '../clip/ClipOffer';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { PlacedKey, PlacedRow } from '../layout/Board';
import { BlurKind, glassSpecOf, GlassSpec, OneHand } from '../look/Appearance';
import { EditPanel } from '../ui/EditPanel';
import { ClipboardPanel } from '../ui/ClipboardPanel';
import { EmojiPanel } from '../ui/EmojiPanel';
import { EmojiSearchBar } from '../ui/EmojiSearchBar';
import { KeyCap } from '../ui/KeyCap';
import { OneHandStrip } from '../ui/OneHandStrip';
import { PopupLayer, PreviewLayer } from '../ui/Overlays';
import { QuickSettings } from '../ui/QuickSettings';
import { SuggestionBar } from '../ui/SuggestionBar';
import { SwipeLayer } from '../ui/SwipeLayer';
import { blurStyleOf, colorModeOf } from '../ui/ThemeBridge';
import { TouchLayer } from '../ui/TouchLayer';

/**
 * Oberfläche der Tastatur (wird vom Panel geladen). Aufbau von oben nach unten: Vorschlagsleiste,
 * Tastenfläche mit einer einzigen Berührungsebene (oder die Bearbeitungsfläche, der Verlauf der Zwischenablage
 * beziehungsweise die Emoji-Fläche, solange sie offen sind; während der Emoji-Suche steht die Suchleiste statt der
 * Vorschlagsleiste über den Tasten); darüber die Wisch-Spur, Vorschau, Alternativenleiste und
 * Schnelleinstellungen. Die Fläche ist eckig (Teil 23: gerundete obere Ecken ließen Dreiecke in der Farbe des Systemfensters
 * stehen), standardmäßig voll deckend (Glas „Aus“) und ohne Randlinie. Ihre Farbe ist die, in der das System das
 * Tastaturfenster und die Leiste darunter selbst füllt, damit alles eine Fläche ist. Bei offenem Verlauf liegen die Ebenen für Spur, Vorschau und Alternativen nicht darüber: Der
 * Einfügen-Knopf des Systems gilt sonst als verdeckt, und das System gibt die Zwischenablage nicht frei.
 *
 * Teil 19: Ein WithTheme-Baustein um das Ganze hält die Tastatur auf Wunsch fest im hellen oder dunklen Modus. Der
 * Hintergrund besteht aus zwei Schichten, einem Weichzeichner und einer Farbschicht mit einstellbarer Deckkraft
 * (Glas-Stärke). Im Einhandmodus steht die schmale Tastenfläche links oder rechts neben einer Leiste mit zwei Knöpfen.
 */
@Entry
@ComponentV2
struct KeyboardPage {
  private readonly rt: KeyboardRuntime = KeyboardRuntime.get();
  @Local state: KeyboardState = KeyboardRuntime.get().state;

  @Computed
  get allKeys(): PlacedKey[] {
    const out: PlacedKey[] = [];
    const rows: PlacedRow[] = this.state.board.rows;
    for (let r = 0; r < rows.length; r++) {
      for (let k = 0; k < rows[r].keys.length; k++) {
        out.push(rows[r].keys[k]);
      }
    }
    return out;
  }

  build() {
    WithTheme({ colorMode: colorModeOf(this.state.themeMode) }) {
      Stack({ alignContent: Alignment.TopStart }) {
        this.Glass()

        Column() {
          if (this.state.emojiSearching) {
            EmojiSearchBar({ state: this.state, actions: this.rt.actions })
          } else {
            SuggestionBar({ state: this.state, actions: this.rt.actions })
          }
          if (this.state.editOpen) {
            EditPanel({ state: this.state, actions: this.rt.actions })
          } else if (this.state.clipboardOpen) {
            ClipboardPanel({ state: this.state, actions: this.rt.actions })
          } else if (this.state.emojiOpen) {
            EmojiPanel({ state: this.state, actions: this.rt.actions })
          } else {
            this.BoardView()
          }
        }
        .width('100%')
        .height('100%')

        // Auch solange die Leiste den Einfügen-Knopf des Systems zeigt, liegt nichts über der Tastatur (Teil 29); er
        // verschwindet beim ersten Aufsetzen eines Fingers, und die Ebenen sind zur ersten Tastenvorschau wieder da.
        if (!this.state.clipboardOpen && this.state.clipOfferMode !== ClipOfferMode.BUTTON) {
          SwipeLayer({ state: this.state, originY: this.boardTop() })
          PreviewLayer({ state: this.state, originY: this.boardTop() })
          PopupLayer({ state: this.state, originY: this.boardTop() })
          TouchLayer({ state: this.state, originY: this.boardTop() })
        }

        if (this.state.quickSettingsOpen) {
          QuickSettings({ state: this.state, actions: this.rt.actions, look: this.rt.look })
        }
      }
      .width('100%')
      .height('100%')
      // Eckig und ohne Randlinie: Das System füllt das Fenster der Tastatur und die Leiste darunter selbst, und eine
      // gerundete Fläche ließe dort Dreiecke in dessen Farbe in den oberen Ecken stehen.
      .clip(true)
    }
  }

  /**
   * Hintergrund in zwei Schichten: unten der Weichzeichner (fehlt bei „Aus“), darüber die Farbschicht mit der Deckkraft der
   * Glas-Stärke. Bei „Dezent“ sieht das so aus wie vor Teil 19. Im immersiven Modus des Systems fehlt die Farbschicht,
   * außer bei „Aus“: Dort bleibt die Fläche deckend.
   */
  @Builder
  Glass() {
    if (this.spec().blur !== BlurKind.NONE) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundBlurStyle(blurStyleOf(this.spec().blur), { colorMode: colorModeOf(this.state.themeMode) })
        .hitTestBehavior(HitTestMode.None)
    }
    if (!this.state.immersive || this.spec().blur === BlurKind.NONE) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.panel_base'))
        .opacity(this.spec().tintAlpha)
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  BoardView() {
    if (this.state.metrics.oneHand === OneHand.LEFT) {
      Row() {
        this.BoardStack(this.state.metrics.boardLeft, 0)
        OneHandStrip({ state: this.state, look: this.rt.look })
      }
      .width(this.state.metrics.widthVp)
      .height(this.state.board.height)
      .margin({ top: this.state.metrics.topPad })
    } else if (this.state.metrics.oneHand === OneHand.RIGHT) {
      Row() {
        OneHandStrip({ state: this.state, look: this.rt.look })
        this.BoardStack(0, 0)
      }
      .width(this.state.metrics.widthVp)
      .height(this.state.board.height)
      .margin({ top: this.state.metrics.topPad })
    } else {
      this.BoardStack(0, this.state.metrics.topPad)
    }
  }

  /**
   * Die Tasten mit der Berührungsebene; „left“ ist der Abstand zum linken Rand der Reihe (Einhandmodus links), „top“
   * der Abstand nach oben (in der Reihe des Einhandmodus trägt die Reihe selbst den Abstand).
   */
  @Builder
  BoardStack(left: number, top: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      ForEach(this.allKeys, (key: PlacedKey) => {
        KeyCap({ placed: key, state: this.state })
      }, (key: PlacedKey): string => `${this.state.boardRevision}|${key.model.id}`)

      Column()
        .width(this.state.board.width)
        .height(this.state.board.height)
        .backgroundColor(Color.Transparent)
        // Die Berührungsfläche reicht über die Tastenfläche hinaus bis an Leiste, Rand und unteren Rand des Panels: Wer die
        // obere Kante der obersten Reihe oder den äußersten Rand trifft, tippt trotzdem die nächste Taste.
        .responseRegion({
          x: -this.extendLeft(),
          y: -this.state.metrics.topPad,
          width: this.state.board.width + this.extendLeft() + this.extendRight(),
          height: this.state.board.height + this.state.metrics.topPad + this.state.metrics.bottomPad
        })
        .onTouch((event: TouchEvent): void => {
          this.rt.router.onTouchEvent(event);
        })
    }
    .width(this.state.board.width)
    .height(this.state.board.height)
    .margin({ left: left, top: top })
  }

  private spec(): GlassSpec {
    return glassSpecOf(this.state.glass);
  }

  /** Rand links neben der Tastenfläche, der mit auf die erste Taste der Reihe zählt (im Einhandmodus rechts: keiner). */
  private extendLeft(): number {
    return this.state.metrics.oneHand === OneHand.RIGHT ? 0 : this.state.metrics.boardLeft;
  }

  /** Rand rechts neben der Tastenfläche (im Einhandmodus links: keiner, dort folgen die Knöpfe). */
  private extendRight(): number {
    if (this.state.metrics.oneHand === OneHand.LEFT) {
      return 0;
    }
    const m = this.state.metrics;
    return Math.max(0, m.widthVp - m.boardLeft - m.boardWidth);
  }

  private boardTop(): number {
    return this.state.metrics.barHeight + this.state.metrics.topPad;
  }
}
