import { bundleManager } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';

const TAG: string = 'Version';

/** Die Versionsnummer aus dem Paket (steht auf der Info-Seite und im Bericht); „–“, wenn das System sie nicht liefert. */
export function readVersion(): string {
  try {
    const info: bundleManager.BundleInfo =
      bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
    return info.versionName.length > 0 ? info.versionName : '–';
  } catch (e) {
    Log.fail(TAG, 'Version nicht lesbar', e as Error);
    return '–';
  }
}

/** Gerätename und Systemversion für den Bericht („Huawei Mate …, HarmonyOS-…“); „–“, wenn nichts zu lesen ist. */
export function readDevice(): string {
  try {
    const name: string = deviceInfo.marketName;
    const system: string = deviceInfo.osFullName;
    const parts: string[] = [];
    if (name.length > 0) {
      parts.push(name);
    }
    if (system.length > 0) {
      parts.push(system);
    }
    return parts.length > 0 ? parts.join(', ') : '–';
  } catch (e) {
    Log.fail(TAG, 'Gerät nicht lesbar', e as Error);
    return '–';
  }
}
