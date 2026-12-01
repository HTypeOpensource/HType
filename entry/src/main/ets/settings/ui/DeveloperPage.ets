import { Log } from '../../common/Log';
import { DevStats } from '../../keyboard/DevStatsFile';
import { SettingKey } from '../../keyboard/KeyboardSettings';
import { FieldSummary, MetricSummary } from '../../keyboard/Metrics';
import { readDevice, readVersion } from '../AppVersion';
import { DeveloperModel } from '../DeveloperModel';
import { describeErrors, describeMetric, formatStamp, Goal, suggestionGoal, swipeGoal } from '../DisplayText';
import { buildReport } from '../ReportText';
import { copyReport } from '../ReportCopy';
import { SettingsModel } from '../SettingsModel';
import { SettingsFrame } from './Chrome';
import { LinkNote } from './LinkNote';
import { Prompts } from './Prompts';
import { ActionRow, BodyText, SettingsCard, SettingsGroup, ToggleRow } from './Rows';

const TAG: string = 'Entwickler';

/** Die Zeilen der Messwerte: Stand, fünf Messreihen, Zähler und die beiden Zielprüfungen. */
@ComponentV2
struct StatsRows {
  @Require @Param stats: DevStats | undefined;
  @Param available: boolean = true;

  build() {
    Column() {
      if (this.stats !== undefined && this.stats.hasData()) {
        Text($r('app.string.dev_saved_at', formatStamp(this.stats.savedAt)))
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 14, bottom: 4 })
        this.MetricLine($r('app.string.dev_key'), this.stats.snapshot.keyReaction)
        this.MetricLine($r('app.string.dev_compute'), this.stats.snapshot.suggestionCompute)
        this.MetricLine($r('app.string.dev_delay'), this.stats.snapshot.suggestionDelay)
        this.MetricLine($r('app.string.dev_swipe_finish'), this.stats.snapshot.swipeFinish)
        this.MetricLine($r('app.string.dev_swipe_search'), this.stats.snapshot.swipeSearch)
        Column({ space: 8 }) {
          Text($r('app.string.dev_swipe_counts', this.stats.snapshot.swipeCounts.taps,
            this.stats.snapshot.swipeCounts.slides, this.stats.snapshot.swipeCounts.swipes,
            this.stats.snapshot.swipeCounts.aborted))
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
          Text(this.suggestionText(suggestionGoal(this.stats.snapshot)))
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
          Text(this.swipeText(swipeGoal(this.stats.snapshot)))
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 20, right: 20, top: 10, bottom: 14 })
      } else {
        Text(this.available ? $r('app.string.dev_stats_none') : $r('app.string.privacy_unavailable'))
          .fontSize(14)
          .lineHeight(20)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 14, bottom: 14 })
      }
    }
    .width('100%')
  }

  @Builder
  MetricLine(title: Resource, summary: MetricSummary) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(14)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
      Text(describeMetric(summary))
        .fontSize(13)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, top: 8, bottom: 8 })
  }

  private suggestionText(goal: Goal): Resource {
    if (goal === Goal.NONE) {
      return $r('app.string.dev_goal_none');
    }
    return goal === Goal.MISS ? $r('app.string.dev_goal_miss') : $r('app.string.dev_goal_ok');
  }

  private swipeText(goal: Goal): Resource {
    if (goal === Goal.NONE) {
      return $r('app.string.dev_swipe_goal_none');
    }
    return goal === Goal.MISS ? $r('app.string.dev_swipe_goal_miss') : $r('app.string.dev_swipe_goal_ok');
  }
}

/** Teil 50: die Zeilen der Tippverzögerung: Leertaste, Korrektursuche und die Zeiten bis zur Antwort des Feldes, getrennt nach Feldtyp. */
@ComponentV2
struct TimingRows {
  @Require @Param stats: DevStats | undefined;
  @Param available: boolean = true;

