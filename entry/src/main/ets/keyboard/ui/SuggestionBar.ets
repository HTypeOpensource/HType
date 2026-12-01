import { curves } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { ClipOfferMode } from '../clip/ClipOffer';
import { KeyActions } from '../KeyActions';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { ReplaceMode } from '../ReplaceMode';
import { ALL_LANGUAGES, isActive, languageLabelOf, languageTag } from '../lang/Languages';
import { clipNoticeText } from './ClipboardPanel';
import { GlyphKind, KeyGlyph } from './KeyGlyph';

/** So lange muss ein Vorschlagsfeld gedrückt bleiben, damit das Wort ausgeblendet wird. */
const HIDE_PRESS_MS: number = 650;
/** So lange muss das Sprachfeld gedrückt bleiben, damit die Auswahl aller Sprachen aufgeht. */
const LANGUAGE_PRESS_MS: number = 450;

/**
 * Leiste über den Tasten. Links stehen nur der Pfeil „>“ (er blendet die Werkzeugleiste ein, wie bei Gboard) und, wenn der
 * Verlauf der Zwischenablage eingeschaltet und das Feld nicht privat ist, der Knopf für dessen Fläche (Klemmbrett-Symbol).
 * In der Mitte stehen drei Vorschlagsfelder (der beste Vorschlag steht in der Mitte); bei offener Werkzeugleiste ersetzen
 * deren Knöpfe (Bearbeiten, Emoji, Tastatur wechseln, Einstellungen) die Vorschläge, bei offener Bearbeitungs-,
 * Zwischenablage- oder Emoji-Fläche stehen dort der Titel beziehungsweise die Meldung zur Zwischenablage. Während der
 * Emoji-Suche ersetzt die EmojiSearchBar diese ganze Leiste. Rechts folgen das Sprachfeld (immer da; Tippen wechselt zur
 * nächsten aktiven Sprache, bei nur einer aktiven öffnet es die Auswahl, langer Druck öffnet sie immer) und Ausblenden.
 * Die Sprachauswahl ersetzt die Vorschlagsfelder durch die vier Sprachen. Tippen auf ein Vorschlagsfeld übernimmt den
 * Vorschlag, langer Druck blendet das Wort dauerhaft aus.
 *
 * Teil 29: Wurde gerade Text kopiert, steht anstelle der Vorschläge das Angebot, ihn einzufügen (wie bei Gboard): entweder der
 * Text selbst mit Klemmbrett-Symbol (die Tastatur darf die Zwischenablage lesen) oder der Einfügen-Knopf des Systems (sie darf
 * es nicht; der Knopf gibt das Lesen beim Tippen frei). Rechts daneben schließt ein Kreuz das Angebot. Es verschwindet auch,
 * sobald getippt wird. In E-Mail-Feldern zeigen die drei Felder gemerkte Adressen und nach dem „@“ Domains; ein langer Druck
 * auf eine Adresse vergisst sie.
 */
@ComponentV2
export struct SuggestionBar {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;

