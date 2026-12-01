import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';
import { WindowInfo } from '../common/WindowInfo';
import { DictionaryModel, DictionaryNotice, MAX_ROWS, WordRow } from '../dictionary/DictionaryModel';
import { FileOutcome, FileText, UserFiles } from '../dictionary/UserFiles';
import { SandboxFileIo } from '../keyboard/predict/PersonalStorage';
import { SettingsFrame } from '../settings/ui/Chrome';

enum DictTab {
  WORDS = 0,
  HIDDEN = 1
}

@Styles
function glassPanel() {
  .width('100%')
  .padding(20)
  .borderRadius(28)
  .backgroundColor($r('app.color.card_bg'))
  .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
  .borderWidth(0.5)
  .borderColor($r('app.color.key_edge'))
}

/**
 * Seite „Eigenes Wörterbuch“: zeigt, was die Tastatur gelernt hat, und lässt einzelne Wörter löschen,
 * ausgeblendete Wörter zurückholen, alles sichern, wieder einlesen und zurücksetzen. Die Seite öffnet dieselbe
 * Datei wie die Tastatur; Änderungen gelten ab dem nächsten Eingabefeld.
 */
@ComponentV2
export struct DictionaryPage {
  @Local model: DictionaryModel = new DictionaryModel();
  @Local info: WindowInfo = WindowInfo.get();
  @Local tab: DictTab = DictTab.WORDS;
  @Local available: boolean = false;
  private readonly scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined) {
      Log.warn('Wörterbuch', 'Kein Ability-Kontext, Speicherort unbekannt');
      return;
    }
    this.model.open(new SandboxFileIo(context.filesDir));
    this.available = true;
  }

  build() {
    SettingsFrame({
      title: $r('app.string.dict_title'),
      scroller: this.scroller,
      ownScroll: false,
      onShown: (): void => {
        if (this.available) {
          this.model.refresh();
        }
      }
    }) {
      Column() {
        List({ space: 14, scroller: this.scroller }) {
          ListItem() {
            this.SummaryCard()
          }

          ListItem() {
            this.SearchAndTabs()
          }

          this.Rows()

          ListItem() {
            this.BackupCard()
          }
        }
        .width('100%')
        .layoutWeight(1)
        .constraintSize({ maxWidth: 640 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .clip(false)
        .padding({ top: 8, bottom: this.info.bottomVp + 32, left: 20, right: 20 })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
    }
  }

  @Builder
  SummaryCard() {
    Column({ space: 8 }) {
      Text($r('app.string.dict_intro'))
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('sys.color.font_secondary'))
      Text($r('app.string.dict_summary', this.model.learnedTotal, this.model.countedTotal, this.model.pairTotal,
        this.model.hiddenTotal))
        .fontSize(15)
        .lineHeight(21)
        .fontColor($r('sys.color.font_primary'))
      Text(this.storageText())
        .fontSize(13)
        .lineHeight(18)
        .fontColor($r('sys.color.font_secondary'))
    }
    .alignItems(HorizontalAlign.Start)
    .glassPanel()
  }

  @Builder
  SearchAndTabs() {
    Column({ space: 12 }) {
      TextInput({ placeholder: $r('app.string.dict_search') })
        .height(46)
        .borderRadius(16)
        .backgroundColor($r('app.color.chip_bg'))
        .onChange((value: string): void => {
          this.model.setFilter(value);
        })
      Row() {
        this.TabChip($r('app.string.dict_tab_words'), DictTab.WORDS)
        this.TabChip($r('app.string.dict_tab_hidden'), DictTab.HIDDEN)
      }
      .width('100%')
      .height(40)
      .padding(3)
      .borderRadius(20)
      .backgroundColor($r('app.color.chip_bg'))
    }
    .width('100%')
  }

  @Builder
  TabChip(label: Resource, tab: DictTab) {
    Column() {
      Text(label)
        .fontSize(15)
        .fontWeight(this.tab === tab ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.tab === tab ? $r('sys.color.brand') : $r('sys.color.font_secondary'))
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .borderRadius(17)
    .backgroundColor(this.tab === tab ? $r('app.color.card_bg') : Color.Transparent)
    .onClick((): void => {
      this.tab = tab;
    })
  }

  /** Die Zeilen der gewählten Liste, oder ein Hinweis, wenn sie leer ist. */
  @Builder
  Rows() {
    if (this.tab === DictTab.WORDS) {
      if (this.model.words.length === 0) {
        ListItem() {
          this.EmptyText(this.model.filter.trim().length > 0 ? $r('app.string.dict_empty_search') :
          $r('app.string.dict_empty_words'))
        }
      } else {
        ListItemGroup() {
          ForEach(this.model.words, (row: WordRow): void => {
            ListItem() {
              this.WordLine(row, true)
            }
          }, (row: WordRow): string => row.key)
        }
        .divider({ strokeWidth: 0.5, color: $r('app.color.bar_divider'), startMargin: 16, endMargin: 16 })
        .backgroundColor($r('app.color.card_bg'))
        .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
        .borderRadius(24)
        .clip(true)
      }
      if (this.model.wordsTruncated) {
        ListItem() {
          this.MoreText()
        }
      }
    } else {
      if (this.model.hiddenWords.length === 0) {
        ListItem() {
          this.EmptyText(this.model.filter.trim().length > 0 ? $r('app.string.dict_empty_search') :
          $r('app.string.dict_empty_hidden'))
        }
      } else {
        ListItemGroup() {
          ForEach(this.model.hiddenWords, (row: WordRow): void => {
            ListItem() {
              this.WordLine(row, false)
            }
          }, (row: WordRow): string => row.key)
        }
        .divider({ strokeWidth: 0.5, color: $r('app.color.bar_divider'), startMargin: 16, endMargin: 16 })
        .backgroundColor($r('app.color.card_bg'))
        .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
        .borderRadius(24)
        .clip(true)
      }
      if (this.model.hiddenTruncated) {
        ListItem() {
          this.MoreText()
        }
      }
    }
  }

  @Builder
  EmptyText(text: Resource) {
    Text(text)
      .fontSize(14)
      .lineHeight(20)
      .fontColor($r('sys.color.font_secondary'))
      .width('100%')
      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
  }

  @Builder
  MoreText() {
    Text($r('app.string.dict_more', MAX_ROWS))
      .fontSize(13)
      .fontColor($r('sys.color.font_secondary'))
      .width('100%')
      .padding({ left: 8, right: 8 })
  }

  /** Eine Zeile: das Wort (bei eigenen Wörtern mit der Zahl der Eingaben) und rechts die Aktion. */
  @Builder
  WordLine(row: WordRow, deletable: boolean) {
    Row() {
      Column({ space: 2 }) {
        Text(row.text)
          .fontSize(17)
          .fontColor($r('sys.color.font_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (deletable) {
          Text($r('app.string.dict_row_count', row.count))
            .fontSize(13)
            .fontColor($r('sys.color.font_secondary'))
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button(deletable ? $r('app.string.dict_delete') : $r('app.string.dict_restore'))
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .fontSize(15)
        .fontColor(deletable ? $r('app.color.danger') : $r('sys.color.brand'))
        .onClick((): void => {
          this.report(deletable ? this.model.deleteWord(row.key) : this.model.restoreHidden(row.key));
        })
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 8, top: 6, bottom: 6 })
  }

  @Builder
  BackupCard() {
    Column({ space: 10 }) {
      Text($r('app.string.dict_backup_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      Text($r('app.string.dict_backup_body'))
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('sys.color.font_secondary'))
      Button($r('app.string.dict_export'))
        .type(ButtonType.Capsule)
        .width('100%')
        .height(44)
        .fontSize(16)
        .fontColor($r('sys.color.font_on_primary'))
        .backgroundColor($r('sys.color.brand'))
        .enabled(this.available)
        .onClick((): void => {
          this.exportFile().catch((err: Error): void => {
            Log.fail('Wörterbuch', 'Export fehlgeschlagen', err);
          });
        })
      Button($r('app.string.dict_import'))
        .type(ButtonType.Capsule)
        .width('100%')
        .height(44)
        .fontSize(16)
        .fontColor($r('sys.color.brand'))
        .backgroundColor($r('app.color.chip_bg'))
        .enabled(this.available)
        .onClick((): void => {
          this.importFile().catch((err: Error): void => {
            Log.fail('Wörterbuch', 'Import fehlgeschlagen', err);
          });
        })
      Button($r('app.string.dict_reset'))
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .width('100%')
        .height(44)
        .fontSize(16)
        .fontColor($r('app.color.danger'))
        .enabled(this.available)
        .onClick((): void => {
          this.confirmReset();
        })
    }
    .alignItems(HorizontalAlign.Start)
    .glassPanel()
  }

  private storageText(): Resource {
    if (!this.available) {
      return $r('app.string.dict_unavailable');
    }
    return this.model.fileFound ? $r('app.string.dict_storage_found') : $r('app.string.dict_storage_missing');
  }

  private async exportFile(): Promise<void> {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined) {
      this.toast($r('app.string.dict_unavailable'));
      return;
    }
    this.model.refresh();
    const outcome: FileOutcome = await UserFiles.saveText(context, this.model.exportText());
    if (outcome === FileOutcome.OK) {
      this.toast($r('app.string.dict_toast_exported'));
    } else if (outcome !== FileOutcome.CANCELLED) {
      this.toast($r('app.string.dict_toast_export_failed'));
    }
  }

  private async importFile(): Promise<void> {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined) {
      this.toast($r('app.string.dict_unavailable'));
      return;
    }
    const file: FileText = await UserFiles.pickText(context);
    if (file.outcome === FileOutcome.CANCELLED) {
      return;
    }
    if (file.outcome === FileOutcome.TOO_LARGE) {
      this.toast($r('app.string.dict_toast_too_large'));
      return;
    }
    if (file.outcome !== FileOutcome.OK) {
      this.toast($r('app.string.dict_toast_import_failed'));
      return;
    }
    const notice: DictionaryNotice = this.model.importText(file.text);
    if (notice === DictionaryNotice.IMPORTED) {
      this.toast($r('app.string.dict_toast_imported', this.model.lastImport.words, this.model.lastImport.pairs));
    } else {
      this.report(notice);
    }
  }

  /** Alles zurücksetzen erst nach einer Rückfrage. */
  private confirmReset(): void {
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: $r('app.string.dict_reset_title'),
        message: $r('app.string.dict_reset_message'),
        buttons: [
          { text: $r('app.string.dict_cancel'), color: $r('sys.color.font_primary') },
          { text: $r('app.string.dict_reset_confirm'), color: $r('app.color.danger') }
        ]
      }).then((result: promptAction.ShowDialogSuccessResponse): void => {
        if (result.index === 1) {
          this.report(this.model.resetAll());
        }
      }).catch((err: BusinessError): void => {
        Log.fail('Wörterbuch', 'Rückfrage nicht anzeigbar', err);
      });
    } catch (e) {
      Log.fail('Wörterbuch', 'Rückfrage nicht anzeigbar', e as Error);
    }
  }

  private report(notice: DictionaryNotice): void {
    switch (notice) {
      case DictionaryNotice.DELETED:
        this.toast($r('app.string.dict_toast_deleted'));
        break;
      case DictionaryNotice.RESTORED:
        this.toast($r('app.string.dict_toast_restored'));
        break;
      case DictionaryNotice.RESET:
        this.toast($r('app.string.dict_toast_reset'));
        break;
      case DictionaryNotice.IMPORT_INVALID:
        this.toast($r('app.string.dict_toast_import_invalid'));
        break;
      case DictionaryNotice.UNAVAILABLE:
        this.toast($r('app.string.dict_unavailable'));
        break;
      default:
        break;
    }
  }

  private toast(message: Resource): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (e) {
      Log.fail('Wörterbuch', 'Hinweis nicht anzeigbar', e as Error);
    }
  }
}