  build() {
    Column() {
      if (this.stats !== undefined && this.stats.snapshot.timing.hasData()) {
        this.MetricLine($r('app.string.dev_t_space'), this.stats.snapshot.timing.spaceReaction)
        this.MetricLine($r('app.string.dev_t_live'), this.stats.snapshot.timing.correctionLive)
        Text($r('app.string.dev_t_lookups', this.stats.snapshot.timing.lookups, this.stats.snapshot.timing.misses))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        Text($r('app.string.dev_t_calls', this.stats.snapshot.timing.counts.calls, this.stats.snapshot.timing.counts.answers,
          this.stats.snapshot.timing.counts.refusals, this.stats.snapshot.timing.counts.failures,
          this.stats.snapshot.timing.counts.unanswered(), this.stats.snapshot.timing.counts.waitedOut))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        Text($r('app.string.dev_t_errors', describeErrors(this.stats.snapshot.timing.counts)))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .copyOption(CopyOptions.LocalDevice)
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        this.MetricLine($r('app.string.dev_t_fail_time'), this.stats.snapshot.timing.failure)
        Text($r('app.string.dev_t_silent', this.stats.snapshot.timing.counts.silentOn, this.stats.snapshot.timing.counts.silentJobs))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        Text($r('app.string.dev_t_holds', this.stats.snapshot.timing.counts.heldByLag, this.stats.snapshot.timing.counts.heldByStep,
          this.stats.snapshot.timing.counts.heldBySwitch))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        this.MetricLine($r('app.string.dev_t_apply_lag'), this.stats.snapshot.timing.applyLag)
        Text($r('app.string.dev_t_reads', this.stats.snapshot.timing.counts.reads, this.stats.snapshot.timing.counts.externalMoves))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        this.MetricLine($r('app.string.dev_t_read_time'), this.stats.snapshot.timing.readTime)
        Text($r('app.string.dev_t_reports', this.stats.snapshot.timing.counts.reportsUsed, this.stats.snapshot.timing.counts.reportsMixed,
          this.stats.snapshot.timing.counts.reportsLate, this.stats.snapshot.timing.counts.reportsUnasked))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 8 })
        this.MetricLine($r('app.string.dev_t_apply_avg'), this.stats.snapshot.timing.applyAvg)
        this.FieldBlock($r('app.string.dev_t_normal'), this.stats.snapshot.timing.normal)
        this.FieldBlock($r('app.string.dev_t_slow'), this.stats.snapshot.timing.slow)
      } else {
        Text(this.available ? $r('app.string.dev_t_none') : $r('app.string.privacy_unavailable'))
          .fontSize(14)
          .lineHeight(20)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 20, right: 20, top: 14, bottom: 14 })
      }
    }
    .width('100%')
  }

  @Builder
  FieldBlock(title: Resource, field: FieldSummary) {
    Column() {
      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .padding({ left: 20, right: 20, top: 12, bottom: 2 })
      this.MetricLine($r('app.string.dev_t_text'), field.text)
      this.MetricLine($r('app.string.dev_t_space_field'), field.space)
      this.MetricLine($r('app.string.dev_t_correction'), field.correction)
      this.MetricLine($r('app.string.dev_t_erase'), field.erase)
      this.MetricLine($r('app.string.dev_t_answer'), field.answer)
      this.MetricLine($r('app.string.dev_t_sent_text'), field.sent.text)
      this.MetricLine($r('app.string.dev_t_sent_space'), field.sent.space)
      this.MetricLine($r('app.string.dev_t_sent_correction'), field.sent.correction)
      this.MetricLine($r('app.string.dev_t_sent_erase'), field.sent.erase)
    }
    .width('100%')
  }

  @Builder
  MetricLine(title: Resource, summary: MetricSummary) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(14)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
      Text(describeMetric(summary))
        .fontSize(13)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, top: 8, bottom: 8 })
  }
}

/** Seite „Entwickler“: Entwickleranzeige und Tippmodell-Anzeige der Tastatur, ihre Messwerte und ein Hinweis zur Simulation. */
@ComponentV2
export struct DeveloperPage {
  @Local model: SettingsModel = SettingsModel.get();
  @Local developer: DeveloperModel = new DeveloperModel();

  aboutToAppear(): void {
    this.developer.open(this.model.filesDir());
    // Die Tastatur hat eigene Dateien; ihren Bericht holt die App per Nachricht (Teil 40).
    this.model.askReport();
  }

  /** Der Bericht der Tastatur ist angekommen: Die Seite liest die Dateien neu. */
  @Monitor('model.reportTick')
  onReport(): void {
    this.developer.refresh();
  }

  /** Legt Version, Gerät und alle Zeilen dieser Seite als einen Text in die Zwischenablage. */
  private async copyAll(): Promise<void> {
    this.developer.refresh();
    const text: string = buildReport(readVersion(), readDevice(), this.developer.run, this.developer.crash, this.developer.stats);
    const ok: boolean = await copyReport(text);
    Prompts.toast(this.getUIContext(), ok ? $r('app.string.dev_report_ok') : $r('app.string.dev_report_failed'));
  }

