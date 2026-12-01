import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';
import { WindowInfo } from '../common/WindowInfo';

/** Einführung und Testfeld. Die Tastatur selbst läuft in KeyboardService; beide teilen nichts außer dem Paket. */
export default class IntroAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    WindowInfo.get().context = this.context;
    windowStage.loadContent('pages/SettingsPage').then((): void => {
      this.setupWindow(windowStage);
    }).catch((err: BusinessError): void => {
      Log.fail('Intro', 'Seite laden fehlgeschlagen', err);
    });
  }

  private setupWindow(windowStage: window.WindowStage): void {
    try {
      const win: window.Window = windowStage.getMainWindowSync();
      win.setWindowLayoutFullScreen(true).then((): void => {
        this.readInsets(win);
      }).catch((err: BusinessError): void => {
        Log.fail('Intro', 'Vollbild-Layout fehlgeschlagen', err);
      });
      win.on('avoidAreaChange', (data: window.AvoidAreaOptions): void => {
        if (data.type === window.AvoidAreaType.TYPE_SYSTEM ||
          data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
          this.readInsets(win);
        }
      });
    } catch (e) {
      Log.fail('Intro', 'Fenster einrichten fehlgeschlagen', e as Error);
    }
  }

  private readInsets(win: window.Window): void {
    try {
      const ui = win.getUIContext();
      const system: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const indicator: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const info: WindowInfo = WindowInfo.get();
      info.topVp = ui.px2vp(system.topRect.height);
      info.bottomVp = ui.px2vp(indicator.bottomRect.height);
    } catch (e) {
      Log.fail('Intro', 'Fensterränder nicht lesbar', e as Error);
    }
  }
}
