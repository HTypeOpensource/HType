import { common } from '@kit.AbilityKit';
import { Log } from '../../common/Log';
import { Symbols } from '../../common/Symbols';
import { WindowInfo } from '../../common/WindowInfo';
import { BACKUP_FILE_NAME, FileOutcome, FileText, UserFiles } from '../../dictionary/UserFiles';
import { DataItem, DataKind, RestoreReport } from '../DataBackup';
import { describeStored, formatBytes } from '../DisplayText';
import { PrivacyModel, PrivacyNotice } from '../PrivacyModel';
import { SettingsModel } from '../SettingsModel';
import { TabBody } from './Chrome';
import { Prompts } from './Prompts';
import { ActionRow, BodyText, InfoRow, SettingsCard, SettingsGroup } from './Rows';

const TAG: string = 'Datenschutz';

function kindTitle(kind: DataKind): Resource {
  switch (kind) {
    case DataKind.DICTIONARY:
      return $r('app.string.privacy_kind_dictionary');
    case DataKind.TOUCH:
      return $r('app.string.privacy_kind_touch');
    case DataKind.CLIPS:
      return $r('app.string.privacy_kind_clips');
    case DataKind.EMOJI:
      return $r('app.string.privacy_kind_emoji');
    case DataKind.SETTINGS:
      return $r('app.string.privacy_kind_settings');
    case DataKind.EMAILS:
      return $r('app.string.privacy_kind_emails');
    default:
      return $r('app.string.privacy_kind_stats');
  }
}

/** „–“, wenn es die Daten nicht gibt; bei den Messwerten nur die Größe (sie haben keine Einträge im Sinn der anderen). */
function itemValue(item: DataItem): string {
  if (!item.present) {
    return '–';
  }
  return item.kind === DataKind.STATS ? formatBytes(item.bytes) : describeStored(item.count, item.bytes);
}

/**
 * Reiter „Datenschutz“: zeigt, was die Tastatur auf dem Gerät speichert, sichert alles in eine Datei, liest eine Sicherung
 * wieder ein und löscht alles. Nichts verlässt das Gerät, außer der Nutzer legt die Sicherung selbst irgendwo ab.
 */
@ComponentV2
export struct PrivacyTab {
  @Param scroller: Scroller = new Scroller();
  /** Zählt hoch, wenn der Reiter wieder erscheint; dann wird der Bestand neu gelesen. */
  @Param tick: number = 0;
  @Local privacy: PrivacyModel = new PrivacyModel();
  @Local model: SettingsModel = SettingsModel.get();
  @Local busy: boolean = false;

  aboutToAppear(): void {
    this.privacy.open(this.model.filesDir());
  }

  @Monitor('tick')
  onTick(): void {
    if (!this.privacy.available) {
      this.privacy.open(this.model.filesDir());
    }
    this.privacy.refresh();
  }

