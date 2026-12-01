import { DevSimulation, SimStatus } from '../DevSimulation';
import { KeyActions } from '../KeyActions';
import { KEY_HEIGHT_MAX, KEY_HEIGHT_MIN, KEY_HEIGHT_STEP, SettingKey } from '../KeyboardSettings';
import { KeyboardRuntime } from '../KeyboardRuntime';
import { KeyboardState } from '../KeyboardState';
import { accentHexOf, ACCENT_COUNT } from '../look/Appearance';
import { LookActions } from '../look/LookActions';
import { MetricSummary, Metrics, MetricsSnapshot } from '../Metrics';
import { AutocorrectLevel } from '../predict/AutocorrectLevel';
import {
  SCENARIO_CAREFUL, SCENARIO_SLOPPY, SCENARIO_THUMB, SIM_WORDS, SimMetric, SimReport, SimRowView
} from '../touch/TouchSimulation';
import { colorModeOf } from './ThemeBridge';

/** Ziel: 95 % der Vorschläge stehen höchstens so viele Millisekunden nach dem Tastendruck in der Leiste. */
const SUGGESTION_GOAL_MS: number = 30;
/** Ziel: 95 % der Wischgesten sind höchstens so viele Millisekunden nach dem Loslassen als Wort an das Feld übergeben. */
const SWIPE_GOAL_MS: number = 50;
/** Breite einer Zahlenspalte in der Ergebnistabelle der Simulation. */
const SIM_CELL_WIDTH: number = 60;
/** Unterschiede unter diesem Wert (Prozentpunkte) gelten in einer Zeile als gleich. */
const SIM_TIE: number = 0.05;
/** Beschriftungen der Auswahlzeilen des Erscheinungsbilds; die Reihenfolge entspricht den Stufen in Appearance.ets. */
const THEME_LABELS: Resource[] = [$r('app.string.theme_auto'), $r('app.string.theme_light'), $r('app.string.theme_dark')];
const GLASS_LABELS: Resource[] = [
  $r('app.string.level_off'), $r('app.string.glass_subtle'), $r('app.string.glass_medium'), $r('app.string.glass_strong')
];
const KEY_ANIM_LABELS: Resource[] = [$r('app.string.key_anim_ios'), $r('app.string.key_anim_soft'), $r('app.string.key_anim_gboard')];
const EDGE_LABELS: Resource[] = [$r('app.string.level_off'), $r('app.string.edge_thin'), $r('app.string.edge_strong')];
const ONE_HAND_LABELS: Resource[] = [$r('app.string.level_off'), $r('app.string.onehand_left'), $r('app.string.onehand_right')];
const HAPTIC_LABELS: Resource[] = [
  $r('app.string.level_off'), $r('app.string.haptic_light'), $r('app.string.haptic_medium'), $r('app.string.haptic_strong')
];
const SOUND_LABELS: Resource[] = [
  $r('app.string.level_off'), $r('app.string.sound_soft'), $r('app.string.sound_medium'), $r('app.string.sound_loud')
];
function accentIds(): number[] {
  const ids: number[] = [];
  for (let i = 0; i < ACCENT_COUNT; i++) {
    ids.push(i);
  }
  return ids;
}

/** Nummern der Akzentfarben für die Farbpunkte (0 ist die Farbe des Systems). */
const ACCENT_IDS: number[] = accentIds();
/** Ersatz für „noch kein Ergebnis“ (ArkTS verengt Eigenschaften in Buildern nicht zuverlässig). */
const NO_REPORT: SimReport = new SimReport([], AutocorrectLevel.NORMAL, 0, 0, false);

/**
 * Schnelleinstellungen über der gesamten Tastatur. Die Einstellungen liegen im Tastaturprozess selbst
 * (kein gemeinsamer Speicher mit der App nötig). Die Liste scrollt, damit sie auch im Querformat passt.
 * Mit der Entwickleranzeige erscheinen am Ende die Messwerte der Tastatur.
 */
