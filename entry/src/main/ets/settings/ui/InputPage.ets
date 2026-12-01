import { common } from '@kit.AbilityKit';
import { Log } from '../../common/Log';
import { WindowInfo } from '../../common/WindowInfo';
import { SettingKey } from '../../keyboard/KeyboardSettings';
import { SMS_TRIAL, SmsPermission } from '../../keyboard/sms/SmsPermission';
import { ClipPermission } from '../ClipPermission';
import { SettingsModel } from '../SettingsModel';
import { SettingsFrame } from './Chrome';
import { LinkNote } from './LinkNote';
import { Prompts } from './Prompts';
import { ActionRow, ChoiceOption, ChoiceRow, SettingsGroup, ToggleRow } from './Rows';

const TAG: string = 'Eingabe';

const REPLACE_MODES: ChoiceOption[] = [
  new ChoiceOption($r('app.string.replace_direct'), 0),
  new ChoiceOption($r('app.string.replace_pause'), 1),
  new ChoiceOption($r('app.string.replace_mark'), 2),
  new ChoiceOption($r('app.string.replace_preview'), 3)
];

const AUTOCORRECT: ChoiceOption[] = [
  new ChoiceOption($r('app.string.level_off'), 0),
  new ChoiceOption($r('app.string.level_mild'), 1),
  new ChoiceOption($r('app.string.level_normal'), 2),
  new ChoiceOption($r('app.string.level_strong'), 3)
];

/**
 * Seite „Eingabe“: Autokorrektur, Vorschläge, Lernen, E-Mail-Adressen, Großschreibung, Doppelleertaste, Wischen und
 * Zwischenablage (Verlauf, Angebot in der Leiste, Freigabe zum Lesen).
 */
@ComponentV2
export struct InputPage {
  @Local model: SettingsModel = SettingsModel.get();
  /** Ist die Berechtigung zum Lesen der Zwischenablage erteilt? Wird beim Erscheinen der Seite neu gelesen. */
  @Local clipGranted: boolean = false;
  /** Ist die Berechtigung „SMS empfangen“ erteilt (Teil 35)? */
  @Local smsGranted: boolean = false;
  @Local asking: boolean = false;

  aboutToAppear(): void {
    this.clipGranted = ClipPermission.granted();
    this.smsGranted = SMS_TRIAL && SmsPermission.granted();
  }

