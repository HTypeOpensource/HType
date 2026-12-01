import { TabBody } from './Chrome';
import { NavRow, SettingsGroup } from './Rows';
import { Route, SettingsNav } from './SettingsNav';

/** Reiter „Mehr“: Entwickler sowie Info und Lizenzen. */
@ComponentV2
export struct MoreTab {
  @Param scroller: Scroller = new Scroller();

  build() {
    TabBody({ scroller: this.scroller }) {
      SettingsGroup({
        header: $r('app.string.group_more')
      }) {
        NavRow({
          title: $r('app.string.page_developer'),
          note: $r('app.string.page_developer_note'),
          onTap: (): void => {
            SettingsNav.open(Route.DEVELOPER);
          }
        })
        NavRow({
          title: $r('app.string.page_about'),
          note: $r('app.string.page_about_note'),
          divider: false,
          onTap: (): void => {
            SettingsNav.open(Route.ABOUT);
          }
        })
      }
    }
  }
}