@ComponentV2
export struct QuickSettings {
  @Require @Param state: KeyboardState;
  @Require @Param actions: KeyActions;
  @Require @Param look: LookActions;
  @Local snapshot: MetricsSnapshot = Metrics.get().snapshot();
  @Local sim: DevSimulation = KeyboardRuntime.get().simulation;

  aboutToAppear(): void {
    this.snapshot = Metrics.get().snapshot();
  }

  aboutToDisappear(): void {
    // Eine laufende Simulation endet mit dem Schließen der Einstellungen; ein fertiges Ergebnis bleibt stehen.
    this.sim.cancel();
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.qs_title'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Text($r('app.string.qs_close'))
          .fontSize(16)
          .fontColor(this.state.accent)
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .onClick((): void => {
            this.actions.openQuickSettings(false);
          })
      }
      .width('100%')
      .height(48)
      .padding({ left: 20, right: 8 })

      Scroll() {
        Column() {
          this.KeyboardPickerRow()
          this.SwitchRow($r('app.string.qs_suggestions'), this.state.suggestions, SettingKey.SUGGESTIONS,
            $r('app.string.qs_suggestions_note'))
          this.SwitchRow($r('app.string.qs_bilingual'), this.state.bilingual, SettingKey.BILINGUAL,
            $r('app.string.qs_bilingual_note'))
          this.SwitchRow($r('app.string.qs_learning'), this.state.learning, SettingKey.LEARNING,
            $r('app.string.qs_learning_note'))
          this.LevelRow()
          this.SwitchRow($r('app.string.qs_double_space'), this.state.doubleSpace, SettingKey.DOUBLE_SPACE, undefined)
          this.SwitchRow($r('app.string.qs_auto_cap'), this.state.autoCap, SettingKey.AUTO_CAP, undefined)
          this.SwitchRow($r('app.string.qs_number_row'), this.state.numberRow, SettingKey.NUMBER_ROW, undefined)
          this.SwitchRow($r('app.string.qs_key_preview'), this.state.keyPreview, SettingKey.KEY_PREVIEW, undefined)
          this.SwitchRow($r('app.string.qs_swipe'), this.state.swipe, SettingKey.SWIPE, $r('app.string.qs_swipe_note'))
          this.SwitchRow($r('app.string.qs_space_cursor'), this.state.spaceCursor, SettingKey.SPACE_CURSOR,
            $r('app.string.qs_space_cursor_note'))
          this.SwitchRow($r('app.string.qs_clipboard'), this.state.clipboardOn, SettingKey.CLIPBOARD,
            $r('app.string.qs_clipboard_note'))
          this.SwitchRow($r('app.string.qs_clip_suggest'), this.state.clipSuggest, SettingKey.CLIP_SUGGEST,
            $r('app.string.qs_clip_suggest_note'))
          this.SwitchRow($r('app.string.qs_email_memory'), this.state.emailMemoryOn, SettingKey.EMAIL_MEMORY,
            $r('app.string.qs_email_memory_note'))
          this.HeightRow()
          this.SectionTitle($r('app.string.qs_look_title'))
          this.OptionRow($r('app.string.look_theme'), SettingKey.THEME_MODE, THEME_LABELS, undefined)
          this.OptionRow($r('app.string.look_glass'), SettingKey.GLASS, GLASS_LABELS, $r('app.string.look_glass_note'))
          this.AccentRow()
          this.OptionRow($r('app.string.look_edge'), SettingKey.EDGE, EDGE_LABELS, undefined)
          if (!this.state.metrics.tablet) {
            this.OptionRow($r('app.string.look_onehand'), SettingKey.ONE_HAND, ONE_HAND_LABELS,
              $r('app.string.look_onehand_note'))
          }
          this.OptionRow($r('app.string.look_haptic'), SettingKey.HAPTIC_LEVEL, HAPTIC_LABELS, undefined)
          this.OptionRow($r('app.string.look_sound'), SettingKey.SOUND_LEVEL, SOUND_LABELS, $r('app.string.look_sound_note'))
          this.OptionRow($r('app.string.look_key_animation'), SettingKey.KEY_ANIMATION, KEY_ANIM_LABELS,
            $r('app.string.look_key_animation_note'))
          this.SwitchRow($r('app.string.qs_dev'), this.state.devMode, SettingKey.DEV_MODE, undefined)
          if (this.state.devMode) {
            this.SwitchRow($r('app.string.qs_touch_overlay'), this.state.touchOverlay, SettingKey.TOUCH_OVERLAY,
              $r('app.string.qs_touch_overlay_note'))
            this.DevPanel()
            this.SimPanel()
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.popup_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_ULTRA_THICK, { colorMode: colorModeOf(this.state.themeMode) })
  }

  /** Überschrift eines Abschnitts der Liste. */
  @Builder
  SectionTitle(title: Resource) {
    Text(title)
      .fontSize(13)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('sys.color.font_secondary'))
      .width('100%')
      .padding({ left: 20, right: 20, top: 20, bottom: 4 })
  }

