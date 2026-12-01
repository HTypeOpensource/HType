import { abilityAccessCtrl, common, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';
import { ClipboardReader } from '../keyboard/clip/ClipboardReader';

const TAG: string = 'Zwischenablage';
const READ_PASTEBOARD: Permissions = 'ohos.permission.READ_PASTEBOARD';

/**
 * Die Berechtigung, mit der die Tastatur die Zwischenablage selbst lesen darf (Teil 29). Sie ist eine Berechtigung mit
 * Nutzerfreigabe, die Huawei nur eingeschränkt vergibt: Für diese private Debug-Version trägt die automatische Signierung von
 * DevEco Studio sie ein. Die Tastatur selbst kann nicht fragen (eine Erweiterung hat kein Fenster dafür); gefragt wird hier, in
 * der App. Erteilt gilt sie für App und Tastatur, weil beide dieselbe Anwendung sind.
 */
export class ClipPermission {
  /** Ist die Berechtigung erteilt? */
  static granted(): boolean {
    const tokenId: number = ClipboardReader.ownTokenId();
    return tokenId >= 0 && ClipboardReader.permissionGranted(tokenId);
  }

  /**
   * Bittet den Nutzer um die Freigabe. Hat er früher abgelehnt, zeigt das System den Dialog nicht noch einmal; dann öffnet
   * die zweite Anfrage den Schalter der Berechtigung in einem Systemfenster. Ergebnis: wahr, wenn sie danach erteilt ist.
   * Fehlt die Berechtigung im Signaturprofil (oder wurde ihr Eintrag aus module.json5 entfernt), bleibt das Ergebnis falsch.
   */
  static async request(context: common.UIAbilityContext): Promise<boolean> {
    const wanted: Array<Permissions> = [READ_PASTEBOARD];
    const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    try {
      const result: PermissionRequestResult = await manager.requestPermissionsFromUser(context, wanted);
      if (result.authResults.length > 0 && result.authResults[0] === 0) {
        return true;
      }
    } catch (e) {
      Log.warn(TAG, `Anfrage der Berechtigung fehlgeschlagen (Code ${(e as BusinessError).code})`);
    }
    if (ClipPermission.granted()) {
      return true;
    }
    try {
      const states: Array<abilityAccessCtrl.GrantStatus> = await manager.requestPermissionOnSetting(context, wanted);
      return states.length > 0 && states[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (e) {
      Log.warn(TAG, `Freigabe über die Systemeinstellung nicht möglich (Code ${(e as BusinessError).code})`);
    }
    return ClipPermission.granted();
  }
}
