import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { display, promptAction } from '@kit.ArkUI';
import { AdaptModel, AdaptNotice, DotInfo, ExercisePhase, formatMm, ProfileRow } from '../adaptation/AdaptModel';
import { Log } from '../common/Log';
import { WindowInfo } from '../common/WindowInfo';
import { KeyboardState } from '../keyboard/KeyboardState';
import { createMetrics, PlacedKey, PlacedRow } from '../keyboard/layout/Board';
import { SandboxFileIo, TOUCH_FILE } from '../keyboard/predict/PersonalStorage';
import {
  PROFILE_PHONE_PORTRAIT,
  PROFILE_TABLET_LANDSCAPE,
  PROFILE_TABLET_PORTRAIT,
  profileKeyOf
} from '../keyboard/touch/TouchAdaptation';
import { KeyCap } from '../keyboard/ui/KeyCap';
import { SettingsFrame } from '../settings/ui/Chrome';

const DOT_SIZE: number = 7;
const TAG: string = 'Tippgenauigkeit';

@Styles
function glassBox() {
  .width('100%')
  .padding(20)
  .borderRadius(28)
  .backgroundColor($r('app.color.card_bg'))
  .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
  .borderWidth(0.5)
  .borderColor($r('app.color.key_edge'))
}

/** Bildschirmmaße in vp. */
class ScreenSize {
  readonly shortVp: number;
  readonly longVp: number;
  readonly landscape: boolean;

  constructor(shortVp: number, longVp: number, landscape: boolean) {
    this.shortVp = shortVp;
    this.longVp = longVp;
    this.landscape = landscape;
  }
}

/**
 * Seite „Tippgenauigkeit“: zeigt die gelernten Versätze der vier Haltungen, schaltet das Mitlesen beim Schreiben,
 * führt die Kalibrierübung und setzt alles zurück. Die Übung zeichnet dieselbe Tastenfläche wie die Tastatur
 * (gleiche Maße, gleiche Tasten) und misst die Berührungen in denselben Koordinaten.
 */
@ComponentV2
export struct TouchAdaptPage {
  @Local model: AdaptModel = new AdaptModel();
  @Local info: WindowInfo = WindowInfo.get();
  /** Zustand der Übungstastatur; nur Tastenfläche und Maße werden genutzt. */
  @Local pad: KeyboardState = new KeyboardState();
  /** Die Haltung dieses Geräts in diesem Moment (Handy oder Tablet, hochkant oder quer). */
  @Local currentKey: string = PROFILE_PHONE_PORTRAIT;
  @Local areaWidth: number = 0;
  @Local dots: DotInfo[] = [];
  private readonly scroller: Scroller = new Scroller();
  private activeId: number = -1;
  private downX: number = 0;
  private downY: number = 0;
  private pressed: PlacedKey | undefined = undefined;

  @Computed
  get allKeys(): PlacedKey[] {
    const out: PlacedKey[] = [];
    const rows: PlacedRow[] = this.pad.board.rows;
    for (let r = 0; r < rows.length; r++) {
      for (let k = 0; k < rows[r].keys.length; k++) {
        out.push(rows[r].keys[k]);
      }
    }
    return out;
  }

  aboutToAppear(): void {
    const context: common.UIAbilityContext | undefined = WindowInfo.get().context;
    if (context === undefined) {
      Log.warn(TAG, 'Kein Ability-Kontext, Speicherort unbekannt');
      return;
    }
    this.model.open(new SandboxFileIo(context.filesDir, TOUCH_FILE, TAG));
    this.prepareBoard();
  }

