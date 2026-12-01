import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';

const TAG: string = 'Passwort-Tresor';

/** Paket und Hauptseite der Systemeinstellungen (so auch in der Einstellungs-App von HType verwendet). */
export const SETTINGS_BUNDLE: string = 'com.huawei.hmos.settings';
export const SETTINGS_ABILITY: string = 'com.huawei.hmos.settings.MainAbility';
/** Zielseite „Datenschutz und Sicherheit“ in den Systemeinstellungen; dort liegt der Eintrag „Passwort-Tresor“. */
export const SETTINGS_PRIVACY_URI: string = 'privacy_settings';
/** Paket des Passwort-Tresors (System-App „Passwort-Tresor“). */
export const VAULT_BUNDLE: string = 'com.huawei.hmos.passwordvault';

/** Ein Ziel, das die Tastatur öffnen darf: Paket, Seite (Ability) und, wenn nötig, die Zielseite innerhalb der App. */
export class LaunchTarget {
  readonly label: string;
  readonly bundle: string;
  readonly ability: string;
  /** Leer, wenn die App ohne Zielseite startet. */
  readonly uri: string;

  constructor(label: string, bundle: string, ability: string, uri: string) {
    this.label = label;
    this.bundle = bundle;
    this.ability = ability;
    this.uri = uri;
  }
}

/**
 * Teil 66: Die Ziele für den Knopf „Passwort-Tresor“, in dieser Reihenfolge versucht. Der Tresor ist eine eigene System-App; wie ihre Seite
 * heißt, steht in keiner Dokumentation. Deshalb kommen zuerst die beiden üblichen Namen, und erst wenn das System sie ablehnt, die
 * Einstellungsseite „Datenschutz und Sicherheit“ (dort liegt laut Huawei der Eintrag „Passwort-Tresor“) und zuletzt die Startseite der
 * Einstellungen. Die Namen der beiden ersten Versuche sind nicht bestätigt; das Protokoll (Stichwort „Passwort-Tresor“) zeigt, welcher ging.
 */
export function passwordVaultTargets(): LaunchTarget[] {
  return [
    new LaunchTarget('Passwort-Tresor (MainAbility)', VAULT_BUNDLE, VAULT_BUNDLE + '.MainAbility', ''),
    new LaunchTarget('Passwort-Tresor (EntryAbility)', VAULT_BUNDLE, 'EntryAbility', ''),
    new LaunchTarget('Einstellungen: Datenschutz und Sicherheit', SETTINGS_BUNDLE, SETTINGS_ABILITY, SETTINGS_PRIVACY_URI),
    new LaunchTarget('Einstellungen: Startseite', SETTINGS_BUNDLE, SETTINGS_ABILITY, '')
  ];
}

/** Startet ein Ziel; der Aufruf kommt vom Controller (er hat den Kontext der Tastatur) und endet mit einem Fehler, wenn das System ablehnt. */
export type LaunchStart = (target: LaunchTarget) => Promise<void>;

/** Text zu einem Fehler des Systems: Fehlercode und Meldung, soweit vorhanden. */
function describeError(e: Error): string {
  const code: number | undefined = (e as BusinessError).code;
  return code !== undefined ? `Code ${code}: ${e.message}` : e.message;
}

/** Öffnet das erste Ziel einer Liste, das das System annimmt. */
export class SystemLauncher {
  private running: boolean = false;

  /**
   * Versucht die Ziele der Reihe nach und hört beim ersten auf, das das System annimmt. Gibt dessen Bezeichnung zurück, oder einen leeren Text,
   * wenn keines ging (oder gerade schon ein Aufruf läuft, damit ein Doppeltippen nichts doppelt startet). Wirft nie.
   */
  async openFirst(targets: LaunchTarget[], start: LaunchStart): Promise<string> {
    if (this.running) {
      return '';
    }
    this.running = true;
    try {
      for (let i: number = 0; i < targets.length; i++) {
        const target: LaunchTarget = targets[i];
        try {
          await start(target);
          Log.info(TAG, `Geöffnet: ${target.label}`);
          return target.label;
        } catch (e) {
          Log.warn(TAG, `${target.label} nicht startbar (${describeError(e as Error)})`);
        }
      }
      Log.error(TAG, 'Kein Ziel ließ sich öffnen');
      return '';
    } finally {
      this.running = false;
    }
  }
}
