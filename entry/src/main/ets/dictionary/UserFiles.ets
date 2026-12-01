import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { Log } from '../common/Log';
import { decodeUtf8 } from '../keyboard/predict/Dictionary';

/** Größer als das ist keine Sicherung dieses Wörterbuchs (es hat höchstens ein paar hundert Kilobyte). */
const MAX_IMPORT_BYTES: number = 4 * 1024 * 1024;
const EXPORT_FILE_NAME: string = 'tasta-woerterbuch.json';
/** Vorschlag für den Namen der Gesamtsicherung. */
export const BACKUP_FILE_NAME: string = 'tasta-sicherung.json';

/** Schließt eine Datei; ein Fehler dabei wird nur protokolliert, weil nichts mehr zu retten ist. */
function closeQuietly(file: fs.File): void {
  try {
    fs.closeSync(file);
  } catch (e) {
    Log.fail('Datei', 'Datei nicht schließbar', e as Error);
  }
}

export enum FileOutcome {
  OK = 0,
  /** Der Nutzer hat das Auswahlfenster ohne Auswahl geschlossen. */
  CANCELLED = 1,
  FAILED = 2,
  TOO_LARGE = 3
}

/** Gelesener Text einer ausgewählten Datei. */
export class FileText {
  readonly outcome: FileOutcome;
  readonly text: string;

  constructor(outcome: FileOutcome, text: string) {
    this.outcome = outcome;
    this.text = text;
  }
}

/**
 * Speichern und Öffnen von Dateien über den Dateimanager des Systems (DocumentViewPicker). Das Fenster wählt
 * der Nutzer selbst; die App braucht dafür keine Berechtigung und sieht nur die gewählte Datei.
 */
export class UserFiles {
  /** Schreibt text in eine Datei, deren Name und Ort der Nutzer im Systemfenster wählt (fileName ist der Vorschlag). */
  static async saveText(context: common.UIAbilityContext, text: string,
    fileName: string = EXPORT_FILE_NAME): Promise<FileOutcome> {
    let file: fs.File | undefined = undefined;
    try {
      const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      options.newFileNames = [fileName];
      options.fileSuffixChoices = ['JSON|.json'];
      const uris: string[] = await new picker.DocumentViewPicker(context).save(options);
      if (uris.length === 0) {
        return FileOutcome.CANCELLED;
      }
      file = fs.openSync(uris[0], fs.OpenMode.READ_WRITE);
      try {
        // Wählt der Nutzer eine vorhandene Datei, soll von ihrem alten Inhalt nichts übrig bleiben.
        fs.truncateSync(file.fd, 0);
      } catch (e) {
        Log.fail('Export', 'Datei ließ sich nicht kürzen', e as Error);
      }
      const written: number = fs.writeSync(file.fd, text);
      const size: number = fs.statSync(file.fd).size;
      fs.closeSync(file);
      file = undefined;
      // Stimmt die Dateigröße nicht mit dem Geschriebenen überein, wäre die Sicherung unbrauchbar.
      return size === written ? FileOutcome.OK : FileOutcome.FAILED;
    } catch (e) {
      Log.fail('Export', 'Speichern fehlgeschlagen', e as Error);
      if (file !== undefined) {
        closeQuietly(file);
      }
      return FileOutcome.FAILED;
    }
  }

  /** Liest eine JSON-Datei, die der Nutzer im Systemfenster wählt. */
  static async pickText(context: common.UIAbilityContext): Promise<FileText> {
    let file: fs.File | undefined = undefined;
    try {
      const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['JSON|.json'];
      const uris: string[] = await new picker.DocumentViewPicker(context).select(options);
      if (uris.length === 0) {
        return new FileText(FileOutcome.CANCELLED, '');
      }
      file = fs.openSync(uris[0], fs.OpenMode.READ_ONLY);
      const size: number = fs.statSync(file.fd).size;
      if (size > MAX_IMPORT_BYTES) {
        fs.closeSync(file);
        file = undefined;
        return new FileText(FileOutcome.TOO_LARGE, '');
      }
      if (size <= 0) {
        fs.closeSync(file);
        file = undefined;
        return new FileText(FileOutcome.FAILED, '');
      }
      const buffer: ArrayBuffer = new ArrayBuffer(size);
      const length: number = fs.readSync(file.fd, buffer);
      fs.closeSync(file);
      file = undefined;
      const text: string | undefined = decodeUtf8(new Uint8Array(buffer), 0, length);
      return text === undefined ? new FileText(FileOutcome.FAILED, '') : new FileText(FileOutcome.OK, text);
    } catch (e) {
      Log.fail('Import', 'Datei lesen fehlgeschlagen', e as Error);
      if (file !== undefined) {
        closeQuietly(file);
      }
      return new FileText(FileOutcome.FAILED, '');
    }
  }
}
