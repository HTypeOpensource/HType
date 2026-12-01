import { inputMethod } from '@kit.IMEKit';
import { Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { Symbols } from '../../common/Symbols';
import { WindowInfo } from '../../common/WindowInfo';
import { TabBody } from './Chrome';
import { Prompts } from './Prompts';
import { BodyText, SettingsCard } from './Rows';

const TAG: string = 'Einführung';
const BUNDLE_NAME: string = 'de.privat.tasta';
const SETTINGS_BUNDLE: string = 'com.huawei.hmos.settings';
const SETTINGS_ABILITY: string = 'com.huawei.hmos.settings.MainAbility';

enum ImeStatus {
  UNKNOWN = 0,
  ACTIVE = 1,
  INACTIVE = 2
}

/** Reiter „Start“: Ist HType die aktive Tastatur, die zwei Schritte zum Einrichten und ein Testfeld mit allen Feldarten. */
@ComponentV2
export struct StartTab {
  @Param scroller: Scroller = new Scroller();
  /** Zählt hoch, wenn die App wieder in den Vordergrund kommt oder der Reiter erscheint; dann wird der Status neu gelesen. */
  @Param tick: number = 0;
  @Local status: ImeStatus = ImeStatus.UNKNOWN;

  aboutToAppear(): void {
    this.refreshStatus();
  }

  @Monitor('tick')
  onTick(): void {
    this.refreshStatus();
  }

  build() {
    TabBody({ scroller: this.scroller }) {
      this.StatusCard()
      this.StepCard($r('app.string.step1_title'), $r('app.string.step1_body'), $r('app.string.step1_button'),
        (): void => {
          this.openSystemSettings();
        }, true)
      this.StepCard($r('app.string.step2_title'), $r('app.string.step2_body'), $r('app.string.step2_button'),
        (): void => {
          this.pickKeyboard();
        }, true)
      this.TestCard()
    }
  }

  @Builder
  StatusCard() {
    SettingsCard() {
      Row({ space: 12 }) {
        SymbolGlyph(this.status === ImeStatus.ACTIVE ? Symbols.OK : Symbols.WARNING)
          .fontSize(30)
          .fontColor([this.status === ImeStatus.ACTIVE ? $r('sys.color.brand') : $r('sys.color.font_secondary')])
        Column({ space: 3 }) {
          Text(this.statusText())
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.font_primary'))
          Text($r('app.string.tip_settings'))
            .fontSize(13)
            .fontColor($r('sys.color.font_secondary'))
            .lineHeight(18)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        Button($r('app.string.status_refresh'))
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .fontSize(14)
          .onClick((): void => {
            this.refreshStatus();
          })
      }
      .width('100%')
    }
  }

  @Builder
  StepCard(title: Resource, body: Resource, button: Resource, action: () => void, primary: boolean) {
    SettingsCard() {
      Text(title)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      BodyText({ text: body })
      Button(button)
        .type(ButtonType.Capsule)
        .width('100%')
        .height(44)
        .fontSize(16)
        .fontColor(primary ? $r('sys.color.font_on_primary') : $r('sys.color.brand'))
        .backgroundColor(primary ? $r('sys.color.brand') : $r('app.color.chip_bg'))
        .onClick(action)
    }
  }

  @Builder
  TestCard() {
    SettingsCard() {
      Text($r('app.string.step3_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      BodyText({ text: $r('app.string.step3_hint') })
      TextArea({ placeholder: $r('app.string.test_multiline_hint') })
        .height(96)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
        .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
      TextInput({ placeholder: $r('app.string.test_search_hint') })
        .enterKeyType(EnterKeyType.Search)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
      TextInput({ placeholder: $r('app.string.test_number_hint') })
        .type(InputType.Number)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
      TextInput({ placeholder: $r('app.string.test_phone_hint') })
        .type(InputType.PhoneNumber)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
      TextInput({ placeholder: $r('app.string.test_password_hint') })
        .type(InputType.Password)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
      TextInput({ placeholder: $r('app.string.test_email_hint') })
        .type(InputType.Email)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
      TextInput({ placeholder: $r('app.string.test_url_hint') })
        .type(InputType.URL)
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
    }
  }

  private statusText(): Resource {
    if (this.status === ImeStatus.ACTIVE) {
      return $r('app.string.status_active');
    }
    if (this.status === ImeStatus.INACTIVE) {
      return $r('app.string.status_inactive');
    }
    return $r('app.string.status_unknown');
  }

  /** Ist HType die aktive Tastatur? „name“ der Eingabemethode ist der Paketname. */
  private refreshStatus(): void {
    try {
      const current = inputMethod.getCurrentInputMethod();
      this.status = current.name === BUNDLE_NAME ? ImeStatus.ACTIVE : ImeStatus.INACTIVE;
    } catch (e) {
      this.status = ImeStatus.UNKNOWN;
      Log.fail(TAG, 'Status nicht ermittelbar', e as Error);
    }
  }

  /** Öffnet die Startseite der Systemeinstellungen; ein direkter Sprung zu den Tastaturen ist nicht dokumentiert. */
  private openSystemSettings(): void {
    const ctx = WindowInfo.get().context;
    if (ctx === undefined) {
      Prompts.toast(this.getUIContext(), $r('app.string.toast_settings_failed'));
      return;
    }
    const want: Want = {
      bundleName: SETTINGS_BUNDLE,
      abilityName: SETTINGS_ABILITY
    };
    try {
      ctx.startAbility(want).catch((err: BusinessError): void => {
        Log.fail(TAG, 'Systemeinstellungen nicht startbar', err);
        Prompts.toast(this.getUIContext(), $r('app.string.toast_settings_failed'));
      });
    } catch (e) {
      Log.fail(TAG, 'Systemeinstellungen nicht startbar', e as Error);
      Prompts.toast(this.getUIContext(), $r('app.string.toast_settings_failed'));
    }
  }

  private pickKeyboard(): void {
    try {
      inputMethod.getSetting().showOptionalInputMethods().catch((err: BusinessError): void => {
        Log.fail(TAG, 'Auswahlfenster fehlgeschlagen', err);
        Prompts.toast(this.getUIContext(), $r('app.string.toast_picker_failed'));
      });
    } catch (e) {
      Log.fail(TAG, 'Auswahlfenster nicht verfügbar', e as Error);
      Prompts.toast(this.getUIContext(), $r('app.string.toast_picker_failed'));
    }
  }
}
