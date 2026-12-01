import { promptAction } from '@kit.ArkUI';
import { Log } from '../../common/Log';

const TAG: string = 'Einstellungs-App';

/** Kurze Hinweise und Rückfragen im Stil des Systems. */
export class Prompts {
  static toast(ui: UIContext, message: Resource): void {
    try {
      ui.getPromptAction().showToast({ message: message });
    } catch (e) {
      Log.fail(TAG, 'Hinweis nicht anzeigbar', e as Error);
    }
  }

  /** Fragt mit zwei Knöpfen; true nur, wenn der Nutzer den zweiten (die Bestätigung, in der Warnfarbe) wählt. */
  static async confirm(ui: UIContext, title: Resource, message: Resource, cancelText: Resource,
    confirmText: Resource): Promise<boolean> {
    try {
      const result: promptAction.ShowDialogSuccessResponse = await ui.getPromptAction().showDialog({
        title: title,
        message: message,
        buttons: [
          { text: cancelText, color: $r('sys.color.font_primary') },
          { text: confirmText, color: $r('app.color.danger') }
        ]
      });
      return result.index === 1;
    } catch (e) {
      Log.fail(TAG, 'Rückfrage nicht anzeigbar', e as Error);
      return false;
    }
  }
}
