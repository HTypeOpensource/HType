/** So viele Punkte hat der abgetastete Pfad; mit gleich langen Idealpfaden lässt er sich punktweise vergleichen. */
export const RESAMPLE_COUNT: number = 64;
/** Ein neuer Rohpunkt, der näher als dieser Abstand (vp) am letzten liegt, ist Zittern und wird nicht aufgenommen. */
export const MIN_SPACING: number = 1.5;
/** So viele Rohpunkte nimmt ein Pfad höchstens auf (bei 60 bis 120 Berührungen je Sekunde einige Sekunden). */
export const MAX_RAW_POINTS: number = 600;
/** Wie oft der Pfad mit den Gewichten 1-2-1 geglättet wird (bei festem Punktabstand, also unabhängig vom Tempo). */
export const SMOOTH_PASSES: number = 3;
/** Abstand der Punkte (vp), in dem der Pfad vor dem Glätten neu abgetastet wird. */
export const DENSE_SPACING: number = 3;
/** So viele Punkte hat der dicht abgetastete Pfad höchstens (begrenzt den Rechenaufwand bei sehr langen Wischern). */
export const DENSE_MAX: number = 400;

/** Ein in gleichen Abständen abgetasteter Pfad. Alle Koordinaten in vp auf der Tastenfläche. */
export class ResampledPath {
  readonly xs: number[];
  readonly ys: number[];
  /** Länge des geglätteten Pfads in vp. */
  readonly length: number;

  constructor(xs: number[], ys: number[], length: number) {
    this.xs = xs;
    this.ys = ys;
    this.length = length;
  }
}

/** Ein Durchgang der Glättung: jeder innere Punkt wird zu (vorher + 2 · selbst + nachher) / 4, die Enden bleiben. */
function smoothOnce(px: number[], py: number[]): void {
  const n: number = px.length;
  if (n < 3) {
    return;
  }
  let prevX: number = px[0];
  let prevY: number = py[0];
  for (let i: number = 1; i < n - 1; i++) {
    const curX: number = px[i];
    const curY: number = py[i];
    px[i] = (prevX + 2 * curX + px[i + 1]) / 4;
    py[i] = (prevY + 2 * curY + py[i + 1]) / 4;
    prevX = curX;
    prevY = curY;
  }
}

/**
 * Tastet einen Linienzug in count gleichen Abständen entlang seiner Länge ab (lineare Zwischenwerte, erster und
 * letzter Punkt bleiben). Ein Linienzug ohne Länge ergibt count gleiche Punkte. Mindestens ein Punkt, count ≥ 2.
 */
function resampleUniform(px: number[], py: number[], count: number): ResampledPath {
  const n: number = px.length;
  const outX: number[] = [];
  const outY: number[] = [];
  const cum: number[] = [0];
  for (let i: number = 1; i < n; i++) {
    const dx: number = px[i] - px[i - 1];
    const dy: number = py[i] - py[i - 1];
    cum.push(cum[i - 1] + Math.sqrt(dx * dx + dy * dy));
  }
  const length: number = cum[n - 1];
  if (n === 1 || length <= 0) {
    for (let k: number = 0; k < count; k++) {
      outX.push(px[0]);
      outY.push(py[0]);
    }
    return new ResampledPath(outX, outY, 0);
  }
  outX.push(px[0]);
  outY.push(py[0]);
  let seg: number = 1;
  for (let k: number = 1; k < count; k++) {
    const target: number = length * k / (count - 1);
    while (seg < n - 1 && cum[seg] < target) {
      seg++;
    }
    const span: number = cum[seg] - cum[seg - 1];
    const f: number = span > 0 ? Math.min(1, Math.max(0, (target - cum[seg - 1]) / span)) : 0;
    outX.push(px[seg - 1] + f * (px[seg] - px[seg - 1]));
    outY.push(py[seg - 1] + f * (py[seg] - py[seg - 1]));
  }
  return new ResampledPath(outX, outY, length);
}

/**
 * Der Pfad eines Fingers beim Wischen: die rohen Berührungspunkte mit Zeit. Zittern unter MIN_SPACING wird
 * nicht aufgenommen. Zum Auswerten wird der Pfad geglättet und in gleichen Abständen neu abgetastet.
 */
export class SwipePath {
  private readonly xs: number[] = [];
  private readonly ys: number[] = [];
  private readonly ts: number[] = [];
  private total: number = 0;
  private lastTime: number = 0;

  /** Nimmt einen Punkt auf. Falsch, wenn der Pfad voll ist (der Punkt wird dann nicht aufgenommen). */
  add(x: number, y: number, t: number): boolean {
    const n: number = this.xs.length;
    if (n > 0) {
      const dx: number = x - this.xs[n - 1];
      const dy: number = y - this.ys[n - 1];
      const d: number = Math.sqrt(dx * dx + dy * dy);
      if (d < MIN_SPACING) {
        this.lastTime = t;
        return true;
      }
      if (n >= MAX_RAW_POINTS) {
        return false;
      }
      this.total += d;
    }
    this.xs.push(x);
    this.ys.push(y);
    this.ts.push(t);
    this.lastTime = t;
    return true;
  }

  /** Anzahl der aufgenommenen Rohpunkte. */
  size(): number {
    return this.xs.length;
  }

  /** Länge des rohen Pfads in vp. */
  length(): number {
    return this.total;
  }

  /** Zeit vom ersten bis zum letzten Punkt in Millisekunden. */
  durationMs(): number {
    return this.xs.length === 0 ? 0 : Math.max(0, this.lastTime - this.ts[0]);
  }

  /** Geradeausabstand vom ersten zum letzten Punkt in vp. */
  displacement(): number {
    const n: number = this.xs.length;
    if (n < 2) {
      return 0;
    }
    const dx: number = this.xs[n - 1] - this.xs[0];
    const dy: number = this.ys[n - 1] - this.ys[0];
    return Math.sqrt(dx * dx + dy * dy);
  }

  x(index: number): number {
    return this.xs[index];
  }

  y(index: number): number {
    return this.ys[index];
  }

  /**
   * Tastet den Pfad zuerst in festen Abständen von DENSE_SPACING ab (so glättet das Wischtempo die Ecken nicht
   * ab), glättet ihn dann und tastet ihn in count gleichen Abständen ab. Erster und letzter Punkt bleiben, wie sie
   * sind. Ein leerer Pfad ergibt einen leeren, ein Pfad aus einem Punkt oder ohne Länge count gleiche Punkte.
   */
  resample(count: number): ResampledPath {
    const n: number = this.xs.length;
    if (n === 0 || count < 2) {
      return new ResampledPath([], [], 0);
    }
    if (n === 1 || this.total <= 0) {
      return resampleUniform(this.xs, this.ys, count);
    }
    const denseCount: number = Math.min(DENSE_MAX, Math.max(3, Math.ceil(this.total / DENSE_SPACING) + 1));
    const dense: ResampledPath = resampleUniform(this.xs, this.ys, denseCount);
    const px: number[] = dense.xs;
    const py: number[] = dense.ys;
    for (let pass: number = 0; pass < SMOOTH_PASSES; pass++) {
      smoothOnce(px, py);
    }
    return resampleUniform(px, py, count);
  }
}
