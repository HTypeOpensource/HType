import { abilityAccessCtrl, common, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { ClipboardReader } from '../clip/ClipboardReader';

const TAG: string = 'SMS';
const RECEIVE_SMS: Permissions = 'ohos.permission.RECEIVE_SMS';

/**
 * Schalter für den SMS-Versuch aus Teil 35. Aus (Teil 37): Die Berechtigung RECEIVE_SMS ist ein ACL-Recht, das das automatisch
 * erzeugte Debug-Zertifikat nicht trägt; mit dem Eintrag in module.json5 scheitert die Installation mit Fehler 9568289. Solange
 * der Schalter aus ist, gibt es keinen Eintrag in module.json5, keine Zeile in den Einstellungen und kein Abonnement. Wer es mit
 * einem Zertifikat versuchen will, das das Recht trägt: den Block für RECEIVE_SMS (reason $string:sms_reason, usedScene
 * KeyboardService und IntroAbility, when always) wieder in module.json5 eintragen und den Schalter auf true setzen.
 */
export const SMS_TRIAL: boolean = false;

/**
 * Die Berechtigung, SMS zu empfangen (Teil 35, Versuch). Sie gehört zu den Rechten der Stufe system_basic, die normale Apps nur
 * über eine ACL im Signaturprofil bekommen; für die Debug-Version trägt sie die automatische Signierung von DevEco Studio ein,
 * so wie bei der Zwischenablage (Teil 29). Trägt das Profil sie nicht, scheitert schon die Installation („Berechtigung nicht
 * signiert“); dann den Eintrag aus module.json5 löschen. Gefragt wird in der App (die Tastatur hat kein Fenster dafür) und gilt
 * für App und Tastatur.
 */
export class SmsPermission {
  private static tokenId: number = -1;

  /** Ist die Berechtigung erteilt? Jeder Fehler gilt als „nein“. */
  static granted(): boolean {
    if (SmsPermission.tokenId < 0) {
      SmsPermission.tokenId = ClipboardReader.ownTokenId();
    }
    if (SmsPermission.tokenId < 0) {
      return false;
    }
    try {
      const status: abilityAccessCtrl.GrantStatus = abilityAccessCtrl.createAtManager()
        .checkAccessTokenSync(SmsPermission.tokenId, RECEIVE_SMS);
      return status === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (e) {
      Log.warn(TAG, `Berechtigung nicht prüfbar (Code ${(e as BusinessError).code})`);
      return false;
    }
  }

  /**
   * Bittet den Nutzer um die Freigabe. Hat er früher abgelehnt, zeigt das System den Dialog nicht noch einmal; dann öffnet die
   * zweite Anfrage den Schalter der Berechtigung in einem Systemfenster. Ergebnis: wahr, wenn sie danach erteilt ist.
   */
  static async request(context: common.UIAbilityContext): Promise<boolean> {
    const wanted: Array<Permissions> = [RECEIVE_SMS];
    const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    try {
      const result: PermissionRequestResult = await manager.requestPermissionsFromUser(context, wanted);
      if (result.authResults.length > 0 && result.authResults[0] === 0) {
        return true;
      }
    } catch (e) {
      Log.warn(TAG, `Anfrage der Berechtigung fehlgeschlagen (Code ${(e as BusinessError).code})`);
    }
    if (SmsPermission.granted()) {
      return true;
    }
    try {
      const states: Array<abilityAccessCtrl.GrantStatus> = await manager.requestPermissionOnSetting(context, wanted);
      return states.length > 0 && states[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (e) {
      Log.warn(TAG, `Freigabe über die Systemeinstellung nicht möglich (Code ${(e as BusinessError).code})`);
    }
    return SmsPermission.granted();
  }
}
