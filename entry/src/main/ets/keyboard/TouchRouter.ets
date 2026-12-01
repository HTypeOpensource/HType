import { Clock } from '../common/Clock';
import { Haptics } from './Haptics';
import { KeyActions } from './KeyActions';
import { KeyboardState, PopupInfo, PreviewInfo, ShiftMode } from './KeyboardState';
import { Board, PlacedKey } from './layout/Board';
import { applyCase, KeyKind, KeyModel } from './layout/KeyModel';
import { keyAnimSpecOf } from './look/Appearance';
import { Metrics } from './Metrics';
import { GateVerdict, SwipeGate } from './swipe/SwipeGate';
import { analyzeSwipe, SwipeResult } from './swipe/SwipeResult';
import { letterCode } from './touch/TouchEvidence';
import { TouchPoint } from './touch/TouchTrail';
import { Safe } from './guard/Safe';

const LONG_PRESS_MS: number = 340;
/** Hält der Finger so lange auf der Leertaste, beginnt der Cursormodus (wie das Trackpad der iOS-Tastatur); die Sprache wechselt dabei nie. */
const SPACE_HOLD_MS: number = 380;
const REPEAT_FIRST_MS: number = 380;
const REPEAT_SLOW_MS: number = 60;
const REPEAT_FAST_MS: number = 32;
const REPEAT_FAST_AFTER: number = 14;
/** Wie weit der Finger die Rechteckkante der aktuellen Taste verlassen muss, bevor die Nachbartaste übernimmt. */
const SLIDE_MARGIN: number = 3;
/** Beim Loslassen zählt noch die gedrückte Taste, solange der Finger höchstens so weit neben ihr liegt. */
const RELEASE_MARGIN: number = 14;
/** Bewegung, ab der in der Alternativenleiste gewählt wird (vermeidet Wackeln beim Aufpoppen). */
const POPUP_DEAD_ZONE: number = 8;
/** So weit muss der Finger auf der Leertaste waagerecht wandern, bevor er den Cursor bewegt (ein Tippen wackelt weniger). */
const CURSOR_START_VP: number = 16;
/** So weit wandert der Finger je Zeichen, um das der Cursor springt. */
const CURSOR_STEP_VP: number = 13;
/** So weit wandert der Finger senkrecht je Zeile, um die der Cursor springt (größer als das Zittern eines ruhenden Fingers). */
const CURSOR_LINE_VP: number = 26;
/**
 * Teil 75: So weit muss der Finger senkrecht wandern, bevor die erste Zeile eines senkrechten Weges zählt (die weiteren Zeilen
 * danach je CURSOR_LINE_VP). Ein Finger, der beim Wischen oder Loslassen leicht nach unten abrutscht, soll keine „Zeile runter“
 * auslösen: In einer einzeiligen Zeile springt der Cursor dabei ans Textende.
 */
const CURSOR_LINE_START_VP: number = 40;
/** Teil 75: Ein senkrechter Weg zählt nur, wenn die Bewegung mindestens so viel mal weiter senkrecht als waagerecht geht (seit dem letzten Schritt). */
const CURSOR_VERTICAL_DOMINANCE: number = 2;
/** Beim Wandern des Cursors kommt der Tastenimpuls höchstens in diesem Abstand (sonst staut sich die Vibration). */
const CURSOR_TICK_MS: number = 40;
/** So tief (in vp) reicht die Vorschaublase in die gedrückte Taste hinein. */
const PREVIEW_OVERLAP: number = 10;
/**
 * Wisch nach unten auf einer Taste mit Zweitzeichen (Tablet-Layout, wie bei der iPad-Tastatur): mindestens so weit nach unten
 * (vp), nicht viel mehr zur Seite als nach unten (Seitenweg höchstens FLICK_SLANT mal der Weg nach unten) und höchstens so
 * lange unterwegs (ms); sonst bleibt es ein Tippen. Wischen mit drei Buchstaben bleibt davon unberührt.
 */
const FLICK_MIN_VP: number = 18;
const FLICK_SLANT: number = 0.7;
const FLICK_MAX_MS: number = 450;

