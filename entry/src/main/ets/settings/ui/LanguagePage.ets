import { KEY_HEIGHT_MAX, KEY_HEIGHT_MIN, KEY_HEIGHT_STEP, SettingKey } from '../../keyboard/KeyboardSettings';
import {
  ALL_LANGUAGES, isActive, joinActive, LANG_AR, LANG_AR_TR, LANG_DE, LANG_EN, parseActive, withActive
} from '../../keyboard/lang/Languages';
import { SettingsModel } from '../SettingsModel';
import { SettingsFrame } from './Chrome';
import { LinkNote } from './LinkNote';
import { ChoiceOption, ChoiceRow, SettingsGroup, StepperRow, ToggleRow } from './Rows';

const GERMAN_LAYOUTS: ChoiceOption[] = [
  new ChoiceOption($r('app.string.lang_layout_standard'), 0),
  new ChoiceOption($r('app.string.lang_layout_extended'), 1)
];

/** Name einer Sprache für die Auswahl der Schreibsprache. */
function languageResource(language: string): Resource {
  switch (language) {
    case LANG_EN:
      return $r('app.string.lang_name_en');
    case LANG_AR:
      return $r('app.string.lang_name_ar');
    case LANG_AR_TR:
      return $r('app.string.lang_name_artr');
    default:
      return $r('app.string.lang_name_de');
  }
}

const ONE_HAND: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.onehand_left'), 1),
  new ChoiceOption($r('app.string.onehand_right'), 2)
];

/**
 * Seite „Sprachen und Layout“: aktive Sprachen (Deutsch, Englisch, Arabisch, Arabisch transkribiert), Schreibsprache,
 * zweisprachige Vorschläge, deutsche Tastenanordnung, Zahlenreihe, Tastenhöhe, Einhandmodus.
 */
@ComponentV2
export struct LanguagePage {
  @Local model: SettingsModel = SettingsModel.get();

  private active(): string[] {
    return parseActive(this.model.activeLanguages);
  }

  private setActive(language: string, on: boolean): void {
    this.model.setText(SettingKey.ACTIVE_LANGUAGES, joinActive(withActive(this.active(), language, on)));
  }

  /** Die letzte aktive Sprache lässt sich nicht ausschalten. */
  private canSwitchOff(language: string): boolean {
    const list: string[] = this.active();
    return !isActive(list, language) || list.length > 1;
  }

  /** Die aktiven Sprachen als Auswahl; der Wert ist die Stelle in der Liste aller Sprachen. */
  private activeChoices(): ChoiceOption[] {
    const options: ChoiceOption[] = [];
    const list: string[] = this.active();
    for (let i: number = 0; i < ALL_LANGUAGES.length; i++) {
      if (isActive(list, ALL_LANGUAGES[i])) {
        options.push(new ChoiceOption(languageResource(ALL_LANGUAGES[i]), i));
      }
    }
    return options;
  }

  build() {
    SettingsFrame({
      title: $r('app.string.page_language'),
      onShown: (): void => {
        this.model.refresh();
      }
    }) {
      LinkNote()

      SettingsGroup({
        header: $r('app.string.lang_active_header'),
        footer: $r('app.string.lang_active_footer')
      }) {
        ToggleRow({
          title: $r('app.string.lang_name_de'),
          checked: isActive(this.active(), LANG_DE),
          canChange: this.canSwitchOff(LANG_DE),
          onToggle: (value: boolean): void => {
            this.setActive(LANG_DE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.lang_name_en'),
          checked: isActive(this.active(), LANG_EN),
          canChange: this.canSwitchOff(LANG_EN),
          onToggle: (value: boolean): void => {
            this.setActive(LANG_EN, value);
          }
        })
        ToggleRow({
          title: $r('app.string.lang_name_ar'),
          note: $r('app.string.lang_name_ar_note'),
          checked: isActive(this.active(), LANG_AR),
          canChange: this.canSwitchOff(LANG_AR),
          onToggle: (value: boolean): void => {
            this.setActive(LANG_AR, value);
          }
        })
        ToggleRow({
          title: $r('app.string.lang_name_artr'),
          note: $r('app.string.lang_name_artr_note'),
          checked: isActive(this.active(), LANG_AR_TR),
          canChange: this.canSwitchOff(LANG_AR_TR),
          divider: false,
          onToggle: (value: boolean): void => {
            this.setActive(LANG_AR_TR, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_language'),
        footer: $r('app.string.language_footer')
      }) {
        ChoiceRow({
          title: $r('app.string.language_title'),
          options: this.activeChoices(),
          selected: ALL_LANGUAGES.indexOf(this.model.language),
          onSelect: (value: number): void => {
            if (value >= 0 && value < ALL_LANGUAGES.length) {
              this.model.setText(SettingKey.LANGUAGE, ALL_LANGUAGES[value]);
            }
          }
        })
        ToggleRow({
          title: $r('app.string.qs_bilingual'),
          note: $r('app.string.qs_bilingual_note'),
          checked: this.model.bilingual,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.BILINGUAL, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.lang_german_header')
      }) {
        ChoiceRow({
          title: $r('app.string.lang_layout_title'),
          note: $r('app.string.lang_layout_note'),
          options: GERMAN_LAYOUTS,
          selected: this.model.germanLayout,
          divider: false,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.GERMAN_LAYOUT, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_layout')
      }) {
        ToggleRow({
          title: $r('app.string.qs_number_row'),
          checked: this.model.numberRow,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.NUMBER_ROW, value);
          }
        })
        StepperRow({
          title: $r('app.string.qs_key_height'),
          valueText: `${this.model.keyHeight} %`,
          canLess: this.model.keyHeight > KEY_HEIGHT_MIN,
          canMore: this.model.keyHeight < KEY_HEIGHT_MAX,
          onLess: (): void => {
            this.model.setLevel(SettingKey.KEY_HEIGHT, this.model.keyHeight - KEY_HEIGHT_STEP);
          },
          onMore: (): void => {
            this.model.setLevel(SettingKey.KEY_HEIGHT, this.model.keyHeight + KEY_HEIGHT_STEP);
          }
        })
        ChoiceRow({
          title: $r('app.string.look_onehand'),
          note: $r('app.string.look_onehand_note'),
          options: ONE_HAND,
          selected: this.model.oneHand,
          divider: false,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.ONE_HAND, value);
          }
        })
      }
    }
  }
}
