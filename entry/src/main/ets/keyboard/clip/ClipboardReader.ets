import { abilityAccessCtrl, bundleManager } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { ClipSource, ClipText } from './ClipOffer';

const TAG: string = 'Zwischenablage';
const MAX_LOGGED: number = 3;

/** Ergebnis des Lesens der Zwischenablage (Name aus Teil 15; dasselbe wie ClipText). */
export class ClipRead extends ClipText {
}

/**
 * Die einzige Stelle, die die Zwischenablage des Systems anfasst.
 *
 * Lesen (getData) verlangt seit API 12 die Berechtigung ohos.permission.READ_PASTEBOARD oder ein Tippen auf den
 * Einfügen-Knopf des Systems (PasteButton); eine Ausnahme für Tastaturen gibt es nicht. Ob die Berechtigung erteilt ist,
 * prüft canRead. Ohne sie scheitert der Aufruf mit Code 201, und ClipText.ok ist falsch; die Tastatur zeigt dann den Knopf.
 *
 * Die Meldung „Inhalt geändert“ (on('update')), der Änderungszähler (getChangeCount, ab API 18) und die Frage nach der Art
 * des Inhalts (hasDataType) brauchen laut Referenz keine Berechtigung. Der Inhalt wird nie protokolliert, nur Fehlercodes.
 */
export class ClipboardReader implements ClipSource {
  private listener: (() => void) | undefined = undefined;
  private tokenId: number = -1;
  private logged: number = 0;

  static async readText(): Promise<ClipRead> {
    try {
      const data: pasteboard.PasteData = await pasteboard.getSystemPasteboard().getData();
      const text: string | undefined = data.getPrimaryText();
      return new ClipRead(true, text === undefined ? '' : text);
    } catch (e) {
      Log.warn(TAG, `Lesen fehlgeschlagen (Code ${(e as BusinessError).code})`);
      return new ClipRead(false, '');
    }
  }

  /** Ist die Berechtigung zum Lesen der Zwischenablage erteilt? Jeder Fehler gilt als „nein“. */
  static permissionGranted(tokenId: number): boolean {
    try {
      const status: abilityAccessCtrl.GrantStatus = abilityAccessCtrl.createAtManager()
        .checkAccessTokenSync(tokenId, 'ohos.permission.READ_PASTEBOARD');
      return status === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (e) {
      Log.warn(TAG, `Berechtigung nicht prüfbar (Code ${(e as BusinessError).code})`);
      return false;
    }
  }

  /** Kennung der eigenen App für die Berechtigungsprüfung; -1, wenn sie nicht lesbar ist. */
  static ownTokenId(): number {
    try {
      const info: bundleManager.BundleInfo =
        bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      return info.appInfo.accessTokenId;
    } catch (e) {
      Log.fail(TAG, 'App-Kennung nicht lesbar', e as Error);
      return -1;
    }
  }

  canRead(): boolean {
    if (this.tokenId < 0) {
      this.tokenId = ClipboardReader.ownTokenId();
    }
    return this.tokenId >= 0 && ClipboardReader.permissionGranted(this.tokenId);
  }

  hasText(): boolean {
    try {
      return pasteboard.getSystemPasteboard().hasDataType(pasteboard.MIMETYPE_TEXT_PLAIN);
    } catch (e) {
      // Unbekannt gilt als „ja“: Lieber den Knopf zeigen und beim Lesen entscheiden lassen, als das Angebot stumm zu verlieren.
      this.note('Art des Inhalts nicht lesbar', e as BusinessError);
      return true;
    }
  }

  changeCount(): number {
    try {
      return pasteboard.getSystemPasteboard().getChangeCount();
    } catch (e) {
      this.note('Änderungszähler nicht lesbar', e as BusinessError);
      return -1;
    }
  }

  read(): Promise<ClipText> {
    return ClipboardReader.readText();
  }

  /** Meldet jede Änderung der Zwischenablage an „changed“ (bis unwatch). */
  watch(changed: () => void): void {
    this.unwatch();
    const listener: () => void = (): void => {
      changed();
    };
    try {
      pasteboard.getSystemPasteboard().on('update', listener);
      this.listener = listener;
    } catch (e) {
      this.note('Beobachten nicht möglich', e as BusinessError);
    }
  }

  unwatch(): void {
    const listener: (() => void) | undefined = this.listener;
    this.listener = undefined;
    if (listener === undefined) {
      return;
    }
    try {
      pasteboard.getSystemPasteboard().off('update', listener);
    } catch (e) {
      this.note('Beobachter nicht abmeldbar', e as BusinessError);
    }
  }

  private note(what: string, err: BusinessError): void {
    if (this.logged < MAX_LOGGED) {
      this.logged++;
      Log.warn(TAG, `${what} (Code ${err.code})`);
    }
  }
}