  build() {
    SettingsFrame({
      title: $r('app.string.page_developer'),
      onShown: (): void => {
        this.model.refresh();
        this.model.askReport();
        this.developer.refresh();
      }
    }) {
      LinkNote()

      SettingsGroup({
        header: $r('app.string.group_dev_display'),
        footer: $r('app.string.dev_display_footer')
      }) {
        ToggleRow({
          title: $r('app.string.qs_dev'),
          checked: this.model.devMode,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.DEV_MODE, value);
          }
        })
        ToggleRow({
          title: $r('app.string.qs_touch_overlay'),
          note: $r('app.string.qs_touch_overlay_note'),
          checked: this.model.touchOverlay,
          divider: false,
          onToggle: (value: boolean): void => {
            this.model.setFlag(SettingKey.TOUCH_OVERLAY, value);
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.dev_title'),
        footer: $r('app.string.dev_note')
      }) {
        StatsRows({ stats: this.developer.stats, available: this.developer.available })
        ActionRow({
          title: $r('app.string.dev_refresh'),
          active: this.developer.available,
          onTap: (): void => {
            this.model.askReport();
            this.developer.refresh();
          }
        })
        ActionRow({
          title: $r('app.string.dev_erase'),
          danger: true,
          divider: false,
          active: this.developer.available,
          onTap: (): void => {
            this.model.clearKeyboardStats();
            if (!this.developer.erase()) {
              Log.warn(TAG, 'Messwerte ließen sich nicht löschen');
              Prompts.toast(this.getUIContext(), $r('app.string.dev_erase_failed'));
            }
          }
        })
      }

      SettingsGroup({
        header: $r('app.string.dev_t_title'),
        footer: $r('app.string.dev_t_note')
      }) {
        TimingRows({ stats: this.developer.stats, available: this.developer.available })
      }

      SettingsGroup({
        header: $r('app.string.dev_crash_header'),
        footer: $r('app.string.dev_crash_footer')
      }) {
        Column({ space: 6 }) {
          if (this.developer.run !== undefined) {
            Text($r('app.string.dev_run_counts', this.developer.run.starts, this.developer.run.unclean))
              .fontSize(14)
              .fontColor($r('sys.color.font_primary'))
              .width('100%')
            Text($r('app.string.dev_run_last_start', formatStamp(this.developer.run.lastStart)))
              .fontSize(12)
              .lineHeight(16)
              .fontColor($r('sys.color.font_secondary'))
              .width('100%')
            if (this.developer.run.unclean > 0) {
              Text($r('app.string.dev_run_unclean', formatStamp(this.developer.run.lastUnclean)))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .width('100%')
            }
            if (this.developer.run.stalls > 0) {
              Text($r('app.string.dev_run_stalls', this.developer.run.stalls, this.developer.run.worstStall,
                formatStamp(this.developer.run.worstStallAt)))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .width('100%')
            }
            if (this.developer.run.cursor.length > 0) {
              Text($r('app.string.dev_run_cursor', formatStamp(this.developer.run.cursorAt), this.developer.run.cursor))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }
            if (this.developer.run.edit.length > 0) {
              Text($r('app.string.dev_run_edit', formatStamp(this.developer.run.editAt), this.developer.run.edit))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }
            if (this.developer.run.probe.length > 0) {
              Text($r('app.string.dev_run_probe', formatStamp(this.developer.run.probeAt), this.developer.run.probe))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }
            if (this.developer.run.sms.length > 0) {
              Text($r('app.string.dev_run_sms', formatStamp(this.developer.run.smsAt), this.developer.run.sms))
                .fontSize(12)
                .lineHeight(16)
                .fontColor($r('sys.color.font_secondary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }
          } else {
            Text($r('app.string.dev_run_none'))
              .fontSize(14)
              .lineHeight(20)
              .fontColor($r('sys.color.font_secondary'))
              .width('100%')
          }
          if (this.developer.crash !== undefined) {
            Text($r('app.string.dev_crash_when', formatStamp(this.developer.crash.at), this.developer.crash.count))
              .fontSize(14)
              .fontColor($r('sys.color.font_primary'))
              .width('100%')
            Text(this.developer.crash.message)
              .fontSize(12)
              .lineHeight(16)
              .fontColor($r('sys.color.font_secondary'))
              .maxLines(14)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
          } else {
            Text($r('app.string.dev_crash_none'))
              .fontSize(14)
              .lineHeight(20)
              .fontColor($r('sys.color.font_secondary'))
              .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 20, right: 20, top: 14, bottom: 14 })
        ActionRow({
          title: $r('app.string.dev_report_copy'),
          note: $r('app.string.dev_report_note'),
          onTap: (): void => {
            this.copyAll().catch((err: Error): void => {
              Log.fail(TAG, 'Bericht kopieren fehlgeschlagen', err);
            });
          }
        })
        ActionRow({
          title: $r('app.string.dev_crash_erase'),
          divider: false,
          active: this.developer.available && (this.developer.crash !== undefined || this.developer.run !== undefined),
          onTap: (): void => {
            this.model.clearKeyboardCrash();
            if (!this.developer.eraseCrash()) {
              Log.warn(TAG, 'Fehlervermerk ließ sich nicht löschen');
              Prompts.toast(this.getUIContext(), $r('app.string.dev_erase_failed'));
            }
          }
        })
      }

      SettingsCard() {
        Text($r('app.string.dev_sim_title'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
        BodyText({ text: $r('app.string.dev_sim_note') })
      }
    }
  }
}
