import { pasteboard } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';

const TAG: string = 'Bericht';

/** Legt den Bericht in die Zwischenablage. Schreiben braucht keine Berechtigung; wahr, wenn es geklappt hat. */
export async function copyReport(text: string): Promise<boolean> {
  try {
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    await pasteboard.getSystemPasteboard().setData(data);
    return true;
  } catch (e) {
    Log.fail(TAG, 'Bericht ließ sich nicht kopieren', e as Error);
    return false;
  }
}