  build() {
    TabBody({ scroller: this.scroller }) {
      SettingsCard() {
        Row({ space: 12 }) {
          SymbolGlyph(Symbols.LOCK)
            .fontSize(28)
            .fontColor([$r('sys.color.brand')])
          Text($r('app.string.privacy_headline'))
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.font_primary'))
            .layoutWeight(1)
        }
        .width('100%')
        BodyText({ text: $r('app.string.privacy_note') })
      }

      SettingsGroup({
        header: $r('app.string.privacy_stored_header'),
        footer: $r('app.string.privacy_stored_footer')
      }) {
        ForEach(this.privacy.items, (item: DataItem, index: number): void => {
          InfoRow({
            title: kindTitle(item.kind),
            value: itemValue(item),
            divider: index < this.privacy.items.length - 1
          })
        }, (item: DataItem): string => `${item.kind}`)
      }

      SettingsGroup({
        header: $r('app.string.privacy_backup_header'),
        footer: $r('app.string.privacy_backup_footer')
      }) {
        ActionRow({
          title: $r('app.string.privacy_export'),
          note: $r('app.string.privacy_export_note'),
          active: this.privacy.available && !this.busy,
          onTap: (): void => {
            this.exportAll().catch((err: Error): void => {
              Log.fail(TAG, 'Sichern fehlgeschlagen', err);
            });
          }
        })
        ActionRow({
          title: $r('app.string.privacy_import'),
          note: $r('app.string.privacy_import_note'),
          divider: false,
          active: this.privacy.available && !this.busy,
          onTap: (): void => {
            this.importAll().catch((err: Error): void => {
              Log.fail(TAG, 'Einlesen fehlgeschlagen', err);
            });
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.privacy_erase_header'),
        footer: $r('app.string.privacy_erase_footer')
      }) {
        ActionRow({
          title: $r('app.string.privacy_erase_emails'),
          note: $r('app.string.privacy_erase_emails_note'),
          active: this.privacy.available && !this.busy && this.privacy.hasEmails(),
          onTap: (): void => {
            const done: boolean = this.privacy.eraseEmails();
            Prompts.toast(this.getUIContext(), done ? $r('app.string.privacy_toast_emails_erased') :
              $r('app.string.privacy_toast_erase_incomplete'));
          }
        })
        ActionRow({
          title: $r('app.string.privacy_reset_settings'),
          note: $r('app.string.privacy_reset_settings_note'),
          onTap: (): void => {
            this.resetSettings().catch((err: Error): void => {
              Log.fail(TAG, 'Zurücksetzen fehlgeschlagen', err);
            });
          }
        })
        ActionRow({
          title: $r('app.string.privacy_erase_all'),
          note: $r('app.string.privacy_erase_all_note'),
          danger: true,
          divider: false,
          active: this.privacy.available && !this.busy,
          onTap: (): void => {
            this.eraseAll().catch((err: Error): void => {
              Log.fail(TAG, 'Löschen fehlgeschlagen', err);
            });
          }
        })
      }
    }
  }

  private context(): common.UIAbilityContext | undefined {
    return WindowInfo.get().context;
  }

  private async exportAll(): Promise<void> {
    const context: common.UIAbilityContext | undefined = this.context();
    if (context === undefined) {
      Prompts.toast(this.getUIContext(), $r('app.string.privacy_unavailable'));
      return;
    }
    this.busy = true;
    try {
      const text: string = this.privacy.exportText(Date.now());
      if (text.length === 0) {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_unavailable'));
        return;
      }
      const outcome: FileOutcome = await UserFiles.saveText(context, text, BACKUP_FILE_NAME);
      if (outcome === FileOutcome.OK) {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_exported'));
      } else if (outcome !== FileOutcome.CANCELLED) {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_export_failed'));
      }
    } finally {
      this.busy = false;
    }
  }

  private async importAll(): Promise<void> {
    const context: common.UIAbilityContext | undefined = this.context();
    if (context === undefined) {
      Prompts.toast(this.getUIContext(), $r('app.string.privacy_unavailable'));
      return;
    }
    this.busy = true;
    try {
      const file: FileText = await UserFiles.pickText(context);
      if (file.outcome === FileOutcome.CANCELLED) {
        return;
      }
      if (file.outcome === FileOutcome.TOO_LARGE) {
        Prompts.toast(this.getUIContext(), $r('app.string.dict_toast_too_large'));
        return;
      }
      if (file.outcome !== FileOutcome.OK) {
        Prompts.toast(this.getUIContext(), $r('app.string.dict_toast_import_failed'));
        return;
      }
      const notice: PrivacyNotice = this.privacy.restoreText(file.text);
      this.model.refresh();
      if (notice === PrivacyNotice.RESTORED) {
        const report: RestoreReport = this.privacy.lastRestore;
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_restored', report.restored, report.skipped));
      } else {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_restore_invalid'));
      }
    } finally {
      this.busy = false;
    }
  }

  private async resetSettings(): Promise<void> {
    const ok: boolean = await Prompts.confirm(this.getUIContext(), $r('app.string.privacy_reset_settings_title'),
      $r('app.string.privacy_reset_settings_message'), $r('app.string.dict_cancel'),
      $r('app.string.privacy_reset_settings_confirm'));
    if (!ok) {
      return;
    }
    const done: boolean = this.model.resetSettings();
    this.privacy.refresh();
    Prompts.toast(this.getUIContext(), done ? $r('app.string.privacy_toast_settings_reset') :
      $r('app.string.privacy_toast_settings_reset_failed'));
  }

  private async eraseAll(): Promise<void> {
    const ok: boolean = await Prompts.confirm(this.getUIContext(), $r('app.string.privacy_erase_title'),
      $r('app.string.privacy_erase_message'), $r('app.string.dict_cancel'), $r('app.string.privacy_erase_confirm'));
    if (!ok) {
      return;
    }
    this.busy = true;
    try {
      const now: number = Date.now();
      const notice: PrivacyNotice = this.privacy.eraseAll(now);
      this.model.resetApp();
      this.model.refresh();
      // Die Tastatur hat eigene Dateien: Sie bekommt den Löschvermerk und die Standardwerte als Nachricht (Teil 40).
      this.model.sendErase(now);
      if (notice === PrivacyNotice.ERASED) {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_erased'));
      } else {
        Prompts.toast(this.getUIContext(), $r('app.string.privacy_toast_erase_incomplete'));
      }
    } finally {
      this.busy = false;
    }
  }
}
