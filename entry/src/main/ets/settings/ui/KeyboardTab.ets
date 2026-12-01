import { TabBody } from './Chrome';
import { LinkNote } from './LinkNote';
import { NavRow, SettingsGroup } from './Rows';
import { Route, SettingsNav } from './SettingsNav';

/** Reiter „Tastatur“: Übersicht über die Seiten der Einstellungen. Änderungen gelten sofort. */
@ComponentV2
export struct KeyboardTab {
  @Param scroller: Scroller = new Scroller();

  build() {
    TabBody({ scroller: this.scroller }) {
      LinkNote()

      SettingsGroup({
        header: $r('app.string.group_keyboard')
      }) {
        NavRow({
          title: $r('app.string.page_language'),
          note: $r('app.string.page_language_note'),
          onTap: (): void => {
            SettingsNav.open(Route.LANGUAGE);
          }
        })
        NavRow({
          title: $r('app.string.page_input'),
          note: $r('app.string.page_input_note'),
          onTap: (): void => {
            SettingsNav.open(Route.INPUT);
          }
        })
        NavRow({
          title: $r('app.string.page_appearance'),
          note: $r('app.string.page_appearance_note'),
          divider: false,
          onTap: (): void => {
            SettingsNav.open(Route.APPEARANCE);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.group_learned')
      }) {
        NavRow({
          title: $r('app.string.dict_card_title'),
          note: $r('app.string.dict_card_body'),
          onTap: (): void => {
            SettingsNav.open(Route.DICTIONARY);
          }
        })
        NavRow({
          title: $r('app.string.adapt_card_title'),
          note: $r('app.string.adapt_card_body'),
          divider: false,
          onTap: (): void => {
            SettingsNav.open(Route.TOUCH_ADAPT);
          }
        })
      }
    }
  }
}