  build() {
    SettingsFrame({
      title: $r('app.string.adapt_title'),
      scroller: this.scroller,
      ownScroll: false,
      hideBar: this.model.phase !== ExercisePhase.IDLE,
      onShown: (): void => {
        this.model.refresh();
        this.prepareBoard();
      },
      onBack: (): boolean => {
        if (this.model.phase === ExercisePhase.RUNNING) {
          this.model.cancel();
          return true;
        }
        if (this.model.phase === ExercisePhase.DONE) {
          this.model.closeResult();
          return true;
        }
        return false;
      }
    }) {
      Column() {
        if (this.model.phase === ExercisePhase.RUNNING) {
          this.Exercise()
        } else if (this.model.phase === ExercisePhase.DONE) {
          this.Result()
        } else {
          this.Overview()
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .onAreaChange((oldValue: Area, newValue: Area): void => {
        if (Number(oldValue.width) !== Number(newValue.width)) {
          this.areaWidth = Number(newValue.width);
          this.prepareBoard();
        }
      })
    }
  }

  // --- Übersicht --------------------------------------------------------------------------------

  @Builder
  Overview() {
    List({ space: 14, scroller: this.scroller }) {
      ListItem() {
        this.IntroCard()
      }

      ListItem() {
        this.ProfilesCard()
      }

      ListItem() {
        this.ExerciseCard()
      }

      ListItem() {
        this.ResetCard()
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

  @Builder
  IntroCard() {
    Column() {
      Text($r('app.string.adapt_intro'))
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('sys.color.font_secondary'))
      if (!this.model.available) {
        Text($r('app.string.adapt_unavailable'))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('app.color.danger'))
          .margin({ top: 8 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .glassBox()
  }

  @Builder
  ProfilesCard() {
    Column({ space: 14 }) {
      Text($r('app.string.adapt_profiles_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      ForEach(this.model.rows, (row: ProfileRow) => {
        this.ProfileLine(row)
      }, (row: ProfileRow): string => `${row.key}:${row.samples}:${row.meanXmm}:${row.meanYmm}`)
      Divider().strokeWidth(0.5).color($r('app.color.bar_divider'))
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text($r('app.string.adapt_passive'))
            .fontSize(16)
            .fontColor($r('sys.color.font_primary'))
          Text($r('app.string.adapt_passive_note'))
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Toggle({ type: ToggleType.Switch, isOn: this.model.passive })
          .enabled(this.model.available)
          .onChange((on: boolean): void => {
            if (on !== this.model.passive) {
              this.report(this.model.setPassive(on));
            }
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .alignItems(HorizontalAlign.Start)
    .glassBox()
  }

  @Builder
  ProfileLine(row: ProfileRow) {
    Column({ space: 3 }) {
      Row({ space: 8 }) {
        Text(this.profileLabel(row.key))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
        if (row.key === this.currentKey) {
          Text($r('app.string.adapt_profile_current'))
            .fontSize(12)
            .fontColor($r('sys.color.brand'))
        }
      }

      if (row.samples === 0) {
        Text($r('app.string.adapt_profile_empty'))
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
      } else {
        Text($r('app.string.adapt_profile_samples', row.samples))
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
        this.OffsetTexts(row)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Mittlerer Versatz in Millimetern, getrennt nach Richtung. */
  @Builder
  OffsetTexts(row: ProfileRow) {
    Row({ space: 14 }) {
      Text(row.meanXmm >= 0 ? $r('app.string.adapt_x_right', formatMm(row.meanXmm)) :
      $r('app.string.adapt_x_left', formatMm(row.meanXmm)))
        .fontSize(14)
        .fontColor($r('sys.color.font_primary'))
      Text(row.meanYmm >= 0 ? $r('app.string.adapt_y_down', formatMm(row.meanYmm)) :
      $r('app.string.adapt_y_up', formatMm(row.meanYmm)))
        .fontSize(14)
        .fontColor($r('sys.color.font_primary'))
    }
  }

  @Builder
  ExerciseCard() {
    Column({ space: 10 }) {
      Text($r('app.string.adapt_exercise_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      Text($r('app.string.adapt_exercise_body'))
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('sys.color.font_secondary'))
      Row({ space: 6 }) {
        Text($r('app.string.adapt_exercise_for'))
          .fontSize(14)
          .fontColor($r('sys.color.font_secondary'))
        Text(this.profileLabel(this.currentKey))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
      }

      if (!this.fits()) {
        Text($r('app.string.adapt_exercise_narrow'))
          .fontSize(13)
          .lineHeight(18)
          .fontColor($r('app.color.danger'))
      }
      Button($r('app.string.adapt_exercise_start'))
        .type(ButtonType.Capsule)
        .height(44)
        .fontSize(16)
        .fontColor($r('sys.color.font_on_primary'))
        .backgroundColor($r('sys.color.brand'))
        .enabled(this.model.available && this.fits())
        .opacity(this.model.available && this.fits() ? 1 : 0.4)
        .onClick((): void => {
          this.startExercise();
        })
    }
    .alignItems(HorizontalAlign.Start)
    .glassBox()
  }

  @Builder
  ResetCard() {
    Column({ space: 10 }) {
      Text($r('app.string.adapt_reset_title'))
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
      Text($r('app.string.adapt_reset_body'))
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('sys.color.font_secondary'))
      Button($r('app.string.adapt_reset'))
        .type(ButtonType.Capsule)
        .height(44)
        .fontSize(16)
        .fontColor($r('app.color.danger'))
        .backgroundColor($r('app.color.chip_bg'))
        .enabled(this.model.available)
        .onClick((): void => {
          this.confirmReset();
        })
    }
    .alignItems(HorizontalAlign.Start)
    .glassBox()
  }

  // --- Übung ------------------------------------------------------------------------------------

  @Builder
  Exercise() {
    Column() {
      Row() {
        Text($r('app.string.adapt_run_progress', this.model.done, this.model.total))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Button($r('app.string.adapt_cancel'))
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .fontSize(16)
          .onClick((): void => {
            this.model.cancel();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 12, top: this.info.topVp + 8 })

      Row() {
        Progress({ value: this.model.done, total: Math.max(1, this.model.total), type: ProgressType.Linear })
          .color($r('sys.color.brand'))
          .height(6)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 8 })

      Text($r('app.string.adapt_run_hint'))
        .fontSize(22)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_primary'))
        .margin({ top: 28 })

      Blank()

      this.PadView(true, false)
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: this.info.bottomVp + this.pad.metrics.bottomPad })
  }

  /** Die Tastenfläche der Tastatur. Mit interactive nimmt sie Berührungen entgegen (Übung), mit showDots zeigt sie die erwarteten Tastenmitten. */
  @Builder
  PadView(interactive: boolean, showDots: boolean) {
    Stack({ alignContent: Alignment.TopStart }) {
      ForEach(this.allKeys, (key: PlacedKey) => {
        KeyCap({ placed: key, state: this.pad })
      }, (key: PlacedKey): string => key.model.id)

      if (interactive) {
        this.TargetMark(this.model.target)
      }

      if (showDots) {
        ForEach(this.dots, (dot: DotInfo) => {
          Column()
            .width(DOT_SIZE)
            .height(DOT_SIZE)
            .borderRadius(DOT_SIZE / 2)
            .backgroundColor($r('sys.color.brand'))
            .position({ x: dot.x - DOT_SIZE / 2, y: dot.y - DOT_SIZE / 2 })
            .hitTestBehavior(HitTestMode.None)
        }, (dot: DotInfo): string => `${dot.id}:${dot.x}:${dot.y}`)
      }

      if (interactive) {
        Column()
          .width(this.pad.board.width)
          .height(this.pad.board.height)
          .backgroundColor(Color.Transparent)
          .onTouch((event: TouchEvent): void => {
            this.onPadTouch(event);
          })
      }
    }
    .width(this.pad.board.width)
    .height(this.pad.board.height)
  }

  /** Die Taste, die als Nächstes zu tippen ist: Rahmen und leichte Füllung in der Akzentfarbe. */
  @Builder
  TargetMark(key: PlacedKey | undefined) {
    if (key !== undefined) {
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .borderRadius(this.pad.metrics.cornerRadius + 3)
          .backgroundColor($r('sys.color.brand'))
          .opacity(0.22)
        Column()
          .width('100%')
          .height('100%')
          .borderRadius(this.pad.metrics.cornerRadius + 3)
          .borderWidth(2)
          .borderColor($r('sys.color.brand'))
      }
      .width(key.w + 6)
      .height(key.h + 6)
      .position({ x: key.x - 3, y: key.y - 3 })
      .hitTestBehavior(HitTestMode.None)
    }
  }

  // --- Ergebnis ---------------------------------------------------------------------------------

  @Builder
  Result() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 8 }) {
          Text($r('app.string.adapt_result_title'))
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_primary'))
          Row({ space: 6 }) {
            Text($r('app.string.adapt_result_for'))
              .fontSize(14)
              .fontColor($r('sys.color.font_secondary'))
            Text(this.profileLabel(this.model.resultKey))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('sys.color.font_primary'))
          }

          this.ResultNumbers()
          Text($r('app.string.adapt_result_body'))
            .fontSize(14)
            .lineHeight(20)
            .fontColor($r('sys.color.font_secondary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .constraintSize({ maxWidth: 640 })

        this.PadView(false, true)

        Button($r('app.string.adapt_done'))
          .type(ButtonType.Capsule)
          .height(44)
          .width(200)
          .fontSize(16)
          .fontColor($r('sys.color.font_on_primary'))
          .backgroundColor($r('sys.color.brand'))
          .onClick((): void => {
            this.model.closeResult();
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: this.info.topVp + 16, bottom: this.info.bottomVp + 24, left: 20, right: 20 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  ResultNumbers() {
    Column({ space: 3 }) {
      Text($r('app.string.adapt_result_mean'))
        .fontSize(14)
        .fontColor($r('sys.color.font_secondary'))
      ForEach(this.resultRows(), (row: ProfileRow) => {
        Column({ space: 3 }) {
          Text($r('app.string.adapt_profile_samples', row.samples))
            .fontSize(14)
            .fontColor($r('sys.color.font_secondary'))
          this.OffsetTexts(row)
        }
        .alignItems(HorizontalAlign.Start)
      }, (row: ProfileRow): string => `${row.key}:${row.samples}`)
    }
    .alignItems(HorizontalAlign.Start)
  }

  // --- Logik der Seite ------------------------------------------------------------------------------

  /** Die Zeile des gerade gespeicherten Profils (als Liste, damit ForEach sie zeichnen kann). */
  private resultRows(): ProfileRow[] {
    const out: ProfileRow[] = [];
    for (let i = 0; i < this.model.rows.length; i++) {
      if (this.model.rows[i].key === this.model.resultKey) {
        out.push(this.model.rows[i]);
      }
    }
    return out;
  }

  private profileLabel(key: string): Resource {
    if (key === PROFILE_PHONE_PORTRAIT) {
      return $r('app.string.adapt_profile_phone_portrait');
    }
    if (key === PROFILE_TABLET_PORTRAIT) {
      return $r('app.string.adapt_profile_tablet_portrait');
    }
    if (key === PROFILE_TABLET_LANDSCAPE) {
      return $r('app.string.adapt_profile_tablet_landscape');
    }
    return $r('app.string.adapt_profile_phone_landscape');
  }

  /** Ist das Fenster so breit wie die Tastenfläche? Sonst passt sie nicht auf die Seite (Fenstermodus, geteilter Bildschirm). */
  private fits(): boolean {
    return this.areaWidth <= 0 || this.areaWidth + 0.5 >= this.pad.board.width;
  }

  private readScreen(): ScreenSize | undefined {
    try {
      const d: display.Display = display.getDefaultDisplaySync();
      const density: number = d.densityPixels > 0 ? d.densityPixels : 1;
      const widthVp: number = d.width / density;
      const heightVp: number = d.height / density;
      return new ScreenSize(Math.min(widthVp, heightVp), Math.max(widthVp, heightVp), widthVp > heightVp);
    } catch (e) {
      Log.fail(TAG, 'Bildschirmgröße nicht lesbar', e as Error);
      return undefined;
    }
  }

  /** Das Profil dieses Geräts in diesem Moment, ohne die Übungstastatur zu verändern. */
  private liveKey(): string {
    const screen: ScreenSize | undefined = this.readScreen();
    if (screen === undefined) {
      return this.currentKey;
    }
    return profileKeyOf(createMetrics(screen.shortVp, screen.longVp, screen.landscape, 100, 4).tablet,
      screen.landscape);
  }

  /**
   * Stellt die Übungstastatur auf Bildschirm, Tastenhöhe und Zahlenreihe der Tastatur ein. Während der Übung und
   * der Ergebnisansicht bleibt die Tastenfläche unverändert, damit Ziele und Punkte zu den gezeichneten Tasten passen.
   */
  private prepareBoard(): void {
    if (this.model.phase !== ExercisePhase.IDLE) {
      return;
    }
    const screen: ScreenSize | undefined = this.readScreen();
    if (screen === undefined) {
      return;
    }
    this.pad.keyHeight = this.model.keyHeight;
    this.pad.numberRow = this.model.numberRow;
    this.pad.setScreen(screen.shortVp, screen.longVp, screen.landscape);
    this.pad.relayout();
    this.currentKey = this.pad.adaptationKey();
  }

  private startExercise(): void {
    this.prepareBoard();
    this.dots = [];
    if (!this.model.start(this.pad.board, this.currentKey)) {
      this.toast($r('app.string.adapt_toast_failed'));
    }
  }

  private onPadTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      if (this.activeId !== -1) {
        return;
      }
      const list: TouchObject[] = event.changedTouches.length > 0 ? event.changedTouches : event.touches;
      if (list.length === 0) {
        return;
      }
      this.activeId = list[0].id;
      this.downX = list[0].x;
      this.downY = list[0].y;
      const key: PlacedKey | undefined = this.pad.board.hit(list[0].x, list[0].y);
      if (key !== undefined) {
        key.model.pressed = true;
        this.pressed = key;
      }
    } else if (event.type === TouchType.Up) {
      for (let i = 0; i < event.changedTouches.length; i++) {
        if (event.changedTouches[i].id === this.activeId) {
          this.endTouch(true);
          return;
        }
      }
    } else if (event.type === TouchType.Cancel) {
      this.endTouch(false);
    }
  }

  /** Der Finger ist weg: Taste loslassen und, bei einem gültigen Tipp, die Stelle des Aufsetzens zählen. */
  private endTouch(count: boolean): void {
    const pressed: PlacedKey | undefined = this.pressed;
    if (pressed !== undefined) {
      pressed.model.pressed = false;
    }
    this.pressed = undefined;
    this.activeId = -1;
    if (count) {
      this.report(this.model.record(this.downX, this.downY, this.liveKey()));
    }
  }

  private report(notice: AdaptNotice): void {
    switch (notice) {
      case AdaptNotice.SAVED:
        this.dots = this.model.dotsFor(this.pad.board);
        break;
      case AdaptNotice.TOO_FEW:
        this.toast($r('app.string.adapt_toast_few'));
        break;
      case AdaptNotice.SCREEN_CHANGED:
        this.toast($r('app.string.adapt_toast_rotated'));
        break;
      case AdaptNotice.RESET:
        this.toast($r('app.string.adapt_toast_reset'));
        break;
      case AdaptNotice.UNAVAILABLE:
        this.toast($r('app.string.adapt_toast_failed'));
        break;
      default:
        break;
    }
  }

  /** Zurücksetzen erst nach einer Rückfrage. */
  private confirmReset(): void {
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: $r('app.string.adapt_reset_dialog_title'),
        message: $r('app.string.adapt_reset_dialog_message'),
        buttons: [
          { text: $r('app.string.dict_cancel'), color: $r('sys.color.font_primary') },
          { text: $r('app.string.adapt_reset_confirm'), color: $r('app.color.danger') }
        ]
      }).then((result: promptAction.ShowDialogSuccessResponse): void => {
        if (result.index === 1) {
          this.report(this.model.resetAll());
        }
      }).catch((err: BusinessError): void => {
        Log.fail(TAG, 'Rückfrage nicht anzeigbar', err);
      });
    } catch (e) {
      Log.fail(TAG, 'Rückfrage nicht anzeigbar', e as Error);
    }
  }

  private toast(message: Resource): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (e) {
      Log.fail(TAG, 'Hinweis nicht anzeigbar', e as Error);
    }
  }
}
