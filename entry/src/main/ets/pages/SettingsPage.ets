import { HdsNavigation, HdsTabs, HdsTabsController } from '@kit.UIDesignKit';
import { SymbolGlyphModifier } from '@kit.ArkUI';
import { Symbols } from '../common/Symbols';
import { SettingsModel } from '../settings/SettingsModel';
import { AboutPage } from '../settings/ui/AboutPage';
import { AppearancePage } from '../settings/ui/AppearancePage';
import { DeveloperPage } from '../settings/ui/DeveloperPage';
import { InputPage } from '../settings/ui/InputPage';
import { KeyboardTab } from '../settings/ui/KeyboardTab';
import { LanguagePage } from '../settings/ui/LanguagePage';
import { FloatMaterial } from '../settings/ui/Material';
import { MoreTab } from '../settings/ui/MoreTab';
import { PrivacyTab } from '../settings/ui/PrivacyTab';
import { Route, SettingsNav } from '../settings/ui/SettingsNav';
import { StartTab } from '../settings/ui/StartTab';
import { DictionaryPage } from './DictionaryPage';
import { TouchAdaptPage } from './TouchAdaptPage';

const TAB_COUNT: number = 4;
const TAB_START: number = 0;
const TAB_KEYBOARD: number = 1;
const TAB_PRIVACY: number = 2;

/**
 * Die Einstellungs-App: vier Reiter (Start, Tastatur, Datenschutz, Mehr) in einer schwebenden HdsTabs-Leiste unter einer
 * HdsNavigation-Titelleiste, die große Titel beim Scrollen einklappt. Alle weiteren Seiten öffnen sich über denselben
 * Navigationsstapel. Mit „Klassische Navigation“ in „Info und Lizenzen“ erscheint stattdessen Navigation mit Tabs und
 * Weichzeichner.
 */
@Entry
@ComponentV2
struct SettingsPage {
  @Local model: SettingsModel = SettingsModel.get();
  @Local tab: number = TAB_START;
  /** Zählt hoch, wenn die App wieder erscheint oder der Reiter wechselt; Reiter lesen daraufhin ihren Zustand neu. */
  @Local tick: number = 0;
  private readonly controller: HdsTabsController = new HdsTabsController();
  private readonly scrollers: Scroller[] = [new Scroller(), new Scroller(), new Scroller(), new Scroller()];

  onPageShow(): void {
    this.model.refresh();
    this.tick++;
  }

  build() {
    if (this.model.classicNav) {
      this.ClassicShell()
    } else {
      this.HdsShell()
    }
  }

  @Builder
  HdsShell() {
    HdsNavigation(SettingsNav.stack) {
      HdsTabs({ controller: this.controller }) {
        TabContent() {
          StartTab({ scroller: this.scrollers[0], tick: this.tick })
        }
        .tabBar(this.tabStyle(0))

        TabContent() {
          KeyboardTab({ scroller: this.scrollers[1] })
        }
        .tabBar(this.tabStyle(1))

        TabContent() {
          PrivacyTab({ scroller: this.scrollers[2], tick: this.tick })
        }
        .tabBar(this.tabStyle(2))

        TabContent() {
          MoreTab({ scroller: this.scrollers[3] })
        }
        .tabBar(this.tabStyle(3))
      }
      .vertical(false)
      .barPosition(BarPosition.End)
      .barOverlap(true)
      .scrollable(false)
      .barFloatingStyle({
        barBottomMargin: 16,
        gradientMask: { maskColor: $r('app.color.tab_mask'), maskHeight: 92 },
        systemMaterialEffect: {
          materialType: FloatMaterial.TYPE,
          materialLevel: FloatMaterial.LEVEL
        }
      })
      .onChange((index: number): void => {
        this.changeTab(index);
      })
    }
    .titleBar({
      // Wie in Chrome.ets: Die Titelleiste weicht der Statusleiste aus (Teil 40).
      avoidLayoutSafeArea: true,
      enableComponentSafeArea: true,
      content: {
        title: { mainTitle: this.tabTitle() }
      }
    })
    .bindToScrollable(this.scrollers)
    .navDestination(this.PageMap)
    .mode(NavigationMode.Stack)
    .backgroundColor($r('app.color.page_bg'))
  }

  @Builder
  ClassicShell() {
    Navigation(SettingsNav.stack) {
      Tabs({ barPosition: BarPosition.End }) {
        TabContent() {
          StartTab({ scroller: this.scrollers[0], tick: this.tick })
        }
        .tabBar(this.tabStyle(0))

        TabContent() {
          KeyboardTab({ scroller: this.scrollers[1] })
        }
        .tabBar(this.tabStyle(1))

        TabContent() {
          PrivacyTab({ scroller: this.scrollers[2], tick: this.tick })
        }
        .tabBar(this.tabStyle(2))

        TabContent() {
          MoreTab({ scroller: this.scrollers[3] })
        }
        .tabBar(this.tabStyle(3))
      }
      .barOverlap(true)
      .scrollable(false)
      .barBackgroundColor($r('app.color.card_bg'))
      .barBackgroundBlurStyle(BlurStyle.COMPONENT_THICK)
      .onChange((index: number): void => {
        this.changeTab(index);
      })
    }
    .title(this.tabTitle(), { backgroundBlurStyle: BlurStyle.COMPONENT_THICK })
    .navDestination(this.PageMap)
    .mode(NavigationMode.Stack)
    .backgroundColor($r('app.color.page_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  /** Seiten, die über den Navigationsstapel geöffnet werden. */
  @Builder
  PageMap(name: string) {
    if (name === Route.LANGUAGE) {
      LanguagePage()
    } else if (name === Route.INPUT) {
      InputPage()
    } else if (name === Route.APPEARANCE) {
      AppearancePage()
    } else if (name === Route.DICTIONARY) {
      DictionaryPage()
    } else if (name === Route.TOUCH_ADAPT) {
      TouchAdaptPage()
    } else if (name === Route.DEVELOPER) {
      DeveloperPage()
    } else if (name === Route.ABOUT) {
      AboutPage()
    }
  }

  private changeTab(index: number): void {
    if (index >= 0 && index < TAB_COUNT) {
      this.tab = index;
      this.tick++;
    }
  }

  private tabTitle(): Resource {
    if (this.tab === TAB_KEYBOARD) {
      return $r('app.string.tab_keyboard');
    }
    if (this.tab === TAB_PRIVACY) {
      return $r('app.string.tab_privacy');
    }
    return this.tab === TAB_START ? $r('app.string.intro_title') : $r('app.string.tab_more');
  }

  private tabLabel(index: number): Resource {
    if (index === TAB_KEYBOARD) {
      return $r('app.string.tab_keyboard');
    }
    if (index === TAB_PRIVACY) {
      return $r('app.string.tab_privacy');
    }
    return index === TAB_START ? $r('app.string.tab_start') : $r('app.string.tab_more');
  }

  private tabIcon(index: number): Resource {
    if (index === TAB_KEYBOARD) {
      return Symbols.KEYBOARD;
    }
    if (index === TAB_PRIVACY) {
      return Symbols.LOCK;
    }
    return index === TAB_START ? Symbols.HOUSE : Symbols.MORE;
  }

  private tabStyle(index: number): BottomTabBarStyle {
    const symbol: TabBarSymbol = { normal: new SymbolGlyphModifier(this.tabIcon(index)) };
    return new BottomTabBarStyle(symbol, this.tabLabel(index));
  }
}
