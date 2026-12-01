import { InputMethodExtensionAbility } from '@kit.IMEKit';
import { ImeController } from './ImeController';
import { KeyboardRuntime } from './KeyboardRuntime';

/** Einstiegspunkt der Tastatur. Das System startet diese Erweiterung, sobald HType die aktive Tastatur ist. */
export default class KeyboardService extends InputMethodExtensionAbility {
  private controller: ImeController | undefined = undefined;

  onCreate(): void {
    const controller: ImeController = new ImeController(this.context, KeyboardRuntime.get());
    this.controller = controller;
    controller.start();
  }

  onDestroy(): void {
    const controller: ImeController | undefined = this.controller;
    this.controller = undefined;
    if (controller !== undefined) {
      controller.stop();
    }
    KeyboardRuntime.release();
  }
}