  /** Fragt nach der Freigabe; das Ergebnis steht danach in der Zeile und als kurze Meldung. */
  private async askClipAccess(): Promise<void> {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined || this.asking) {
      return;
    }
    this.asking = true;
    try {
      this.clipGranted = await ClipPermission.request(context);
      Prompts.toast(this.getUIContext(), this.clipGranted ? $r('app.string.clip_access_toast_ok') :
        $r('app.string.clip_access_toast_denied'));
    } finally {
      this.asking = false;
    }
  }

  /** Fragt nach der Berechtigung „SMS empfangen“ (Teil 35); das Ergebnis steht danach in der Zeile und als kurze Meldung. */
  private async askSmsAccess(): Promise<void> {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined || this.asking) {
      return;
    }
    this.asking = true;
    try {
      this.smsGranted = await SmsPermission.request(context);
      Prompts.toast(this.getUIContext(), this.smsGranted ? $r('app.string.sms_access_toast_ok') :
        $r('app.string.sms_access_toast_denied'));
    } finally {
      this.asking = false;
    }
  }

  build() {
    SettingsFrame({
      title: $r('app.string.page_input'),
      onShown: (): void => {
        this.model.refresh();
        this.clipGranted = ClipPermission.granted();
        this.smsGranted = SMS_TRIAL && SmsPermission.granted();
      }
    }) {
      LinkNote()

      SettingsGroup({
        header: $r('app.string.group_correction')
      }) {
        ChoiceRow({
          title: $r('app.string.qs_autocorrect'),
          options: AUTOCORRECT,
          selected: this.model.autocorrect,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.AUTOCORRECT, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_key_choice'),
          note: $r('app.string.qs_key_choice_note'),
          checked: this.model.keyChoice,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.KEY_CHOICE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_suggestions'),
          note: $r('app.string.qs_suggestions_note'),
          checked: this.model.suggestions,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.SUGGESTIONS, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_learning'),
          note: $r('app.string.qs_learning_note'),
          checked: this.model.learning,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.LEARNING, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_writing')
      }) {
        ToggleRow({
          title: $r('app.string.qs_auto_cap'),
          checked: this.model.autoCap,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.AUTO_CAP, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_double_space'),
          checked: this.model.doubleSpace,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.DOUBLE_SPACE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.set_hold_spaces'),
          note: $r('app.string.set_hold_spaces_note'),
          checked: this.model.holdSpaces,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.HOLD_SPACES, value);
          }
        })
        ChoiceRow({
          title: $r('app.string.set_replace_mode'),
          note: $r('app.string.set_replace_mode_note'),
          options: REPLACE_MODES,
          selected: this.model.replaceMode,
          onSelect: (value: number): void => {
            this.model.setLevel(SettingKey.REPLACE_MODE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_key_preview'),
          checked: this.model.keyPreview,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.KEY_PREVIEW, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_gestures')
      }) {
        ToggleRow({
          title: $r('app.string.qs_swipe'),
          note: $r('app.string.qs_swipe_note'),
          checked: this.model.swipe,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.SWIPE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_space_cursor'),
          note: $r('app.string.qs_space_cursor_note'),
          checked: this.model.spaceCursor,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.SPACE_CURSOR, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_email'),
        footer: $r('app.string.email_footer')
      }) {
        ToggleRow({
          title: $r('app.string.qs_email_memory'),
          note: $r('app.string.qs_email_memory_note'),
          checked: this.model.emailMemory,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.EMAIL_MEMORY, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_clipboard'),
        footer: $r('app.string.clip_access_footer')
      }) {
        ToggleRow({
          title: $r('app.string.qs_clip_suggest'),
          note: $r('app.string.qs_clip_suggest_note'),
          checked: this.model.clipSuggest,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.CLIP_SUGGEST, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_clipboard'),
          note: $r('app.string.qs_clipboard_note'),
          checked: this.model.clipboard,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.CLIPBOARD, value);
          }
        })
        ActionRow({
          title: this.clipGranted ? $r('app.string.clip_access_granted') : $r('app.string.clip_access_ask'),
          note: this.clipGranted ? $r('app.string.clip_access_granted_note') : $r('app.string.clip_access_ask_note'),
          divider: false,
          active: !this.clipGranted && !this.asking,
          onTap: (): void => {
            this.askClipAccess().catch((err: Error): void => {
              Log.fail(TAG, 'Freigabe der Zwischenablage fehlgeschlagen', err);
            });
          }
        })
      }

      // Der SMS-Versuch (Teil 35) ist ab Teil 37 abgeschaltet (SMS_TRIAL): Das Recht lässt sich mit dem Debug-Zertifikat nicht installieren.
      if (SMS_TRIAL) {
        SettingsGroup({
          header: $r('app.string.group_sms'),
          footer: $r('app.string.sms_access_footer')
        }) {
          ActionRow({
            title: this.smsGranted ? $r('app.string.sms_access_granted') : $r('app.string.sms_access_ask'),
            note: this.smsGranted ? $r('app.string.sms_access_granted_note') : $r('app.string.sms_access_ask_note'),
            divider: false,
            active: !this.smsGranted && !this.asking,
            onTap: (): void => {
              this.askSmsAccess().catch((err: Error): void => {
                Log.fail(TAG, 'Freigabe für SMS fehlgeschlagen', err);
              });
            }
          })
        }
      }
    }
  }
}
