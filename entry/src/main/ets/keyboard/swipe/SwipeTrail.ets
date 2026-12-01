import { SwipePath } from './SwipePath';

/** Länge des sichtbaren Schweifs hinter dem Finger in vp; ältere Punkte fallen heraus. */
export const TRAIL_LENGTH: number = 240;
/** So viele Punkte hält der Schweif höchstens. */
const MAX_POINTS: number = 400;
/** Ein Punkt, der näher als dieser Abstand (vp) am letzten liegt, ändert die Linie nicht und wird nicht aufgenommen. */
const MIN_STEP: number = 1;

/**
 * Die sichtbare Spur eines Wischens: die letzten TRAIL_LENGTH vp des Pfads in Koordinaten der Tastenfläche.
 * Die Oberfläche (SwipeLayer) zeichnet sie auf einem Canvas. Statt über den Zustand der Oberfläche läuft die
 * Aktualisierung über Rückrufe, weil jede Berührung eine Neuzeichnung braucht und das über Zustandsfelder nur
 * unnötig Arbeit machen würde.
 */
export class SwipeTrail {
  /** Die Spur hat sich geändert (Punkt dazu, gelöscht): neu zeichnen. */
  onChange: (() => void) | undefined = undefined;
  /** Eine neue Spur beginnt: sichtbar machen. */
  onBegin: (() => void) | undefined = undefined;
  /** Der Finger wurde angehoben: sanft ausblenden und danach clear() rufen, wenn token noch gilt. */
  onRelease: (() => void) | undefined = undefined;
  /** Zählt jede neue Spur, damit ein verspätetes Ausblenden eine neuere nicht löscht. */
  token: number = 0;

  private xs: number[] = [];
  private ys: number[] = [];
  private total: number = 0;

  size(): number {
    return this.xs.length;
  }

  x(index: number): number {
    return this.xs[index];
  }

  y(index: number): number {
    return this.ys[index];
  }

  /** Beginnt eine neue Spur mit den Punkten, die der Pfad bis jetzt hat. */
  begin(path: SwipePath): void {
    this.xs = [];
    this.ys = [];
    this.total = 0;
    this.token++;
    if (this.onBegin !== undefined) {
      this.onBegin();
    }
    for (let i: number = 0; i < path.size(); i++) {
      this.push(path.x(i), path.y(i));
    }
    this.changed();
  }

  /** Hängt einen Punkt an. */
  add(x: number, y: number): void {
    this.push(x, y);
    this.changed();
  }

  /** Der Finger ist oben: Die Spur bleibt stehen und blendet aus. */
  release(): void {
    if (this.xs.length === 0) {
      return;
    }
    if (this.onRelease !== undefined) {
      this.onRelease();
    } else {
      this.clear();
    }
  }

  /** Das Wischen wurde abgebrochen: Die Spur verschwindet sofort. */
  cancel(): void {
    this.token++;
    this.clear();
  }

  clear(): void {
    if (this.xs.length === 0) {
      return;
    }
    this.xs = [];
    this.ys = [];
    this.total = 0;
    this.changed();
  }

  /** Für jeden Punkt der Weg bis zum neuesten Punkt (der neueste hat 0), in vp. */
  distancesToHead(): number[] {
    const n: number = this.xs.length;
    const out: number[] = [];
    for (let i: number = 0; i < n; i++) {
      out.push(0);
    }
    for (let i: number = n - 2; i >= 0; i--) {
      const dx: number = this.xs[i + 1] - this.xs[i];
      const dy: number = this.ys[i + 1] - this.ys[i];
      out[i] = out[i + 1] + Math.sqrt(dx * dx + dy * dy);
    }
    return out;
  }

  private push(x: number, y: number): void {
    const n: number = this.xs.length;
    if (n > 0) {
      const dx: number = x - this.xs[n - 1];
      const dy: number = y - this.ys[n - 1];
      const d: number = Math.sqrt(dx * dx + dy * dy);
      if (d < MIN_STEP) {
        return;
      }
      this.total += d;
    }
    this.xs.push(x);
    this.ys.push(y);
    while (this.xs.length > 2 && (this.total > TRAIL_LENGTH || this.xs.length > MAX_POINTS)) {
      const dx: number = this.xs[1] - this.xs[0];
      const dy: number = this.ys[1] - this.ys[0];
      this.total -= Math.sqrt(dx * dx + dy * dy);
      this.xs.shift();
      this.ys.shift();
    }
  }

  private changed(): void {
    if (this.onChange !== undefined) {
      this.onChange();
    }
  }
}
