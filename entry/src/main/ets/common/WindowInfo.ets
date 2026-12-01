import { common } from '@kit.AbilityKit';

/** Fensterdaten der Einführungs-App: Ränder von Statusleiste und Navigationsindikator sowie der Ability-Kontext. */
@ObservedV2
export class WindowInfo {
  private static instance: WindowInfo | undefined = undefined;

  @Trace topVp: number = 0;
  @Trace bottomVp: number = 0;
  context: common.UIAbilityContext | undefined = undefined;

  static get(): WindowInfo {
    const existing: WindowInfo | undefined = WindowInfo.instance;
    if (existing !== undefined) {
      return existing;
    }
    const created: WindowInfo = new WindowInfo();
    WindowInfo.instance = created;
    return created;
  }
}
