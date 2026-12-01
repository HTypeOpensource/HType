import { HdsNavDestination } from '@kit.UIDesignKit';
import { WindowInfo } from '../../common/WindowInfo';
import { SettingsModel } from '../SettingsModel';

/** Platz am Ende jedes Reiters, damit der Inhalt über die schwebende Tab-Leiste hinaus gerollt werden kann (vp, ohne den unteren Rand). */
export const TAB_BAR_CLEARANCE: number = 104;

/** Leerer Inhalt, solange eine Seite keinen übergibt. */
@Builder
export function noContent() {
}

function ignoreShown(): void {
}

function notHandled(): boolean {
  return false;
}

/**
 * Der Rahmen jeder Seite, die über den Navigationsstapel geöffnet wird: Titelleiste mit Zurück-Knopf und Inhalt.
 * Er zeichnet die Seite mit HdsNavDestination (Titelleiste im Stil von HarmonyOS 6, die beim Scrollen einklappt und
 * Material mit Weichzeichner bekommt) oder, wenn in „Info und Lizenzen“ die klassische Navigation gewählt ist, mit
 * NavDestination und Weichzeichner. Alle Seiten benutzen nur diesen Rahmen; die HDS-Namen kommen sonst nirgends vor.
 *
 * Mit ownScroll rollt der Rahmen den Inhalt selbst; Seiten mit eigener Liste setzen ownScroll auf false und geben deren
 * Scroller mit, damit die Titelleiste weiß, woran sie sich orientiert.
 */
@ComponentV2
export struct SettingsFrame {
  @Local model: SettingsModel = SettingsModel.get();
  @Local info: WindowInfo = WindowInfo.get();
  @Require @Param title: Resource;
  @Param scroller: Scroller = new Scroller();
  @Param ownScroll: boolean = true;
  @Param hideBar: boolean = false;
  @Event onShown: () => void = ignoreShown;
  @Event onBack: () => boolean = notHandled;
  @BuilderParam content: () => void = noContent;

  build() {
    if (this.model.classicNav) {
      this.Classic()
    } else {
      this.Hds()
    }
  }

  @Builder
  Hds() {
    HdsNavDestination() {
      this.Body()
    }
    .titleBar({
      // Das Fenster liegt im Vollbild-Layout (IntroAbility): ohne avoidLayoutSafeArea (Standard: false) beginnt die Titelleiste
      // am oberen Bildschirmrand, und die Uhr der Statusleiste liegt über dem Titel und dem Zurück-Knopf (Teil 40).
      avoidLayoutSafeArea: true,
      enableComponentSafeArea: true,
      content: {
        title: { mainTitle: this.title }
      }
    })
    .bindToScrollable([this.scroller])
    .hideTitleBar(this.hideBar)
    .backgroundColor($r('app.color.page_bg'))
    .onShown((): void => {
      this.onShown();
    })
    .onBackPressed((): boolean => {
      return this.onBack();
    })
  }

  @Builder
  Classic() {
    NavDestination() {
      this.Body()
    }
    .title(this.title, { backgroundBlurStyle: BlurStyle.COMPONENT_THICK })
    .hideTitleBar(this.hideBar)
    .backgroundColor($r('app.color.page_bg'))
    .onShown((): void => {
      this.onShown();
    })
    .onBackPressed((): boolean => {
      return this.onBack();
    })
  }

  @Builder
  Body() {
    if (this.ownScroll) {
      Scroll(this.scroller) {
        Column() {
          Column({ space: 16 }) {
            this.content()
          }
          .width('100%')
          .constraintSize({ maxWidth: 640 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 8, bottom: this.info.bottomVp + 32, left: 20, right: 20 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .clip(false)
    } else {
      this.content()
    }
  }
}

/**
 * Der Inhalt eines Reiters der Hauptseite: rollt unter der Titelleiste und der schwebenden Tab-Leiste hindurch und lässt
 * am Ende Platz für die Leiste. Der Scroller gehört der Hauptseite, damit die Titelleiste sich daran orientiert.
 */
@ComponentV2
export struct TabBody {
  @Local info: WindowInfo = WindowInfo.get();
  @Param scroller: Scroller = new Scroller();
  @BuilderParam content: () => void = noContent;

  build() {
    Scroll(this.scroller) {
      Column() {
        Column({ space: 16 }) {
          this.content()
        }
        .width('100%')
        .constraintSize({ maxWidth: 640 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 8, bottom: this.info.bottomVp + TAB_BAR_CLEARANCE, left: 20, right: 20 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .clip(false)
  }
}
