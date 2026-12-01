import { KeyboardRuntime } from '../KeyboardRuntime';
import { SettingKey } from '../KeyboardSettings';
import { KeyboardState } from '../KeyboardState';
import { LookActions } from '../look/LookActions';
import { OneHand } from '../look/Appearance';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** Größe der runden Knöpfe in vp. */
const BUTTON_SIZE: number = 40;

/**
 * Freie Fläche neben der schmalen Tastatur im Einhandmodus mit zwei Knöpfen: Der obere stellt die volle Breite wieder
 * her, der untere schiebt die Tastatur auf die andere Seite (der Pfeil zeigt dorthin). Beide geben den Tastenimpuls,
 * wenn die Rückmeldung eingeschaltet ist.
 */
@ComponentV2
export struct OneHandStrip {
  @Require @Param state: KeyboardState;
  @Require @Param look: LookActions;

  build() {
    Column({ space: 14 }) {
      this.RoundButton(GlyphKind.EXPAND, (): void => {
        this.press(SettingKey.ONE_HAND, OneHand.OFF);
      })
      this.RoundButton(this.state.oneHand === OneHand.LEFT ? GlyphKind.CHEVRON_RIGHT : GlyphKind.CHEVRON_LEFT,
        (): void => {
          this.press(SettingKey.ONE_HAND, this.state.oneHand === OneHand.LEFT ? OneHand.RIGHT : OneHand.LEFT);
        })
    }
    .width(this.state.metrics.stripWidth)
    .height(this.state.board.height)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  RoundButton(glyph: GlyphKind, action: () => void) {
    Stack() {
      KeyGlyph({ glyph: glyph, glyphSize: this.state.metrics.iconSize })
    }
    .width(BUTTON_SIZE)
    .height(BUTTON_SIZE)
    .borderRadius(BUTTON_SIZE / 2)
    .backgroundColor($r('app.color.key_function'))
    .onClick(action)
  }

  private press(key: SettingKey, value: number): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
    this.look.set(key, value);
  }
}
