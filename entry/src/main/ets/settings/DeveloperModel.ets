import { DEVSTATS_FILE, DevStats, DevStatsFile } from '../keyboard/DevStatsFile';
import { CRASH_FILE, CrashLog, CrashNote } from '../keyboard/guard/CrashLog';
import { RUN_FILE, RunLog, RunNote } from '../keyboard/guard/RunLog';
import { SandboxFileIo } from '../keyboard/predict/PersonalStorage';
import { DataBackup } from './DataBackup';

/** Die Entwickler-Seite zeigt die Messwerte, die die Tastatur beim Ende eines Eingabefeldes gesichert hat. */
@ObservedV2
export class DeveloperModel {
  @Trace stats: DevStats | undefined = undefined;
  @Trace available: boolean = false;
  /** Der letzte Fehler, den die Tastatur abgefangen hat (Teil 29); undefined, wenn es keinen gab. */
  @Trace crash: CrashNote | undefined = undefined;
  /** Der Lebenslauf der Tastatur (Teil 32): Starts, Enden ohne sauberes Ende, Blockaden; undefined, wenn nichts vermerkt ist. */
  @Trace run: RunNote | undefined = undefined;

  private dir: string = '';

  open(filesDir: string): void {
    if (filesDir.length === 0) {
      this.available = false;
      return;
    }
    this.dir = filesDir;
    this.available = true;
    this.refresh();
  }

  refresh(): void {
    if (this.dir.length > 0) {
      this.stats = DevStatsFile.load(new SandboxFileIo(this.dir, DEVSTATS_FILE, 'Messwerte'));
      this.crash = CrashLog.load(new SandboxFileIo(this.dir, CRASH_FILE, 'Schutz'));
      this.run = RunLog.load(new SandboxFileIo(this.dir, RUN_FILE, 'Lauf'));
    }
  }

  /** Löscht den Vermerk über den letzten abgefangenen Fehler und den Lebenslauf der Tastatur. */
  eraseCrash(): boolean {
    if (this.dir.length === 0) {
      return false;
    }
    const ok: boolean = new DataBackup(this.dir).eraseCrashNote();
    this.refresh();
    return ok;
  }

  /** Löscht die gesicherten Messwerte; die Tastatur sichert beim nächsten Feldende neue, solange die Anzeige an ist. */
  erase(): boolean {
    if (this.dir.length === 0) {
      return false;
    }
    const ok: boolean = new DataBackup(this.dir).eraseStats();
    this.refresh();
    return ok;
  }
}