  /** Langer Druck: das Wort dauerhaft ausblenden, mit kurzem Impuls als Rückmeldung. */
  private hide(slot: number): void {
    if (this.actions.hideSuggestion(slot) && this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  /** Text eines Feldes; wird beim Zeichnen direkt aus dem Zustand gelesen, damit die Leiste mitläuft. */
  private textFor(slot: number): string {
    if (slot === 0) {
      return this.state.sugLeft;
    }
    return slot === 1 ? this.state.sugMid : this.state.sugRight;
  }

  @Builder
  Cell(slot: number) {
    Column() {
      Text(this.textFor(slot))
        .fontSize(slot === 1 ? 17 : 16)
        .fontWeight(slot === 1 ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(slot === 1 ? $r('sys.color.font_primary') : $r('sys.color.font_secondary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: 8, right: 8 })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .gesture(GestureGroup(GestureMode.Exclusive,
      LongPressGesture({ repeat: false, duration: HIDE_PRESS_MS })
        .onAction((): void => {
          this.hide(slot);
        }),
      TapGesture({ count: 1 })
        .onAction((): void => {
          this.actions.applySuggestion(slot);
        })))
  }

  /** Titel der Mitte, solange eine der Flächen offen ist. */
  private barTitle(): Resource {
    if (this.state.editOpen) {
      return $r('app.string.edit_title');
    }
    return this.state.emojiOpen ? $r('app.string.emoji_title') : clipNoticeText(this.state.clipNotice);
  }

  /** Ein Knopf der Werkzeugleiste: Symbol in einer Fläche, die sich die Breite mit den anderen teilt. */
  @Builder
  ToolButton(glyph: GlyphKind, label: Resource, active: boolean, action: () => void) {
    Column() {
      KeyGlyph({
        glyph: glyph,
        glyphSize: this.state.metrics.iconSize,
        tint: active ? this.state.accent : $r('sys.color.font_primary')
      })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .accessibilityText(label)
    .onClick(action)
  }

  /**
   * Teil 63/64: Der Knopf „L“. Blau, solange Wörter durch Markieren und Überschreiben ersetzt werden; aus: wie bisher. Der Zustand wird
   * hier im Rumpf des Builders gelesen und nicht als einzelner Wert an ToolButton übergeben: Ein so übergebener Wert zieht die Anzeige
   * nicht nach (der Knopf wurde erst beim nächsten Aufklappen der Werkzeugleiste blau, Teil 63). Im Rumpf gelesen läuft er sofort mit,
   * wie die Vorschlagsfelder und die Sprachfelder dieser Leiste.
   */
  @Builder
  MarkReplaceButton() {
    Column() {
      KeyGlyph({
        glyph: GlyphKind.LETTER_L,
        glyphSize: this.state.metrics.iconSize,
        tint: this.state.replaceMode !== ReplaceMode.DIRECT ? this.state.accent : $r('sys.color.font_primary')
      })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .accessibilityText($r('app.string.replace_toggle'))
    .onClick((): void => {
      this.tick();
      this.actions.toggleMarkReplace();
    })
  }

  /** Die Werkzeugleiste: Bearbeiten, Emoji (nur wo es die Emoji-Ebene gibt), L (Markieren und überschreiben), Passwort-Tresor, Tastatur wechseln, Einstellungen. */
  @Builder
  Toolbar() {
    Row() {
      this.ToolButton(GlyphKind.TEXT_CURSOR, $r('app.string.edit_title'), false, (): void => {
        this.actions.openEdit(true);
      })
      if (this.state.emojiAllowed()) {
        this.ToolButton(GlyphKind.SMILEY, $r('app.string.emoji_title'), false, (): void => {
          this.actions.openEmoji(true);
        })
      }
      this.MarkReplaceButton()
      this.ToolButton(GlyphKind.KEY, $r('app.string.vault_open'), false, (): void => {
        this.tick();
        this.actions.openPasswordVault();
      })
      this.ToolButton(GlyphKind.GLOBE, $r('app.string.qs_switch_keyboard'), false, (): void => {
        this.state.toolbarOpen = false;
        this.actions.showKeyboardPicker();
      })
      this.ToolButton(GlyphKind.SLIDERS, $r('app.string.qs_title'), false, (): void => {
        this.actions.openQuickSettings(true);
      })
    }
    .layoutWeight(1)
    .height('100%')
  }

  private tick(): void {
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  /** Kreuz rechts neben dem Angebot: Es verschwindet, die Vorschläge kommen zurück. */
  @Builder
  OfferClose() {
    Column() {
      KeyGlyph({
        glyph: GlyphKind.CLOSE,
        glyphSize: this.state.metrics.iconSize - 4,
        tint: $r('sys.color.font_secondary')
      })
    }
    .width(36)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .accessibilityText($r('app.string.clip_offer_close'))
    .onClick((): void => {
      this.actions.clipOffer.dismiss();
    })
  }

  /** Das Angebot mit dem kopierten Text: Klemmbrett-Symbol und Kurzfassung in einer runden Fläche; Tippen fügt ein. */
  @Builder
  OfferText() {
    Row() {
      Row({ space: 8 }) {
        KeyGlyph({
          glyph: GlyphKind.CLIPBOARD,
          glyphSize: this.state.metrics.iconSize - 4,
          tint: this.state.accent
        })
        Text(this.state.clipOfferText)
          .fontSize(15)
          .fontColor($r('sys.color.font_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .layoutWeight(1)
      .height(this.state.metrics.barHeight - 10)
      .padding({ left: 12, right: 12 })
      .borderRadius((this.state.metrics.barHeight - 10) / 2)
      .backgroundColor($r('app.color.chip_bg'))
      .alignItems(VerticalAlign.Center)
      .accessibilityGroup(true)
      .accessibilityText($r('app.string.clip_offer_paste', this.state.clipOfferText))
      .onClick((): void => {
        this.tick();
        this.actions.clipOffer.accept();
      })

      this.OfferClose()
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 2 })
  }

  /**
   * Das Angebot mit einem Bestätigungscode (Teil 34): Klemmbrett-Symbol, das Wort „Code“ und die Ziffern groß in einer runden
   * Fläche; Tippen fügt nur den Code ein. Die Ziffern stehen mit etwas Abstand, damit man sie gegen die SMS prüfen kann.
   */
  @Builder
  OfferCode() {
    Row() {
      Row({ space: 8 }) {
        KeyGlyph({
          glyph: GlyphKind.CLIPBOARD,
          glyphSize: this.state.metrics.iconSize - 4,
          tint: this.state.accent
        })
        Text($r('app.string.clip_offer_code'))
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .maxLines(1)
        Text(this.state.clipOfferText)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .letterSpacing(1.5)
          .fontColor($r('sys.color.font_primary'))
          .maxLines(1)
          .layoutWeight(1)
      }
      .layoutWeight(1)
      .height(this.state.metrics.barHeight - 10)
      .padding({ left: 12, right: 12 })
      .borderRadius((this.state.metrics.barHeight - 10) / 2)
      .backgroundColor($r('app.color.chip_bg'))
      .alignItems(VerticalAlign.Center)
      .accessibilityGroup(true)
      .accessibilityText($r('app.string.clip_offer_code_insert', this.state.clipOfferText))
      .onClick((): void => {
        this.tick();
        this.actions.clipOffer.accept();
      })

      this.OfferClose()
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 2 })
  }

  /**
   * Das Angebot ohne Leserecht: der Einfügen-Knopf des Systems. Er muss deutlich lesbar sein und darf von nichts verdeckt
   * werden (auch nicht von durchsichtigen Ebenen); deshalb fehlen die Ebenen für Vorschau und Spur, solange er steht (siehe
   * KeyboardPage). Gibt das System das Lesen nicht frei, meldet die Leiste es kurz; nichts stürzt ab.
   */
  @Builder
  OfferButton() {
    Row() {
      PasteButton({ icon: PasteIconStyle.LINES, text: PasteDescription.PASTE, buttonType: ButtonType.Capsule })
        .backgroundColor(this.state.accent)
        .fontColor($r('sys.color.font_on_primary'))
        .iconColor($r('sys.color.font_on_primary'))
        .fontSize(14)
        .padding({ left: 12, right: 14, top: 6, bottom: 6 })
        .onClick((event: ClickEvent, result: PasteButtonOnClickResult, error?: BusinessError<void>): void => {
          this.tick();
          if (result !== PasteButtonOnClickResult.SUCCESS) {
            Log.warn('Zwischenablage', `Freigabe verweigert (Code ${error === undefined ? 0 : error.code})`);
          }
          this.actions.clipOffer.buttonTapped(result === PasteButtonOnClickResult.SUCCESS);
        })
      Blank()
      this.OfferClose()
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 4 })
  }

  /** Langer Druck auf das Sprachfeld: die Auswahl aller Sprachen, mit kurzem Impuls als Rückmeldung. */
  private openChooser(): void {
    this.actions.toggleLanguageChooser();
    if (this.state.haptics) {
      KeyboardRuntime.get().haptics.tick();
    }
  }

  /** Ein Feld der Sprachauswahl: Kurzzeichen der Sprache, die gerade geschriebene ist hervorgehoben. */
  @Builder
  LanguageChip(language: string) {
    Column() {
      Text(languageTag(language))
        .fontSize(14)
        .fontWeight(language === this.state.language ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(language === this.state.language ? this.state.accent
          : (isActive(this.state.activeLanguages, language) ? $r('sys.color.font_primary') : $r('sys.color.font_tertiary')))
        .maxLines(1)
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(language === this.state.language ? $r('app.color.chip_bg') : Color.Transparent)
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .accessibilityText(languageLabelOf(language))
    .onClick((): void => {
      this.actions.chooseLanguage(language);
    })
  }

  /** Die Sprachauswahl: alle vier Sprachen nebeneinander, anstelle der Vorschlagsfelder. */
  @Builder
  LanguageChooser() {
    Row() {
      ForEach(ALL_LANGUAGES, (language: string) => {
        this.LanguageChip(language)
      }, (language: string): string => language)
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Row() {
      Column() {
        // Der Pfeil dreht sich in einer eigenen Fläche mit Federkurve: „>“ zu, „<“ auf.
        Stack() {
          KeyGlyph({ glyph: GlyphKind.CHEVRON_RIGHT, glyphSize: this.state.metrics.iconSize })
        }
        .rotate({ angle: this.state.toolbarOpen ? 180 : 0 })
        .animation({ duration: 280, curve: curves.springMotion(0.32, 0.86) })
      }
      .width(42)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText(this.state.toolbarOpen ? $r('app.string.toolbar_close') : $r('app.string.toolbar_open'))
      .onClick((): void => {
        this.actions.toggleToolbar();
      })

      if (this.state.clipboardAllowed()) {
        Column() {
          KeyGlyph({
            glyph: GlyphKind.CLIPBOARD,
            glyphSize: this.state.metrics.iconSize,
            tint: this.state.clipboardOpen ? this.state.accent : $r('sys.color.font_primary')
          })
        }
        .width(38)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .accessibilityText($r('app.string.clip_title'))
        .onClick((): void => {
          this.actions.openClipboard(!this.state.clipboardOpen);
        })
      }

      if (this.state.editOpen || this.state.clipboardOpen || this.state.emojiOpen) {
        Text(this.barTitle())
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_secondary'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .minFontSize(10)
          .maxFontSize(16)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 4, right: 4 })
      } else if (this.state.languageOpen) {
        this.LanguageChooser()
      } else if (this.state.toolbarOpen) {
        this.Toolbar()
      } else if (this.state.clipOfferMode === ClipOfferMode.TEXT) {
        this.OfferText()
      } else if (this.state.clipOfferMode === ClipOfferMode.CODE) {
        this.OfferCode()
      } else if (this.state.clipOfferMode === ClipOfferMode.BUTTON) {
        this.OfferButton()
      } else if (this.state.clipOfferMode === ClipOfferMode.FAILED) {
        Text($r('app.string.clip_notice_read_failed'))
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .minFontSize(10)
          .maxFontSize(14)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 4, right: 4 })
      } else {
        Row() {
          this.Cell(0)
          Divider().vertical(true).height(18).strokeWidth(0.5).color($r('app.color.bar_divider'))
          this.Cell(1)
          Divider().vertical(true).height(18).strokeWidth(0.5).color($r('app.color.bar_divider'))
          this.Cell(2)
        }
        .layoutWeight(1)
        .height('100%')
        .alignItems(VerticalAlign.Center)
      }

      // Das Sprachfeld ist immer da, auch wenn nur eine Sprache aktiv ist (dann öffnet ein Tippen die Auswahl aller Sprachen,
      // statt ins Leere zu laufen). Die Fläche zum Tippen ist so hoch wie die Leiste, das Feld darin bleibt klein.
      Column() {
        Text(languageTag(this.state.language))
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.state.languageOpen ? this.state.accent : $r('sys.color.font_secondary'))
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(12)
          .backgroundColor($r('app.color.chip_bg'))
      }
      .width(46)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText(this.state.languageOpen ? $r('app.string.lang_chooser_close') : $r('app.string.lang_field_label'))
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture({ repeat: false, duration: LANGUAGE_PRESS_MS })
          .onAction((): void => {
            this.openChooser();
          }),
        TapGesture({ count: 1 })
          .onAction((): void => {
            this.actions.tapLanguageField();
          })))

      Column() {
        KeyGlyph({ glyph: GlyphKind.CHEVRON_DOWN, glyphSize: this.state.metrics.iconSize })
      }
      .width(42)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .accessibilityText($r('app.string.bar_hide'))
      .onClick((): void => {
        this.actions.requestHide();
      })
    }
    .width('100%')
    .height(this.state.metrics.barHeight)
  }
}