/** Ein Finger auf der Tastenfläche. */
class Pointer {
  readonly id: number;
  readonly seq: number;
  key: PlacedKey;
  /** Die Taste, auf der der Finger aufgesetzt hat (key wechselt, wenn er auf die Nachbartaste gleitet). */
  readonly origin: PlacedKey;
  /** Uhrzeit des Aufsetzens (Clock.nowMs). */
  readonly downAt: number;
  readonly downX: number;
  readonly downY: number;
  lastX: number;
  lastY: number;
  /** Die Taste hat schon gewirkt (Löschen beim Aufsetzen, Komma lang, vorgezogenes Tippen). */
  committed: boolean = false;
  longTimer: number = -1;
  repeatTimer: number = -1;
  repeats: number = 0;
  options: string[] = [];
  mirrored: boolean = false;
  /** Entscheidet zwischen Tippen und Wischen und sammelt den Pfad; nur bei Fingern, die ein Wischen beginnen dürften. */
  gate: SwipeGate | undefined = undefined;
  /** Der Finger wischt gerade (die Entscheidung ist gefallen). */
  swiping: boolean = false;
  /** Der Finger ist auf der Leertaste aufgesetzt und darf den Cursor bewegen, wenn er waagerecht wandert. */
  onSpace: boolean = false;
  /** Der Finger bewegt gerade den Cursor. */
  cursoring: boolean = false;
  /** Stelle, von der aus die nächsten Zeichenschritte gezählt werden. */
  cursorX: number = 0;
  /** Stelle, von der aus die nächsten Zeilenschritte gezählt werden (folgt dem Finger bei jedem Zeichenschritt: Abrutschen summiert sich nicht auf). */
  cursorY: number = 0;
  /** Teil 75: Der Finger wandert gerade senkrecht (die erste Zeile ist gezählt); die weiteren Zeilen brauchen dann nur CURSOR_LINE_VP. */
  cursorVertical: boolean = false;
  /** Uhrzeit des letzten Tastenimpulses beim Wandern des Cursors. */
  cursorTickAt: number = 0;
  /** Uhrzeit (Date.now), zu der die aktuelle Taste gedrückt gezeichnet wurde; daraus ergibt sich die Mindestdauer der Rückmeldung. */
  pressedAt: number = 0;

  constructor(id: number, seq: number, key: PlacedKey, x: number, y: number) {
    this.id = id;
    this.seq = seq;
    this.key = key;
    this.origin = key;
    this.downAt = Clock.nowMs();
    this.downX = x;
    this.downY = y;
    this.lastX = x;
    this.lastY = y;
  }
}

/**
 * Eine einzige Berührungsfläche für die ganze Tastatur. Der Router ordnet jeden Finger einer Taste zu,
 * verfolgt ihn beim Gleiten, öffnet bei langem Druck die Alternativen und gibt Tipper in der Reihenfolge
 * des Aufsetzens weiter, auch wenn sich Finger überlappen.
 *
 * Mit eingeschaltetem Wischen verfolgt er außerdem jeden einzelnen Finger, der auf einer Buchstabentaste
 * aufsetzt, mit einem SwipeGate. Wird daraus ein Wischen, löst der Finger keine Taste mehr aus; die Spur wird
 * gezeichnet, und beim Loslassen wird der Pfad ausgewertet. Neue Finger werden währenddessen ignoriert.
 */
export class TouchRouter {
  private readonly state: KeyboardState;
  private readonly actions: KeyActions;
  private readonly haptics: Haptics;
  private readonly metrics: Metrics = Metrics.get();
  private pointers: Pointer[] = [];
  private popupOwner: Pointer | undefined = undefined;
  private seq: number = 0;
  /** Der Finger, zu dessen Taste die Vorschaublase gerade gehört; nur sein Loslassen nimmt sie weg (Teil 29). */
  private previewOwner: Pointer | undefined = undefined;
  /** Zeitgeber, der die Blase nach der Mindestdauer ausblendet; -1, wenn keiner läuft. */
  private previewTimer: number = -1;
  /** Tasten, die nach dem Loslassen noch bis zum Ende der Mindestdauer gedrückt gezeichnet bleiben, mit ihrem Zeitgeber. */
  private readonly lingering: Map<KeyModel, number> = new Map<KeyModel, number>();

  constructor(state: KeyboardState, actions: KeyActions, haptics: Haptics) {
    this.state = state;
    this.actions = actions;
    this.haptics = haptics;
  }

  /**
   * Einstieg für alle Berührungen. Ein Fehler beim Verarbeiten (Teil 32) bleibt hier: Er wird gemeldet, und alle Finger, Blasen und
   * Zeitgeber werden verworfen, damit keine Taste gedrückt hängen bleibt. Sonst würde der Fehler bis zum System durchkommen und
   * den Tastaturprozess beenden.
   */
  onTouchEvent(event: TouchEvent): void {
    try {
      this.handleTouch(event);
    } catch (e) {
      Safe.report('Berührung', e as Error);
      Safe.run('Berührung: aufräumen', (): void => {
        this.cancelAll();
      });
    }
  }

