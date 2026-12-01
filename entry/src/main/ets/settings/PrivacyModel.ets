import { Log } from '../common/Log';
import { DataBackup, DataItem, DataKind, RestoreReport } from './DataBackup';

const TAG: string = 'Datenschutz';

/** Was nach einer Aktion der Datenschutz-Seite mitgeteilt werden soll. */
export enum PrivacyNotice {
  NONE = 0,
  EXPORTED = 1,
  EXPORT_FAILED = 2,
  RESTORED = 3,
  RESTORE_INVALID = 4,
  ERASED = 5,
  ERASE_INCOMPLETE = 6,
  UNAVAILABLE = 7
}

/**
 * Die Datenschutz-Seite: zählt auf, was die Tastatur auf dem Gerät speichert, sichert alles in eine Datei, liest eine
 * Sicherung wieder ein und löscht alles. Nichts verlässt das Gerät, außer der Nutzer speichert die Sicherung selbst.
 */
@ObservedV2
export class PrivacyModel {
  @Trace items: DataItem[] = [];
  @Trace lastRestore: RestoreReport = new RestoreReport(false, 0, 0, 0, 0);
  @Trace available: boolean = false;

  private backup: DataBackup | undefined = undefined;

  open(filesDir: string): void {
    if (filesDir.length === 0) {
      this.available = false;
      return;
    }
    this.backup = new DataBackup(filesDir);
    this.available = true;
    this.refresh();
  }

  refresh(): void {
    const backup: DataBackup | undefined = this.backup;
    if (backup !== undefined) {
      this.items = backup.inventory();
    }
  }

  /** Gibt es irgendetwas Gespeichertes, das mit „Alle Daten löschen“ verschwände? */
  hasData(): boolean {
    for (let i: number = 0; i < this.items.length; i++) {
      if (this.items[i].present) {
        return true;
      }
    }
    return false;
  }

  /** Der Text der Gesamtsicherung; leer, wenn die Seite nicht geöffnet werden konnte. */
  exportText(now: number): string {
    const backup: DataBackup | undefined = this.backup;
    return backup === undefined ? '' : backup.exportAll(now);
  }

  restoreText(text: string): PrivacyNotice {
    const backup: DataBackup | undefined = this.backup;
    if (backup === undefined) {
      return PrivacyNotice.UNAVAILABLE;
    }
    const report: RestoreReport = backup.restore(text);
    this.lastRestore = report;
    this.refresh();
    return report.valid ? PrivacyNotice.RESTORED : PrivacyNotice.RESTORE_INVALID;
  }

  /** Löscht nur die gemerkten E-Mail-Adressen; wahr, wenn die Datei weg ist. */
  eraseEmails(): boolean {
    const backup: DataBackup | undefined = this.backup;
    if (backup === undefined) {
      return false;
    }
    const ok: boolean = backup.eraseEmails();
    this.refresh();
    return ok;
  }

  /** Sind E-Mail-Adressen gemerkt? */
  hasEmails(): boolean {
    for (let i: number = 0; i < this.items.length; i++) {
      if (this.items[i].kind === DataKind.EMAILS) {
        return this.items[i].present && this.items[i].count > 0;
      }
    }
    return false;
  }

  eraseAll(now: number): PrivacyNotice {
    const backup: DataBackup | undefined = this.backup;
    if (backup === undefined) {
      return PrivacyNotice.UNAVAILABLE;
    }
    const ok: boolean = backup.eraseAll(now);
    this.refresh();
    if (!ok) {
      Log.warn(TAG, 'Nicht alles konnte gelöscht werden');
    }
    return ok ? PrivacyNotice.ERASED : PrivacyNotice.ERASE_INCOMPLETE;
  }
}
