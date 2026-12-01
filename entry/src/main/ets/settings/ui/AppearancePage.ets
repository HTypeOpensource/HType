import { SettingKey } from '../../keyboard/KeyboardSettings';
import { SettingsModel } from '../SettingsModel';
import { SettingsFrame } from './Chrome';
import { LinkNote } from './LinkNote';
import { ChoiceOption, ChoiceRow, SettingsGroup, ToggleRow } from './Rows';

const THEMES: ChoiceOption[] = [
  new ChoiceOption($r('app.string.theme_auto'), 0),
  new ChoiceOption($r('app.string.theme_light'), 1),
  new ChoiceOption($r('app.string.theme_dark'), 2)
];

const ACCENTS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.accent_system'), 0),
  new ChoiceOption($r('app.string.accent_blue'), 1),
  new ChoiceOption($r('app.string.accent_teal'), 2),
  new ChoiceOption($r('app.string.accent_green'), 3),
  new ChoiceOption($r('app.string.accent_orange'), 4),
  new ChoiceOption($r('app.string.accent_red'), 5),
  new ChoiceOption($r('app.string.accent_violet'), 6)
];

const GLASS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.glass_subtle'), 1),
  new ChoiceOption($r('app.string.glass_medium'), 2),
  new ChoiceOption($r('app.string.glass_strong'), 3)
];

const EDGES: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.edge_thin'), 1),
  new ChoiceOption($r('app.string.edge_strong'), 2)
];

const HAPTICS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.haptic_light'), 1),
  new ChoiceOption($r('app.string.haptic_medium'), 2),
  new ChoiceOption($r('app.string.haptic_strong'), 3)
];

const KEY_ANIMATIONS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.key_anim_ios'), 0),
  new ChoiceOption($r('app.string.key_anim_soft'), 1),
  new ChoiceOption($r('app.string.key_anim_gboard'), 2)
];

const SOUNDS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.sound_soft'), 1),
  new ChoiceOption($r('app.string.sound_medium'), 2),
  new ChoiceOption($r('app.string.sound_loud'), 3)
];

/** Seite „Erscheinungsbild“: Darstellung, Akzentfarbe, Glas, Tastenrand sowie Vibration und Tastenton. */
@ComponentV2
export struct AppearancePage {
  @Local model: SettingsModel = SettingsModel.get();

  build() {
    SettingsFrame({
      title: $r('app.string.page_appearance'),
      onShown: (): void => {
        this.model.refresh();
      }
    }) {
      LinkNote()

      SettingsGroup({
        header: $r('app.string.group_look')
      }) {
        ChoiceRow({
          title: $r('app.string.look_theme'),
          options: THEMES,
          selected: this.model.themeMode,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.THEME_MODE, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_accent'),
          options: ACCENTS,
          selected: this.model.accent,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.ACCENT, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_glass'),
          note: $r('app.string.look_glass_note'),
          options: GLASS,
          selected: this.model.glass,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.GLASS, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_edge'),
          options: EDGES,
          selected: this.model.edge,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.EDGE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.look_follow_immersive'),
          note: $r('app.string.look_follow_immersive_note'),
          checked: this.model.followImmersive,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.FOLLOW_IMMERSIVE, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_feedback')
      }) {
        ChoiceRow({
          title: $r('app.string.look_key_animation'),
          note: $r('app.string.look_key_animation_note'),
          options: KEY_ANIMATIONS,
          selected: this.model.keyAnimation,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.KEY_ANIMATION, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_haptic'),
          options: HAPTICS,
          selected: this.model.hapticLevel,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.HAPTIC_LEVEL, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_sound'),
          note: $r('app.string.look_sound_note'),
          options: SOUNDS,
          selected: this.model.soundLevel,
          divider: false,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.SOUND_LEVEL, value);
          }
        })
      }
    }
  }
}
