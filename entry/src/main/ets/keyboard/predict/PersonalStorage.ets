import { fileIo as fs } from '@kit.CoreFileKit';
import { Log } from '../../common/Log';
import { decodeUtf8 } from './Dictionary';
import { PersonalFileIo } from './PersonalDictionary';

/** Name der Datei des persönlichen Wörterbuchs. */
export const PERSONAL_FILE: string = 'personal.json';
/** Name der Datei mit der persönlichen Anpassung des Tippmodells. */
export const TOUCH_FILE: string = 'touch.json';
const DEFAULT_LABEL: string = 'Persönliches Wörterbuch';

/** Schließt eine Datei; ein Fehler dabei wird nur protokolliert, weil nichts mehr zu retten ist. */
function closeQuietly(file: fs.File, label: string): void {
  try {
    fs.closeSync(file);
  } catch (e) {
    Log.fail(label, 'Datei nicht schließbar', e as Error);
  }
}

/**
 * Legt eine Datei im Ordner „files“ des aufrufenden Prozesses ab. Tastatur und Einstellungs-App haben je einen eigenen Ordner
 * (die Tastatur läuft in einer eigenen Sandbox, Teil 40); dieselbe Datei sehen sie nicht. Das persönliche Wörterbuch und die
 * Tippanpassung nutzen je eine eigene Datei. Geschrieben wird zuerst in eine Hilfsdatei, die dann umbenannt wird, damit ein Abbruch die alte
 * Datei nicht zerstört.
 */
export class SandboxFileIo implements PersonalFileIo {
  private readonly path: string;
  private readonly tempPath: string;
  private readonly label: string;

  constructor(directory: string, fileName: string = PERSONAL_FILE, label: string = DEFAULT_LABEL) {
    this.path = `${directory}/${fileName}`;
    this.tempPath = `${directory}/${fileName}.tmp`;
    this.label = label;
  }

  read(): string | undefined {
    let file: fs.File | undefined = undefined;
    try {
      if (!fs.accessSync(this.path)) {
        return undefined;
      }
      file = fs.openSync(this.path, fs.OpenMode.READ_ONLY);
      const size: number = fs.statSync(this.path).size;
      if (size <= 0) {
        return undefined;
      }
      const buffer: ArrayBuffer = new ArrayBuffer(size);
      const length: number = fs.readSync(file.fd, buffer);
      return decodeUtf8(new Uint8Array(buffer), 0, length);
    } catch (e) {
      Log.fail(this.label, 'Datei nicht lesbar', e as Error);
      return undefined;
    } finally {
      if (file !== undefined) {
        closeQuietly(file, this.label);
      }
    }
  }

  write(text: string): boolean {
    let file: fs.File | undefined = undefined;
    try {
      file = fs.openSync(this.tempPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, text);
      fs.closeSync(file);
      file = undefined;
      fs.renameSync(this.tempPath, this.path);
      return true;
    } catch (e) {
      Log.fail(this.label, 'Datei nicht schreibbar', e as Error);
      if (file !== undefined) {
        closeQuietly(file, this.label);
      }
      return false;
    }
  }

  remove(): boolean {
    try {
      if (fs.accessSync(this.path)) {
        fs.unlinkSync(this.path);
      }
      return true;
    } catch (e) {
      Log.fail(this.label, 'Datei nicht löschbar', e as Error);
      return false;
    }
  }

  /** Größe und Änderungszeit der Datei; Tastatur und App erkennen daran, dass der andere geschrieben hat. */
  stamp(): string {
    try {
      if (!fs.accessSync(this.path)) {
        return '';
      }
      const stat: fs.Stat = fs.statSync(this.path);
      return `${stat.size}:${stat.mtime}`;
    } catch (e) {
      Log.fail(this.label, 'Dateistand nicht lesbar', e as Error);
      return '';
    }
  }
}