  /**
   * Auswahlzeile mit einer Reihe von Stufen (Darstellung, Glas, Rand, Einhandmodus, Vibration, Ton). Die gewählte Stufe
   * liest sie aus dem Zustand; ein Tipp setzt sie über LookActions und wirkt sofort.
   */
  @Builder
  OptionRow(title: Resource, key: SettingKey, labels: Resource[], note: Resource | undefined) {
    Column() {
      Text(title)
        .fontSize(16)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .height(44)
      Row() {
        ForEach(labels, (label: Resource, index: number): void => {
          this.OptionChip(label, key, index)
        }, (label: Resource, index: number): string => `${key}:${index}`)
      }
      .width('100%')
      .height(36)
      if (note !== undefined) {
        Text(note)
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ top: 8 })
      }
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider')).margin({ top: 12 })
    }
    .padding({ left: 20, right: 20 })
  }

  @Builder
  OptionChip(label: Resource, key: SettingKey, index: number) {
    Column() {
      Text(label)
        .fontSize(14)
        .fontWeight(this.look.valueOf(key) === index ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.look.valueOf(key) === index ? this.state.accent : $r('sys.color.font_secondary'))
    }
    .layoutWeight(1)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .borderRadius(18)
    .backgroundColor(this.look.valueOf(key) === index ? $r('app.color.chip_bg') : Color.Transparent)
    .onClick((): void => {
      this.look.set(key, index);
      // Vibration und Ton spürt man gleich: ein Impuls in der neuen Stärke.
      if ((key === SettingKey.HAPTIC_LEVEL || key === SettingKey.SOUND_LEVEL) && this.state.haptics) {
        KeyboardRuntime.get().haptics.tick();
      }
    })
  }

  /** Akzentfarbe: eine Reihe von Farbpunkten, die gewählte hat einen Ring. */
  @Builder
  AccentRow() {
    Column() {
      Row() {
        Text($r('app.string.look_accent'))
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Text(this.accentName(this.state.accentId))
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
      }
      .width('100%')
      .height(44)
      Row() {
        ForEach(ACCENT_IDS, (id: number): void => {
          this.AccentDot(id)
        }, (id: number): string => `accent:${id}`)
      }
      .width('100%')
      .height(44)
      .justifyContent(FlexAlign.SpaceBetween)
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider')).margin({ top: 8 })
    }
    .padding({ left: 20, right: 20 })
  }

  @Builder
  AccentDot(id: number) {
    Stack() {
      Column()
        .width(26)
        .height(26)
        .borderRadius(13)
        .backgroundColor(this.dotColor(id))
    }
    .width(38)
    .height(38)
    .borderRadius(19)
    .borderWidth(this.state.accentId === id ? 2 : 0)
    .borderColor($r('sys.color.font_primary'))
    .onClick((): void => {
      this.look.set(SettingKey.ACCENT, id);
    })
  }

  private dotColor(id: number): ResourceColor {
    const hex: string | undefined = accentHexOf(id);
    return hex === undefined ? $r('sys.color.brand') : hex;
  }

  private accentName(id: number): Resource {
    switch (id) {
      case 1:
        return $r('app.string.accent_blue');
      case 2:
        return $r('app.string.accent_teal');
      case 3:
        return $r('app.string.accent_green');
      case 4:
        return $r('app.string.accent_orange');
      case 5:
        return $r('app.string.accent_red');
      case 6:
        return $r('app.string.accent_violet');
      default:
        return $r('app.string.accent_system');
    }
  }

  /** Zeile zum Wechseln der Tastatur: Es gibt keine Globus-Taste mehr, das Fenster des Systems öffnet dieser Knopf. */
  @Builder
  KeyboardPickerRow() {
    Column() {
      Row() {
        Text($r('app.string.qs_switch_keyboard'))
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        this.PanelButton($r('app.string.qs_switch_keyboard_button'), (): void => {
          this.actions.showKeyboardPicker();
        })
      }
      .width('100%')
      .height(56)
      Text($r('app.string.qs_switch_keyboard_note'))
        .fontSize(13)
        .lineHeight(18)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ bottom: 10 })
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider'))
    }
    .padding({ left: 20, right: 20 })
  }

  /** Schalter mit Titel und, wenn gegeben, einer kleinen Erklärung darunter. */
  @Builder
  SwitchRow(title: Resource, isOn: boolean, key: SettingKey, note: Resource | undefined) {
    Column() {
      Row() {
        Text(title)
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: isOn })
          .selectedColor(this.state.accent)
          .onChange((value: boolean): void => {
            this.actions.setFlag(key, value);
          })
      }
      .width('100%')
      .height(48)
      if (note !== undefined) {
        Text(note)
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ bottom: 10 })
      }
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider'))
    }
    .padding({ left: 20, right: 20 })
  }

  @Builder
  LevelRow() {
    Column() {
      Text($r('app.string.qs_autocorrect'))
        .fontSize(16)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .height(44)
      Row() {
        this.LevelChip($r('app.string.level_off'), AutocorrectLevel.OFF)
        this.LevelChip($r('app.string.level_mild'), AutocorrectLevel.MILD)
        this.LevelChip($r('app.string.level_normal'), AutocorrectLevel.NORMAL)
        this.LevelChip($r('app.string.level_strong'), AutocorrectLevel.STRONG)
      }
      .width('100%')
      .height(36)
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider')).margin({ top: 12 })
    }
    .padding({ left: 20, right: 20 })
  }

  @Builder
  LevelChip(label: Resource, level: AutocorrectLevel) {
    Column() {
      Text(label)
        .fontSize(14)
        .fontWeight(this.state.autocorrect === level ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.state.autocorrect === level ? this.state.accent : $r('sys.color.font_secondary'))
    }
    .layoutWeight(1)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .borderRadius(18)
    .backgroundColor(this.state.autocorrect === level ? $r('app.color.chip_bg') : Color.Transparent)
    .onClick((): void => {
      this.actions.setAutocorrect(level);
    })
  }

  @Builder
  HeightRow() {
    Column() {
      Row() {
        Text($r('app.string.qs_key_height'))
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Text(`${this.state.keyHeight} %`)
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
      }
      .width('100%')
      .height(40)
      Slider({
        value: this.state.keyHeight,
        min: KEY_HEIGHT_MIN,
        max: KEY_HEIGHT_MAX,
        step: KEY_HEIGHT_STEP,
        style: SliderStyle.OutSet
      })
        .selectedColor(this.state.accent)
        .onChange((value: number, mode: SliderChangeMode): void => {
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
            this.actions.setKeyHeight(value);
          }
        })
    }
    .padding({ left: 20, right: 20, bottom: 12 })
  }

  /** Messwerte der Tastatur: nur Zeiten, nie Text. */
  @Builder
  DevPanel() {
    Column() {
      Text($r('app.string.dev_title'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .height(40)
      this.MetricLine($r('app.string.dev_key'), this.snapshot.keyReaction)
      this.MetricLine($r('app.string.dev_compute'), this.snapshot.suggestionCompute)
      this.MetricLine($r('app.string.dev_delay'), this.snapshot.suggestionDelay)
      this.MetricLine($r('app.string.dev_swipe_finish'), this.snapshot.swipeFinish)
      this.MetricLine($r('app.string.dev_swipe_search'), this.snapshot.swipeSearch)
      Text($r('app.string.dev_swipe_counts', this.snapshot.swipeCounts.taps, this.snapshot.swipeCounts.slides,
        this.snapshot.swipeCounts.swipes, this.snapshot.swipeCounts.aborted))
        .fontSize(13)
        .lineHeight(18)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ top: 6, bottom: 2 })
      Text(this.goalText())
        .fontSize(13)
        .lineHeight(18)
        .fontColor(this.goalMissed() ? $r('app.color.danger') : $r('sys.color.font_secondary'))
        .width('100%')
        .padding({ top: 6, bottom: 2 })
      Text(this.swipeGoalText())
        .fontSize(13)
        .lineHeight(18)
        .fontColor(this.swipeGoalMissed() ? $r('app.color.danger') : $r('sys.color.font_secondary'))
        .width('100%')
        .padding({ top: 2, bottom: 6 })
      Row({ space: 10 }) {
        this.PanelButton($r('app.string.dev_refresh'), (): void => {
          this.snapshot = Metrics.get().snapshot();
        })
        this.PanelButton($r('app.string.dev_reset'), (): void => {
          Metrics.get().resetAll();
          this.snapshot = Metrics.get().snapshot();
        })
      }
      .width('100%')
      .padding({ top: 4, bottom: 8 })
      Text($r('app.string.dev_note'))
        .fontSize(12)
        .lineHeight(17)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
    }
    .padding({ left: 20, right: 20, bottom: 16 })
  }

  /** Simulation des Tippmodells: Start, Fortschritt und die Ergebnisse je Tipper. */
  @Builder
  SimPanel() {
    Column() {
      Text($r('app.string.sim_title'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .height(40)
      Text($r('app.string.sim_intro', SIM_WORDS))
        .fontSize(13)
        .lineHeight(18)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
      Row({ space: 10 }) {
        if (this.sim.status === SimStatus.RUNNING) {
          this.PanelButton($r('app.string.sim_cancel'), (): void => {
            this.sim.cancel();
          })
        } else {
          this.PanelButton(this.sim.status === SimStatus.DONE ? $r('app.string.sim_again') :
            $r('app.string.sim_start'), (): void => {
            this.sim.start();
          })
        }
      }
      .width('100%')
      .padding({ top: 10, bottom: 8 })
      if (this.sim.status === SimStatus.RUNNING) {
        Progress({ value: this.sim.done, total: Math.max(1, this.sim.total), type: ProgressType.Linear })
          .color(this.state.accent)
          .width('100%')
        Text($r('app.string.sim_progress', this.sim.done, this.sim.total))
          .fontSize(12)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ top: 4, bottom: 4 })
      }
      if (this.sim.status === SimStatus.UNAVAILABLE) {
        Text($r('app.string.sim_unavailable'))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('app.color.danger'))
          .width('100%')
          .padding({ top: 4, bottom: 4 })
      }
      if (this.sim.report !== undefined) {
        this.SimResults(this.sim.report ?? NO_REPORT)
      }
      Text($r('app.string.sim_note'))
        .fontSize(12)
        .lineHeight(17)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ top: 8 })
    }
    .padding({ left: 20, right: 20, bottom: 24 })
  }

  @Builder
  SimResults(report: SimReport) {
    Column() {
      Row() {
        Text($r('app.string.sim_level'))
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .layoutWeight(1)
        Text(this.levelName(report.level))
          .fontSize(13)
          .fontColor($r('sys.color.font_primary'))
      }
      .width('100%')
      .padding({ bottom: 2 })
      Text($r('app.string.sim_dict', this.sim.language.toUpperCase(), report.dictionarySize))
        .fontSize(12)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ bottom: 8 })
      ForEach(report.rows, (row: SimRowView): void => {
        this.SimCard(row)
      }, (row: SimRowView): string => `${row.scenario.id}:${row.words}`)
      if (report.complete) {
        Text($r('app.string.sim_legend'))
          .fontSize(12)
          .lineHeight(17)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
        Text($r('app.string.sim_compute', this.ms(this.sim.computeMs)))
          .fontSize(12)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ top: 4 })
      }
    }
    .width('100%')
  }

  /** Das Ergebnis eines Tippers: eine kleine Tabelle mit den drei Bedingungen nebeneinander. */
  @Builder
  SimCard(row: SimRowView) {
    Column() {
      Text(this.scenarioName(row.scenario.id))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
      Text(this.scenarioNote(row.scenario.id))
        .fontSize(12)
        .lineHeight(16)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
      Text($r('app.string.sim_typos', row.typos, row.words))
        .fontSize(12)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ bottom: 6 })
      Row() {
        Blank()
        this.SimHead($r('app.string.sim_col_plain'))
        this.SimHead($r('app.string.sim_col_touch'))
        this.SimHead($r('app.string.sim_col_adapted'))
      }
      .width('100%')
      this.SimLine($r('app.string.sim_m_wer'), row.wer, true)
      this.SimLine($r('app.string.sim_m_fixed'), row.fixed, false)
      this.SimLine($r('app.string.sim_m_harmed'), row.harmed, true)
      this.SimLine($r('app.string.sim_m_bar'), row.bar, false)
      this.SimLine($r('app.string.sim_m_prefix'), row.prefix, false)
      this.SimLine($r('app.string.sim_m_kept'), row.kept, false)
      this.SimLine($r('app.string.sim_m_letters'), row.letters, false)
      Text($r('app.string.sim_better', row.touchBetter, row.touchWorse, row.adaptedBetter, row.adaptedWorse))
        .fontSize(12)
        .lineHeight(16)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .padding({ top: 6 })
    }
    .width('100%')
    .padding(12)
    .margin({ bottom: 10 })
    .borderRadius(16)
    .backgroundColor($r('app.color.chip_bg'))
  }

  @Builder
  SimHead(label: Resource) {
    Text(label)
      .fontSize(11)
      .fontColor($r('sys.color.font_secondary'))
      .width(SIM_CELL_WIDTH)
      .textAlign(TextAlign.End)
      .maxLines(1)
  }

  /** Eine Zeile der Tabelle; der beste Wert der Zeile steht fett (bei Gleichstand keiner). */
  @Builder
  SimLine(title: Resource, metric: SimMetric, lowerIsBetter: boolean) {
    Row() {
      Text(title)
        .fontSize(12)
        .lineHeight(16)
        .fontColor($r('sys.color.font_primary'))
        .layoutWeight(1)
        .maxLines(2)
        .padding({ right: 6 })
      this.SimCell(metric.plain, this.isBest(metric, metric.plain, lowerIsBetter))
      this.SimCell(metric.touch, this.isBest(metric, metric.touch, lowerIsBetter))
      this.SimCell(metric.adapted, this.isBest(metric, metric.adapted, lowerIsBetter))
    }
    .width('100%')
    .padding({ top: 3, bottom: 3 })
  }

  @Builder
  SimCell(value: number, best: boolean) {
    Text(this.percent(value))
      .fontSize(13)
      .fontWeight(best ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(best ? $r('sys.color.font_primary') : $r('sys.color.font_secondary'))
      .width(SIM_CELL_WIDTH)
      .textAlign(TextAlign.End)
      .maxLines(1)
  }

  private isBest(metric: SimMetric, value: number, lowerIsBetter: boolean): boolean {
    const low: number = Math.min(metric.plain, metric.touch, metric.adapted);
    const high: number = Math.max(metric.plain, metric.touch, metric.adapted);
    if (high - low < SIM_TIE) {
      return false;
    }
    return lowerIsBetter ? value - low < SIM_TIE : high - value < SIM_TIE;
  }

  /** Prozentwert mit Komma, eine Nachkommastelle. */
  private percent(value: number): string {
    return `${value.toFixed(1).replace('.', ',')} %`;
  }

  private levelName(level: AutocorrectLevel): Resource {
    if (level === AutocorrectLevel.MILD) {
      return $r('app.string.level_mild');
    }
    if (level === AutocorrectLevel.STRONG) {
      return $r('app.string.level_strong');
    }
    return $r('app.string.level_normal');
  }

  private scenarioName(id: string): Resource {
    if (id === SCENARIO_CAREFUL) {
      return $r('app.string.sim_sc_careful');
    }
    if (id === SCENARIO_SLOPPY) {
      return $r('app.string.sim_sc_sloppy');
    }
    if (id === SCENARIO_THUMB) {
      return $r('app.string.sim_sc_thumb');
    }
    return $r('app.string.sim_sc_normal');
  }

  private scenarioNote(id: string): Resource {
    if (id === SCENARIO_CAREFUL) {
      return $r('app.string.sim_sc_careful_note');
    }
    if (id === SCENARIO_SLOPPY) {
      return $r('app.string.sim_sc_sloppy_note');
    }
    if (id === SCENARIO_THUMB) {
      return $r('app.string.sim_sc_thumb_note');
    }
    return $r('app.string.sim_sc_normal_note');
  }

  @Builder
  MetricLine(title: Resource, summary: MetricSummary) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(14)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
      Text(this.describe(summary))
        .fontSize(13)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 6, bottom: 6 })
  }

  @Builder
  PanelButton(label: Resource, action: () => void) {
    Text(label)
      .fontSize(14)
      .fontColor(this.state.accent)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .borderRadius(18)
      .backgroundColor($r('app.color.chip_bg'))
      .onClick(action)
  }

  private describe(summary: MetricSummary): string {
    if (summary.count === 0) {
      return '–';
    }
    return `Ø ${this.ms(summary.mean)}  ·  95 % ${this.ms(summary.p95)}  ·  max ${this.ms(summary.max)}  ·  n = ${summary.count}`;
  }

  /** Millisekunden mit Komma, zwei Nachkommastellen unter 10 ms, sonst eine. */
  private ms(value: number): string {
    return `${value.toFixed(value < 10 ? 2 : 1).replace('.', ',')} ms`;
  }

  private goalMissed(): boolean {
    const delay: MetricSummary = this.snapshot.suggestionDelay;
    return delay.count > 0 && delay.p95 > SUGGESTION_GOAL_MS;
  }

  private swipeGoalMissed(): boolean {
    const finish: MetricSummary = this.snapshot.swipeFinish;
    return finish.count > 0 && finish.p95 > SWIPE_GOAL_MS;
  }

  private swipeGoalText(): Resource {
    const finish: MetricSummary = this.snapshot.swipeFinish;
    if (finish.count === 0) {
      return $r('app.string.dev_swipe_goal_none');
    }
    return finish.p95 > SWIPE_GOAL_MS ? $r('app.string.dev_swipe_goal_miss') : $r('app.string.dev_swipe_goal_ok');
  }

  private goalText(): Resource {
    const delay: MetricSummary = this.snapshot.suggestionDelay;
    if (delay.count === 0) {
      return $r('app.string.dev_goal_none');
    }
    return delay.p95 > SUGGESTION_GOAL_MS ? $r('app.string.dev_goal_miss') : $r('app.string.dev_goal_ok');
  }
}
