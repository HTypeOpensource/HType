import { KeyboardState } from '../KeyboardState';
import { SwipeTrail } from '../swipe/SwipeTrail';
import { TRAIL_STEPS, TrailRun, trailRuns } from '../swipe/TrailRuns';

/** Strichbreite (vp) am Ende des Schweifs und direkt am Finger. */
const TAIL_WIDTH: number = 1.5;
const HEAD_WIDTH: number = 6;
/** Die drei Lagen der Glas-Spur von außen nach innen: Breite (Faktor), Deckkraft (Faktor) und Farbe (RGB). */
const LAYER_SCALE: number[] = [2.8, 1.25, 0.45];
const LAYER_ALPHA: number[] = [0.14, 0.55, 0.8];
const LAYER_RGB: string[] = ['52, 120, 246', '52, 120, 246', '255, 255, 255'];
/** Dauer des Ausblendens nach dem Loslassen in Millisekunden. */
const FADE_MS: number = 320;

/**
 * Die Spur beim Wischen: ein weicher, nach hinten schmaler und durchsichtiger werdender Schweif hinter dem Finger,
 * gezeichnet auf einem Canvas über der ganzen Tastatur. Er reagiert nicht auf Berührung (HitTestMode.None).
 * Nach dem Loslassen blendet er sanft aus.
 *
 * Der Canvas zeichnet bei jedem Berührungspunkt neu, deshalb läuft die Aktualisierung über die Rückrufe der Spur
 * (SwipeTrail) und nicht über Zustandsfelder; nur die Deckkraft zum Ausblenden ist ein Zustand. Die Farben sind in
 * Hell und Dunkel gleich (ein mittleres Blau mit weißem Kern), sie müssen auf hellen und dunklen Tasten stehen.
 * „originY“ ist der obere Rand der Tastenfläche; die Punkte der Spur liegen in Koordinaten der Tastenfläche.
 */
@ComponentV2
export struct SwipeLayer {
  @Require @Param state: KeyboardState;
  @Require @Param originY: number;
  @Local fade: number = 1;

  private readonly settings: RenderingContextSettings = new RenderingContextSettings(true);
  private readonly ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;

  aboutToAppear(): void {
    const trail: SwipeTrail = this.state.swipeTrail;
    trail.onChange = (): void => {
      this.draw();
    };
    trail.onBegin = (): void => {
      this.showAtOnce();
    };
    trail.onRelease = (): void => {
      this.fadeOut();
    };
  }

  aboutToDisappear(): void {
    const trail: SwipeTrail = this.state.swipeTrail;
    trail.onChange = undefined;
    trail.onBegin = undefined;
    trail.onRelease = undefined;
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .opacity(this.fade)
      .hitTestBehavior(HitTestMode.None)
      .onReady((): void => {
        this.ready = true;
        this.draw();
      })
  }

  /** Eine neue Spur beginnt: sofort voll sichtbar (ein noch laufendes Ausblenden endet). */
  private showAtOnce(): void {
    if (this.fade === 1) {
      return;
    }
    this.getUIContext().animateTo({ duration: 0 }, (): void => {
      this.fade = 1;
    });
  }

  /** Der Finger ist oben: ausblenden und danach die Spur löschen, falls inzwischen keine neue begonnen hat. */
  private fadeOut(): void {
    const trail: SwipeTrail = this.state.swipeTrail;
    const token: number = trail.token;
    this.getUIContext().animateTo({
      duration: FADE_MS,
      curve: Curve.EaseOut,
      onFinish: (): void => {
        if (trail.token === token) {
          trail.clear();
        }
      }
    }, (): void => {
      this.fade = 0;
    });
  }

  /** Zeichnet die ganze Spur neu: von hinten (schmal, durchsichtig) nach vorn (breit, deckend). */
  private draw(): void {
    if (!this.ready) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.ctx;
    ctx.clearRect(0, 0, ctx.width, ctx.height);
    const trail: SwipeTrail = this.state.swipeTrail;
    const count: number = trail.size();
    if (count < 2) {
      return;
    }
    const toHead: number[] = trail.distancesToHead();
    const offsetX: number = this.state.metrics.boardLeft;
    const offsetY: number = this.originY;
    ctx.lineCap = 'butt';
    ctx.lineJoin = 'round';

    // Stücke gleicher Stufe werden in einem Zug gezeichnet, von hinten nach vorn.
    const runs: TrailRun[] = trailRuns(toHead);
    for (let r: number = 0; r < runs.length; r++) {
      this.strokeRun(trail, runs[r], offsetX, offsetY);
    }

    // Ein weicher Punkt am Finger rundet den Anfang der Spur ab.
    const headX: number = offsetX + trail.x(count - 1);
    const headY: number = offsetY + trail.y(count - 1);
    ctx.beginPath();
    ctx.arc(headX, headY, HEAD_WIDTH * 0.75, 0, Math.PI * 2);
    ctx.fillStyle = `rgba(52, 120, 246, ${LAYER_ALPHA[1].toFixed(2)})`;
    ctx.fill();
    ctx.beginPath();
    ctx.arc(headX, headY, HEAD_WIDTH * 0.3, 0, Math.PI * 2);
    ctx.fillStyle = `rgba(255, 255, 255, ${LAYER_ALPHA[2].toFixed(2)})`;
    ctx.fill();
  }

  /** Zeichnet ein Stück der Spur als einen Zug in drei Lagen. */
  private strokeRun(trail: SwipeTrail, run: TrailRun, offsetX: number, offsetY: number): void {
    const k: number = (run.step + 0.5) / TRAIL_STEPS;
    const width: number = TAIL_WIDTH + (HEAD_WIDTH - TAIL_WIDTH) * k;
    const alpha: number = Math.pow(k, 1.5);
    const ctx: CanvasRenderingContext2D = this.ctx;
    for (let layer: number = 0; layer < LAYER_SCALE.length; layer++) {
      ctx.beginPath();
      ctx.moveTo(offsetX + trail.x(run.first), offsetY + trail.y(run.first));
      for (let i: number = run.first + 1; i <= run.last; i++) {
        ctx.lineTo(offsetX + trail.x(i), offsetY + trail.y(i));
      }
      ctx.lineWidth = width * LAYER_SCALE[layer];
      ctx.strokeStyle = `rgba(${LAYER_RGB[layer]}, ${(alpha * LAYER_ALPHA[layer]).toFixed(3)})`;
      ctx.stroke();
    }
  }
}