  private handleTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      const list: TouchObject[] = event.changedTouches.length > 0 ? event.changedTouches : event.touches;
      for (let i = 0; i < list.length; i++) {
        this.down(list[i]);
      }
    } else if (event.type === TouchType.Move) {
      // Die Uhr wird nur gelesen, wenn ein Finger einen Pfad sammelt.
      const now: number = this.hasGate() ? Clock.nowMs() : 0;
      for (let i = 0; i < event.touches.length; i++) {
        this.move(event.touches[i], now);
      }
    } else if (event.type === TouchType.Up) {
      if (event.changedTouches.length > 0) {
        for (let i = 0; i < event.changedTouches.length; i++) {
          const touch: TouchObject = event.changedTouches[i];
          this.up(touch.id, touch.x, touch.y);
        }
      } else {
        this.releaseMissing(event.touches);
      }
    } else if (event.type === TouchType.Cancel) {
      this.cancelAll();
    }
  }

  /** Alle Finger verwerfen (Layoutwechsel, App-Wechsel, Schnelleinstellungen). */
  cancelAll(): void {
    this.lingering.forEach((timer: number, model: KeyModel): void => {
      clearTimeout(timer);
      model.pressed = false;
    });
    this.lingering.clear();
    this.cancelPreviewTimer();
    this.previewOwner = undefined;
    for (let i = 0; i < this.pointers.length; i++) {
      const p: Pointer = this.pointers[i];
      this.clearTimers(p);
      p.key.model.pressed = false;
      if (p.swiping) {
        this.state.swipeTrail.cancel();
        this.metrics.swipeCounts.aborted++;
      }
    }
    this.pointers = [];
    this.state.cursorDrag = false;
    this.actions.cursorDragEnded();
    this.popupOwner = undefined;
    this.state.preview = undefined;
    this.state.popup = undefined;
  }

  private down(touch: TouchObject): void {
    if (this.find(touch.id) !== undefined || this.state.quickSettingsOpen || this.state.editOpen ||
      this.state.clipboardOpen || this.state.emojiOpen || this.isSwiping()) {
      return;
    }
    const key: PlacedKey | undefined = this.state.board.hit(touch.x, touch.y);
    if (key === undefined) {
      return;
    }
    this.actions.noteTouchDown();
    const alone: boolean = this.pointers.length === 0;
    // Ein zweiter Finger macht aus jeder offenen Entscheidung ein Tippen (zum Beispiel Umschalten + Buchstabe).
    for (let i = 0; i < this.pointers.length; i++) {
      const other: SwipeGate | undefined = this.pointers[i].gate;
      if (other !== undefined) {
        other.cancel();
      }
    }
    if (this.state.swipeInfo !== undefined) {
      this.state.swipeInfo = undefined;
    }
    this.seq++;
    const p: Pointer = new Pointer(touch.id, this.seq, key, touch.x, touch.y);
    if (alone && letterCode(key) >= 0 && this.state.swipeAllowed()) {
      p.gate = new SwipeGate(this.state.board, key, touch.x, touch.y, Clock.nowMs());
    }
    p.onSpace = alone && key.model.kind === KeyKind.SPACE && this.state.spaceCursor && !this.state.emojiSearching;
    this.pointers.push(p);
    this.press(p, key, touch.x, touch.y);
    if (this.state.haptics) {
      this.haptics.tick();
    }
    if (key.model.kind === KeyKind.DELETE) {
      p.committed = true;
      this.deleteKey(p);
      this.startRepeat(p);
    } else {
      this.armKey(p);
    }
  }

  private move(touch: TouchObject, now: number): void {
    const p: Pointer | undefined = this.find(touch.id);
    if (p === undefined) {
      return;
    }
    p.lastX = touch.x;
    p.lastY = touch.y;
    if (p.swiping) {
      this.swipeMove(p, touch.x, touch.y, now);
      return;
    }
    if (this.popupOwner === p) {
      this.updatePopupSelection(p, touch.x);
      return;
    }
    if (p.cursoring) {
      this.cursorMove(p, touch.x, touch.y);
      return;
    }
    if (p.committed) {
      return;
    }
    if (p.onSpace && p.key.model.kind === KeyKind.SPACE && Math.abs(touch.x - p.downX) >= CURSOR_START_VP) {
      this.startCursor(p, touch.x, touch.y);
      return;
    }
    const gate: SwipeGate | undefined = p.gate;
    if (gate !== undefined && this.gateMove(p, gate, touch.x, touch.y, now)) {
      return;
    }
    if (this.flickHint(p, touch.x, touch.y).length > 0) {
      // Ein Wisch nach unten auf einer Taste mit Zweitzeichen: Die Taste bleibt die des Aufsetzens, ohne Vorschaublase des Buchstabens.
      this.clearLongTimer(p);
      this.hidePreview(p, false);
      return;
    }
    const next: PlacedKey | undefined = this.state.board.hit(touch.x, touch.y);
    if (next === undefined || next === p.key) {
      return;
    }
    if (this.isNear(p.key, touch.x, touch.y, SLIDE_MARGIN)) {
      return;
    }
    p.key.model.pressed = false;
    p.key = next;
    this.press(p, next, touch.x, touch.y);
    this.clearLongTimer(p);
    this.armKey(p);
  }

  private up(id: number, x: number, y: number): void {
    const p: Pointer | undefined = this.find(id);
    if (p === undefined) {
      return;
    }
    this.removePointer(p);
    // Nur die Blase der eigenen Taste geht weg: Beim Tippen mit zwei Daumen liegt der nächste Finger oft schon auf seiner
    // Taste, bevor dieser losgelassen hat, und dessen Blase bleibt stehen.
    this.hidePreview(p, true);
    if (p.cursoring) {
      p.cursoring = false;
      this.state.cursorDrag = false;
      this.actions.cursorDragEnded();
      return;
    }
    if (p.swiping) {
      this.finishSwipe(p, x, y);
      return;
    }
    if (this.popupOwner === p) {
      const info: PopupInfo | undefined = this.state.popup;
      this.popupOwner = undefined;
      this.state.popup = undefined;
      if (info !== undefined && info.selected >= 0 && info.selected < info.options.length) {
        this.commitEarlier(p);
        this.commitAlternative(info.options[info.selected]);
      }
      return;
    }
    if (p.committed) {
      return;
    }
    const hint: string = this.flickHint(p, x, y);
    if (hint.length > 0) {
      this.commitEarlier(p);
      this.commitAlternative(hint);
      return;
    }
    if (p.gate !== undefined && p.gate.armed) {
      this.metrics.swipeCounts.slides++;
    }
    let key: PlacedKey = p.key;
    if (!this.isNear(key, x, y, RELEASE_MARGIN)) {
      const under: PlacedKey | undefined = this.state.board.hit(x, y);
      if (under !== undefined) {
        key = under;
      }
    }
    this.commitEarlier(p);
    this.tap(key.model, this.pointFor(p, key, x, y));
  }

  /**
   * Das Zweitzeichen, das dieser Finger mit einem kurzen Wisch nach unten von der Taste des Aufsetzens schreibt; leer, wenn
   * die Taste keines hat oder die Bewegung kein solcher Wisch ist (zu kurz, zu schräg, zu langsam oder schon ein Wischen).
   */
  private flickHint(p: Pointer, x: number, y: number): string {
    const model: KeyModel = p.origin.model;
    if (model.kind !== KeyKind.CHAR || model.hint.length === 0 || p.swiping || p.cursoring || this.popupOwner === p) {
      return '';
    }
    const down: number = y - p.downY;
    if (down < FLICK_MIN_VP || Math.abs(x - p.downX) > down * FLICK_SLANT) {
      return '';
    }
    return Clock.nowMs() - p.downAt <= FLICK_MAX_MS ? model.hint : '';
  }

  /** Meldet „Finger angehoben“, falls die Plattform nur die verbleibenden Finger liefert. */
  private releaseMissing(remaining: TouchObject[]): void {
    const lifted: Pointer[] = [];
    for (let i = 0; i < this.pointers.length; i++) {
      let present: boolean = false;
      for (let j = 0; j < remaining.length; j++) {
        if (remaining[j].id === this.pointers[i].id) {
          present = true;
        }
      }
      if (!present) {
        lifted.push(this.pointers[i]);
      }
    }
    for (let i = 0; i < lifted.length; i++) {
      this.up(lifted[i].id, lifted[i].lastX, lifted[i].lastY);
    }
  }

  /** Taste scharfstellen: Vorschau zeigen und bei Tasten mit Alternativen den Langdruck-Zeitgeber starten. */
  private armKey(p: Pointer): void {
    const model = p.key.model;
    this.showPreview(p);
    // Ein Finger, der unterwegs ist (mögliches Wischen), öffnet keine Alternativenleiste mehr.
    const moving: boolean = p.gate !== undefined && p.gate.armed;
    // Auf der Leertaste bedeutet langes Halten den Cursormodus; ist er ausgeschaltet oder gilt ein zweiter Finger, bleibt es ein Leerzeichen.
    const spaceHold: boolean = model.kind === KeyKind.SPACE && p.onSpace;
    if (!moving && ((model.kind === KeyKind.CHAR && model.popup.length > 0) || spaceHold)) {
      p.longTimer = Safe.later('Langer Druck', (): void => {
        p.longTimer = -1;
        this.onLongPress(p);
      }, spaceHold ? SPACE_HOLD_MS : LONG_PRESS_MS);
    }
  }

  private onLongPress(p: Pointer): void {
    if (this.pointers.indexOf(p) < 0 || p.committed) {
      return;
    }
    if (p.key.model.opensEmoji && !this.state.emojiSearching && this.state.emojiAllowed()) {
      // Komma: langer Druck öffnet die Emoji-Ebene; das Loslassen danach löst keine Taste mehr aus.
      p.committed = true;
      p.key.model.pressed = false;
      this.hidePreview(p, false);
      if (this.state.haptics) {
        this.haptics.tick();
      }
      this.actions.openEmoji(true);
      return;
    }
    if (p.key.model.kind === KeyKind.SPACE) {
      // Halten bewegt nur den Cursor; die Sprache wechselt die Tastatur auf diesem Weg nie.
      this.startCursor(p, p.lastX, p.lastY);
      return;
    }
    this.openPopup(p);
  }

  private showPreview(p: Pointer): void {
    const model = p.key.model;
    if (!this.state.keyPreview || model.kind !== KeyKind.CHAR || model.label.length > 2 ||
      (p.gate !== undefined && p.gate.armed)) {
      // Diese Taste hat keine Blase. Die Blase eines anderen Fingers bleibt stehen.
      this.hidePreview(p, false);
      return;
    }
    const m = this.state.metrics;
    const key: PlacedKey = p.key;
    const width: number = Math.max(key.w + 14, 46);
    let x: number = m.boardLeft + key.x + key.w / 2 - width / 2;
    x = Math.min(m.widthVp - width - 2, Math.max(2, x));
    const originY: number = m.barHeight + m.topPad;
    // Wie bei iOS reicht die Blase ein Stück in die Taste hinein und wird mit ihr zu einer Fläche; oben darf sie nicht
    // höher liegen als das Panelfenster, das über seiner Oberkante abschneidet.
    const bottom: number = key.y + PREVIEW_OVERLAP;
    const y: number = Math.max(3 - originY, key.y - key.h);
    const info: PreviewInfo = new PreviewInfo(this.state.caseText(model.label), x, y, width, bottom - y,
      m.boardLeft + key.x, key.y, key.w, key.h);
    this.cancelPreviewTimer();
    this.previewOwner = p;
    this.state.previewLast = info;
    this.state.preview = info;
  }

  /**
   * Nimmt die Blase weg, wenn sie zur Taste dieses Fingers gehört. Mit „soft“ (Loslassen nach einem Tippen) bleibt sie bis zum
   * Ende der Mindestdauer der Tastenanimation stehen; kommt vorher die Blase einer anderen Taste, ersetzt die sie ohnehin.
   */
  private hidePreview(p: Pointer, soft: boolean): void {
    if (this.previewOwner !== p) {
      if (this.previewOwner === undefined && this.previewTimer === -1 && this.state.preview !== undefined) {
        this.state.preview = undefined;
      }
      return;
    }
    this.previewOwner = undefined;
    this.cancelPreviewTimer();
    // Nach dem Wegnehmen steht die Blase noch bubbleLingerMs (Verweilen der Ebene, siehe PreviewLayer): Das gehört zur Mindestdauer.
    const left: number = soft ? this.holdLeft(p, keyAnimSpecOf(this.state.keyAnimation).bubbleLingerMs) : 0;
    if (left <= 0) {
      this.state.preview = undefined;
      return;
    }
    this.previewTimer = Safe.later('Vorschau ausblenden', (): void => {
      this.previewTimer = -1;
      if (this.previewOwner === undefined) {
        this.state.preview = undefined;
      }
    }, left);
  }

  private cancelPreviewTimer(): void {
    if (this.previewTimer !== -1) {
      clearTimeout(this.previewTimer);
      this.previewTimer = -1;
    }
  }

  /** Zeichnet die Taste gedrückt (mit der Berührungsstelle für die Welle) und merkt den Zeitpunkt. */
  private press(p: Pointer, key: PlacedKey, x: number, y: number): void {
    const model: KeyModel = key.model;
    const waiting: number | undefined = this.lingering.get(model);
    if (waiting !== undefined) {
      clearTimeout(waiting);
      this.lingering.delete(model);
    }
    model.pressX = x - key.x;
    model.pressY = y - key.y;
    model.pressed = true;
    p.pressedAt = Date.now();
  }

  /**
   * So viele Millisekunden fehlen der Taste dieses Fingers noch bis zur Mindestdauer ihrer Rückmeldung (0: keine). Die Zeit
   * zählt ab dem Aufsetzen; „later“ ist, was danach ohnehin noch folgt (bei der Blase das Verweilen) und deshalb nicht zusätzlich
   * gewartet wird.
   */
  private holdLeft(p: Pointer, later: number = 0): number {
    const hold: number = keyAnimSpecOf(this.state.keyAnimation).holdMs;
    if (hold <= 0 || p.pressedAt <= 0) {
      return 0;
    }
    const left: number = hold - later - (Date.now() - p.pressedAt);
    return left > 0 ? Math.min(hold, left) : 0;
  }

  /** Hält ein anderer Finger dieselbe Taste noch gedrückt? Dann bleibt sie gedrückt gezeichnet. */
  private heldByAnother(p: Pointer, model: KeyModel): boolean {
    for (let i = 0; i < this.pointers.length; i++) {
      if (this.pointers[i] !== p && this.pointers[i].key.model === model) {
        return true;
      }
    }
    return false;
  }

  /**
   * Nimmt den Gedrückt-Zustand der Taste nach einem Tippen zurück, frühestens nach der Mindestdauer: Ein sehr kurzes Tippen
   * bleibt so lange sichtbar, wie die Animation braucht, um überhaupt aufzufallen. Die Taste selbst hat längst gewirkt; nur
   * das Zeichnen läuft nach.
   */
  private releaseSoft(p: Pointer): void {
    const model: KeyModel = p.key.model;
    if (!model.pressed || this.heldByAnother(p, model)) {
      return;
    }
    const left: number = this.holdLeft(p);
    if (left <= 0) {
      model.pressed = false;
      return;
    }
    const waiting: number | undefined = this.lingering.get(model);
    if (waiting !== undefined) {
      clearTimeout(waiting);
    }
    this.lingering.set(model, Safe.later('Taste loslassen', (): void => {
      this.lingering.delete(model);
      if (!this.heldByAnother(p, model)) {
        model.pressed = false;
      }
    }, left));
  }

  private openPopup(p: Pointer): void {
    const m = this.state.metrics;
    const key: PlacedKey = p.key;
    const upper: boolean = this.state.shift !== ShiftMode.OFF;
    const options: string[] = [];
    for (let i = 0; i < key.model.popup.length; i++) {
      options.push(applyCase(key.model.popup[i], upper));
    }
    const count: number = options.length;
    const cell: number = m.popupCellWidth;
    const total: number = count * cell;
    const center: number = m.boardLeft + key.x + key.w / 2;
    let left: number = center - cell / 2;
    let mirrored: boolean = false;
    if (left + total > m.widthVp - 4) {
      // Passt rechts nicht mehr hin: nach links wachsen lassen, die erste Alternative bleibt über der Taste.
      left = center + cell / 2 - total;
      mirrored = true;
      options.reverse();
    }
    left = Math.max(4, left);
    const originY: number = m.barHeight + m.topPad;
    const top: number = Math.max(4 - originY, key.y - key.h - 8);
    const selected: number = mirrored ? count - 1 : 0;
    p.options = options;
    p.mirrored = mirrored;
    this.popupOwner = p;
    this.hidePreview(p, false);
    this.state.popup = new PopupInfo(options, selected, left, top, cell, key.h + 6);
    if (this.state.haptics) {
      this.haptics.tick();
    }
  }

  private updatePopupSelection(p: Pointer, x: number): void {
    const info: PopupInfo | undefined = this.state.popup;
    if (info === undefined) {
      return;
    }
    const count: number = info.options.length;
    let index: number = p.mirrored ? count - 1 : 0;
    if (Math.abs(x - p.downX) >= POPUP_DEAD_ZONE) {
      const panelX: number = x + this.state.metrics.boardLeft;
      index = Math.floor((panelX - info.left) / info.cellWidth);
      index = Math.min(count - 1, Math.max(0, index));
    }
    if (index !== info.selected) {
      this.state.popup = new PopupInfo(info.options, index, info.left, info.top, info.cellWidth, info.height);
      if (this.state.haptics) {
        this.haptics.tick();
      }
    }
  }

  /**
   * Hebt ein Finger an, während früher aufgesetzte Finger noch unten sind, werden deren Tasten zuerst
   * ausgelöst. So bleibt die Reihenfolge der Buchstaben die des Aufsetzens, und Umschalten + Buchstabe
   * mit zwei Fingern wirkt wie erwartet.
   */
  private commitEarlier(p: Pointer): void {
    for (let i = 0; i < this.pointers.length; i++) {
      const q: Pointer = this.pointers[i];
      if (q.seq >= p.seq || q.committed || q.options.length > 0 || this.popupOwner === q) {
        continue;
      }
      const kind: KeyKind = q.key.model.kind;
      if (kind === KeyKind.CHAR || kind === KeyKind.SPACE || kind === KeyKind.SHIFT || kind === KeyKind.CAPS ||
        kind === KeyKind.ENTER) {
        q.committed = true;
        this.clearLongTimer(q);
        this.tap(q.key.model, this.pointFor(q, q.key, q.lastX, q.lastY));
      }
    }
  }

  /**
   * Der Berührungspunkt für das Tippmodell: die Stelle, an der der Finger aufsetzte, solange sie zur ausgelösten
   * Taste gehört; sonst (der Finger ist auf eine andere Taste geglitten) die Stelle beim Anheben.
   */
  private pointFor(p: Pointer, key: PlacedKey, releaseX: number, releaseY: number): TouchPoint {
    const board: Board = this.state.board;
    if (board.hit(p.downX, p.downY) === key) {
      return new TouchPoint(p.downX, p.downY, key, board);
    }
    return new TouchPoint(releaseX, releaseY, key, board);
  }

  /**
   * Löst eine Taste aus und misst, wie lange der Tastencode dafür braucht (ohne Vorschläge und Zeichnen).
   * Das Overlay des Tippmodells wird danach aktualisiert und zählt nicht zur Messung.
   */
  private tap(model: KeyModel, point: TouchPoint): void {
    this.metrics.swipeCounts.taps++;
    const started: number = Clock.nowMs();
    this.actions.tapKey(model, point);
    const spent: number = Clock.nowMs() - started;
    this.metrics.keyReaction.add(spent);
    if (model.kind === KeyKind.SPACE) {
      this.metrics.spaceReaction.add(spent);
    }
    this.actions.showTouch(point);
  }

  private deleteKey(p: Pointer): void {
    const started: number = Clock.nowMs();
    this.actions.backspace();
    this.metrics.keyReaction.add(Clock.nowMs() - started);
    this.actions.showTouch(this.pointFor(p, p.key, p.downX, p.downY));
  }

  private commitAlternative(text: string): void {
    const started: number = Clock.nowMs();
    this.actions.commitChar(text);
    this.metrics.keyReaction.add(Clock.nowMs() - started);
  }

  /** Läuft irgendwo ein Wischen? Dann bleiben neue Finger unbeachtet. */
  private isSwiping(): boolean {
    for (let i = 0; i < this.pointers.length; i++) {
      if (this.pointers[i].swiping) {
        return true;
      }
    }
    return false;
  }

  private hasGate(): boolean {
    for (let i = 0; i < this.pointers.length; i++) {
      if (this.pointers[i].gate !== undefined) {
        return true;
      }
    }
    return false;
  }

  /**
   * Speist einen Berührungspunkt in die Entscheidung zwischen Tippen und Wischen. Ergebnis: wahr, wenn der Finger
   * jetzt wischt (dann ist die Bewegung erledigt); sonst läuft die gewohnte Verarbeitung des Gleitens weiter.
   */
  private gateMove(p: Pointer, gate: SwipeGate, x: number, y: number, now: number): boolean {
    const wasArmed: boolean = gate.armed;
    const verdict: GateVerdict = gate.move(x, y, now);
    if (!wasArmed && gate.armed) {
      // Der Finger ist unterwegs: kein Langdruck und keine Tastenvorschau mehr.
      this.clearLongTimer(p);
      this.hidePreview(p, false);
    }
    if (verdict !== GateVerdict.SWIPE) {
      return false;
    }
    p.swiping = true;
    p.committed = true;
    this.clearTimers(p);
    p.key.model.pressed = false;
    this.hidePreview(p, false);
    this.state.swipeTrail.begin(gate.path);
    return true;
  }

  private swipeMove(p: Pointer, x: number, y: number, now: number): void {
    const gate: SwipeGate | undefined = p.gate;
    if (gate === undefined) {
      return;
    }
    if (gate.move(x, y, now) === GateVerdict.ABORTED) {
      // Zu lang für ein Wort: Spur weg, nichts eingefügt. Der Finger bleibt bis zum Loslassen ohne Wirkung.
      p.swiping = false;
      p.gate = undefined;
      this.state.swipeTrail.cancel();
      this.metrics.swipeCounts.aborted++;
      return;
    }
    this.state.swipeTrail.add(x, y);
  }

  /** Der wischende Finger ist oben: Pfad auswerten, Spur ausblenden, Ergebnis weitergeben. */
  private finishSwipe(p: Pointer, x: number, y: number): void {
    const gate: SwipeGate | undefined = p.gate;
    p.gate = undefined;
    p.swiping = false;
    if (gate === undefined) {
      return;
    }
    const started: number = Clock.nowMs();
    gate.path.add(x, y, started);
    const result: SwipeResult = analyzeSwipe(gate.path, this.state.board);
    const analysed: number = Clock.nowMs() - started;
    this.state.swipeTrail.release();
    this.metrics.swipeCounts.swipes++;
    this.actions.onSwipe(result, analysed);
    this.metrics.swipeFinish.add(Clock.nowMs() - started);
  }

  /**
   * Der Finger beginnt auf der Leertaste den Cursor zu bewegen (er wandert waagerecht oder hält lange): ab jetzt schreibt die
   * Leertaste nichts mehr. Die Entfernung bis hierher zählt nicht mit, der Cursor folgt erst dem weiteren Weg.
   */
  private startCursor(p: Pointer, x: number, y: number): void {
    p.cursoring = true;
    p.committed = true;
    p.cursorX = x;
    p.cursorY = y;
    p.cursorVertical = false;
    this.clearTimers(p);
    p.key.model.pressed = false;
    this.hidePreview(p, false);
    this.state.cursorDrag = true;
    if (this.state.haptics) {
      this.haptics.tick();
    }
  }

  /**
   * Je CURSOR_STEP_VP Weg springt der Cursor um ein Zeichen, je CURSOR_LINE_VP senkrecht um eine Zeile. In Feldern, die die
   * Cursorschritte langsam anwenden (EasyAbroad, Droitong), ist die Strecke länger (Faktor aus dem CursorPilot), damit der Cursor
   * dem Finger folgen kann, statt dass der Finger weit vorausläuft und der Rest verfällt.
   */
  private cursorMove(p: Pointer, x: number, y: number): void {
    const gear: number = this.actions.cursorGearing();
    const stepVp: number = CURSOR_STEP_VP * gear;
    const lineVp: number = CURSOR_LINE_VP * gear;
    const dx: number = x - p.cursorX;
    const dy: number = y - p.cursorY;
    const steps: number = Math.trunc(dx / stepVp);
    // Teil 75: Die erste Zeile eines senkrechten Weges braucht den größeren Weg, und der Finger muss überwiegend senkrecht wandern.
    // Vorher zählte der senkrechte Weg seit dem Start des Wischens: Wer beim Wischen oder Loslassen nur etwa 4 mm nach unten
    // abrutschte, löste „Zeile runter“ aus, und in einer einzeiligen Zeile sprang der Cursor ans Textende.
    const startVp: number = p.cursorVertical ? lineVp : Math.max(lineVp, CURSOR_LINE_START_VP * gear);
    const mostlyVertical: boolean = Math.abs(dy) >= CURSOR_VERTICAL_DOMINANCE * Math.abs(dx);
    const lines: number = mostlyVertical && Math.abs(dy) >= startVp ? Math.trunc(dy / lineVp) : 0;
    if (steps === 0 && lines === 0) {
      return;
    }
    if (lines !== 0) {
      // Nach oben (kleineres y) wandert der Cursor in die Zeile davor.
      p.cursorY += lines * lineVp;
      p.cursorX = x;
      p.cursorVertical = true;
      this.actions.dragCursorLines(lines);
    } else {
      p.cursorX += steps * stepVp;
      // Der Weg nach unten oder oben beginnt nach jedem Zeichenschritt von vorn.
      p.cursorY = y;
      p.cursorVertical = false;
      this.actions.dragCursor(steps);
    }
    if (this.state.haptics) {
      const now: number = Clock.nowMs();
      if (now - p.cursorTickAt >= CURSOR_TICK_MS) {
        p.cursorTickAt = now;
        this.haptics.tick();
      }
    }
  }

  private startRepeat(p: Pointer): void {
    p.repeats = 0;
    p.repeatTimer = Safe.later('Tastenwiederholung', (): void => {
      this.repeatTick(p);
    }, REPEAT_FIRST_MS);
  }

  private repeatTick(p: Pointer): void {
    if (this.pointers.indexOf(p) < 0) {
      return;
    }
    this.actions.backspace();
    p.repeats++;
    const delay: number = p.repeats >= REPEAT_FAST_AFTER ? REPEAT_FAST_MS : REPEAT_SLOW_MS;
    p.repeatTimer = Safe.later('Tastenwiederholung', (): void => {
      this.repeatTick(p);
    }, delay);
  }

  private removePointer(p: Pointer): void {
    const index: number = this.pointers.indexOf(p);
    if (index >= 0) {
      this.pointers.splice(index, 1);
    }
    this.clearTimers(p);
    this.releaseSoft(p);
  }

  private clearLongTimer(p: Pointer): void {
    if (p.longTimer !== -1) {
      clearTimeout(p.longTimer);
      p.longTimer = -1;
    }
  }

  private clearTimers(p: Pointer): void {
    this.clearLongTimer(p);
    if (p.repeatTimer !== -1) {
      clearTimeout(p.repeatTimer);
      p.repeatTimer = -1;
    }
  }

  private find(id: number): Pointer | undefined {
    for (let i = 0; i < this.pointers.length; i++) {
      if (this.pointers[i].id === id) {
        return this.pointers[i];
      }
    }
    return undefined;
  }

  /** Liegt der Punkt in der Taste, erweitert um den Rand? */
  private isNear(key: PlacedKey, x: number, y: number, margin: number): boolean {
    return x >= key.x - margin && x <= key.x + key.w + margin && y >= key.y - margin && y <= key.y + key.h + margin;
  }
}
