import { Board, PlacedKey, PlacedRow } from '../layout/Board';

/**
 * Streuung des Fingers als Anteil des Tastenmaßes (Breite für die x-Achse, Höhe für die y-Achse). Die Simulation
 * (Teil 10, Tipper mit 0,2 bis 0,4) zeigt zwischen 0,3 und 0,38 kaum Unterschiede, darunter wird die Autokorrektur
 * schlechter; 0,3 bleibt.
 */
const SIGMA_FACTOR: number = 0.3;
/**
 * Grenzen der Anfangsstreuung in vp. Die Ungenauigkeit des Fingers ist eine Eigenschaft des Fingers und nicht der
 * Tastenbreite: Eine sehr breite Taste (Leertaste, Querformat) wird deshalb nicht beliebig unscharf. Die Werte
 * entsprechen etwa 0,9 bis 2,3 mm; sie sind begründete Schätzwerte, die die Anpassung (Teil 9) dem Nutzer
 * nachführt. Der Simulationsmodus (Teil 10) kann sie nur gegen seine eigenen, gleichartig verteilten Tipper prüfen.
 */
export const SIGMA_MIN: number = 5;
export const SIGMA_MAX: number = 13;
/** Eine angepasste Streuung wird nie kleiner als das (schützt vor Division durch fast null). */
const SIGMA_FLOOR: number = 2;

/** Anfangsstreuung für ein Tastenmaß in vp. */
export function initialSigma(size: number): number {
  return Math.min(SIGMA_MAX, Math.max(SIGMA_MIN, SIGMA_FACTOR * size));
}

/**
 * Die Verteilung der Berührungen für eine Taste: eine zweidimensionale Normalverteilung ohne Kopplung der
 * Achsen. Der Mittelwert ist der Tastenmittelpunkt plus ein Versatz (zuerst 0, die Anpassung in Teil 9 setzt ihn),
 * die Streuung gilt je Achse. Alle Maße in vp, bezogen auf die Tastenfläche.
 */
export class KeyGauss {
  readonly key: PlacedKey;
  readonly centerX: number;
  readonly centerY: number;
  private shiftX: number = 0;
  private shiftY: number = 0;
  private spreadX: number;
  private spreadY: number;
  /** −ln(σx) − ln(σy): der Teil der Dichte, der von der Streuung abhängt. */
  private logNorm: number = 0;

  constructor(key: PlacedKey) {
    this.key = key;
    this.centerX = key.x + key.w / 2;
    this.centerY = key.y + key.h / 2;
    this.spreadX = initialSigma(key.w);
    this.spreadY = initialSigma(key.h);
    this.updateNorm();
  }

  get offsetX(): number {
    return this.shiftX;
  }

  get offsetY(): number {
    return this.shiftY;
  }

  get sigmaX(): number {
    return this.spreadX;
  }

  get sigmaY(): number {
    return this.spreadY;
  }

  get meanX(): number {
    return this.centerX + this.shiftX;
  }

  get meanY(): number {
    return this.centerY + this.shiftY;
  }

  /** Versatz des Mittelwerts und Streuung setzen (die Streuung wird nach unten begrenzt). */
  configure(offsetX: number, offsetY: number, sigmaX: number, sigmaY: number): void {
    this.shiftX = offsetX;
    this.shiftY = offsetY;
    this.spreadX = Math.max(SIGMA_FLOOR, sigmaX);
    this.spreadY = Math.max(SIGMA_FLOOR, sigmaY);
    this.updateNorm();
  }

  /** Zurück auf die Anfangswerte aus dem Tastenmaß. */
  reset(): void {
    this.configure(0, 0, initialSigma(this.key.w), initialSigma(this.key.h));
  }

  /** ln P(Berührung | Taste) bis auf eine Konstante, die für alle Tasten gleich ist. */
  logDensity(x: number, y: number): number {
    const dx: number = (x - this.meanX) / this.spreadX;
    const dy: number = (y - this.meanY) / this.spreadY;
    return -0.5 * (dx * dx + dy * dy) + this.logNorm;
  }

  private updateNorm(): void {
    this.logNorm = -Math.log(this.spreadX) - Math.log(this.spreadY);
  }
}

/** Wahrscheinlichkeit, dass eine Berührung dieser Taste galt. */
export class KeyProbability {
  readonly key: PlacedKey;
  readonly probability: number;

  constructor(key: PlacedKey, probability: number) {
    this.key = key;
    this.probability = probability;
  }
}

/**
 * Das Tippmodell einer Tastenfläche: für jede Taste eine Verteilung, daraus die Wahrscheinlichkeit jeder Taste
 * für einen Berührungspunkt. Gleiche Vorwahrscheinlichkeit für alle Tasten; das Sprachmodell kommt in Teil 8 dazu.
 */
export class TouchModel {
  readonly gauss: KeyGauss[];

  constructor(gauss: KeyGauss[]) {
    this.gauss = gauss;
  }

  static build(board: Board): TouchModel {
    const list: KeyGauss[] = [];
    const rows: PlacedRow[] = board.rows;
    for (let r: number = 0; r < rows.length; r++) {
      for (let k: number = 0; k < rows[r].keys.length; k++) {
        list.push(new KeyGauss(rows[r].keys[k]));
      }
    }
    return new TouchModel(list);
  }

  /** Die Verteilung einer Taste der Tastenfläche, aus der dieses Modell gebaut wurde. */
  gaussOf(key: PlacedKey): KeyGauss | undefined {
    for (let i: number = 0; i < this.gauss.length; i++) {
      if (this.gauss[i].key === key) {
        return this.gauss[i];
      }
    }
    return undefined;
  }

  /** Alle Tasten mit ihrer Wahrscheinlichkeit für den Punkt, die wahrscheinlichste zuerst; die Summe ist 1. */
  probabilities(x: number, y: number): KeyProbability[] {
    const count: number = this.gauss.length;
    if (count === 0) {
      return [];
    }
    const logs: number[] = [];
    let best: number = Number.NEGATIVE_INFINITY;
    for (let i: number = 0; i < count; i++) {
      const value: number = this.gauss[i].logDensity(x, y);
      logs.push(value);
      if (value > best) {
        best = value;
      }
    }
    let sum: number = 0;
    for (let i: number = 0; i < count; i++) {
      const weight: number = Math.exp(logs[i] - best);
      logs[i] = weight;
      sum += weight;
    }
    const out: KeyProbability[] = [];
    for (let i: number = 0; i < count; i++) {
      out.push(new KeyProbability(this.gauss[i].key, logs[i] / sum));
    }
    out.sort((a: KeyProbability, b: KeyProbability): number => b.probability - a.probability);
    return out;
  }

  /** Die wahrscheinlichsten Tasten für den Punkt. */
  top(x: number, y: number, count: number): KeyProbability[] {
    const all: KeyProbability[] = this.probabilities(x, y);
    return all.length > count ? all.slice(0, count) : all;
  }
}
