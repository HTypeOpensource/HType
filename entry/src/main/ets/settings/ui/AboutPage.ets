import { readVersion } from '../AppVersion';
import { SettingsModel } from '../SettingsModel';
import { SettingsFrame } from './Chrome';
import { BodyText, InfoRow, SettingsCard, SettingsGroup, ToggleRow } from './Rows';

const BUNDLE_NAME: string = 'de.privat.tasta';

/** Seite „Info und Lizenzen“: Version, Darstellung der App, Quellen und Lizenzen der mitgelieferten Daten. */
@ComponentV2
export struct AboutPage {
  @Local model: SettingsModel = SettingsModel.get();
  @Local version: string = '–';

  aboutToAppear(): void {
    this.version = readVersion();
  }

  build() {
    SettingsFrame({
      title: $r('app.string.page_about'),
      onShown: (): void => {
        this.model.refresh();
      }
    }) {
      SettingsGroup({
        header: $r('app.string.group_about_app')
      }) {
        InfoRow({ title: $r('app.string.about_version'), value: this.version })
        InfoRow({ title: $r('app.string.about_bundle'), value: BUNDLE_NAME, divider: false })
      }

      SettingsGroup({
        header: $r('app.string.group_about_view'),
        footer: $r('app.string.about_classic_footer')
      }) {
        ToggleRow({
          title: $r('app.string.about_classic'),
          checked: this.model.classicNav,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setClassicNav(value);
          }
        })
      }

      SettingsCard() {
        Text($r('app.string.about_licenses_title'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
        BodyText({ text: $r('app.string.about_license_app') })
        BodyText({ text: $r('app.string.about_license_dict') })
        BodyText({ text: $r('app.string.about_license_emoji') })
        BodyText({ text: $r('app.string.about_license_font') })
      }

      SettingsCard() {
        Text($r('app.string.about_privacy_title'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
        BodyText({ text: $r('app.string.privacy_note') })
      }
    }
  }
}
