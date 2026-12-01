import { PlacedKey } from '../layout/Board';
import { KeyKind } from '../layout/KeyModel';
import { KeyProbability, TouchModel } from './TouchModel';
import { TouchSample } from './TouchTrail';

/** Zeichen mit diesem Code und darüber tragen keine Berührungsangaben (Sonderzeichen, typografischer Apostroph). */
export const EVIDENCE_CODES: number = 256;
/** Kleinster Anteil, mit dem gerechnet wird; verhindert ln(0). */
export const SHARE_FLOOR: number = 1e-9;
/** Ein Buchstabe mit mindestens diesem Anteil gilt als mögliche Alternative zum getippten. */
export const ALTERNATIVE_SHARE: number = 0.02;

/** Zeichencode (klein geschrieben) einer Buchstabentaste, -1 für alle anderen Tasten. */
export function letterCode(key: PlacedKey): number {
  if (key.model.kind !== KeyKind.CHAR) {
    return -1;
  }
  const output: string = key.model.output;
  if (output.length !== 1) {
    return -1;
  }
  const lower: string = output.toLowerCase();
  if (lower === lower.toUpperCase()) {
    return -1;
  }
  const code: number = lower.charCodeAt(0);
  return code < EVIDENCE_CODES ? code : -1;
}

/**
 * Was eine einzelne Berührung über das gemeinte Zeichen sagt: der Anteil jeder Buchstabentaste an der
 * Wahrscheinlichkeit (zusammen 1), ausgehend von der Verteilung der Berührungen je Taste.
 */
export class PositionEvidence {
  /** Code des getippten Zeichens (klein geschrieben). */
  readonly typed: number;
  /** Buchstaben außer dem getippten, die mit mindestens ALTERNATIVE_SHARE in Frage kommen. */
  readonly alternatives: number[] = [];

  private readonly shares: number[];

  constructor(typed: number, shares: number[]) {
    this.typed = typed;
    this.shares = shares;
    for (let c: number = 0; c < EVIDENCE_CODES; c++) {
      if (c !== typed && shares[c] >= ALTERNATIVE_SHARE) {
        this.alternatives.push(c);
      }
    }
  }

  /** Anteil des Zeichens (0 bis 1); -1, wenn es dafür keine Buchstabentaste gibt. */
  shareOf(code: number): number {
    return code >= 0 && code < EVIDENCE_CODES ? this.shares[code] : -1;
  }

  /**
   * ln(Anteil des getippten Zeichens / Anteil von code): wie viel unwahrscheinlicher (in nats) das Zeichen code
   * gegenüber dem getippten ist. Negativ, wenn code wahrscheinlicher ist. Nur für Zeichen mit Taste aufrufen.
   */
  logRatio(code: number): number {
    return Math.log(this.shares[this.typed] / Math.max(SHARE_FLOOR, this.shares[code]));
  }
}

/**
 * Die Berührungsangaben zu den Buchstaben eines angefangenen Wortes, ein Eintrag je Buchstabe. Ein Eintrag
 * fehlt (undefined), wenn der Buchstabe nicht über eine Taste kam oder keine Buchstabentaste war.
 */
export class TouchEvidence {
  private static counter: number = 0;

  /** Fortlaufende Nummer; verschiedene Angaben haben verschiedene Nummern (für Zwischenspeicher). */
  readonly id: number;
  readonly positions: Array<PositionEvidence | undefined>;
  /** Mindestens ein Buchstabe trägt Angaben. */
  readonly informative: boolean;

  constructor(positions: Array<PositionEvidence | undefined>) {
    TouchEvidence.counter++;
    this.id = TouchEvidence.counter;
    this.positions = positions;
    let any: boolean = false;
    for (let i: number = 0; i < positions.length; i++) {
      any = any || positions[i] !== undefined;
    }
    this.informative = any;
  }
}

export function positionOf(model: TouchModel, sample: TouchSample): PositionEvidence | undefined {
  const point = sample.point;
  if (point === undefined || sample.text.length === 0) {
    return undefined;
  }
  const typed: number = sample.text.toLowerCase().charCodeAt(0);
  if (typed >= EVIDENCE_CODES) {
    return undefined;
  }
  const all: KeyProbability[] = model.probabilities(point.x, point.y);
  const shares: number[] = new Array<number>(EVIDENCE_CODES).fill(-1);
  let sum: number = 0;
  for (let i: number = 0; i < all.length; i++) {
    const code: number = letterCode(all[i].key);
    if (code >= 0) {
      shares[code] = all[i].probability;
      sum += all[i].probability;
    }
  }
  if (sum <= 0 || shares[typed] < 0) {
    return undefined;
  }
  // Nur Buchstabentasten zählen: Wer ein Wort tippt, meint einen Buchstaben, auch wenn der Finger nah an Umschalter oder Löschtaste liegt.
  for (let c: number = 0; c < EVIDENCE_CODES; c++) {
    if (shares[c] >= 0) {
      shares[c] = Math.max(SHARE_FLOOR, shares[c] / sum);
    }
  }
  return new PositionEvidence(typed, shares);
}

/** Berührungsangaben für die Zeichen eines Wortes (die Einträge der Spur, in der Reihenfolge des Wortes). */
export function buildEvidence(model: TouchModel, samples: TouchSample[]): TouchEvidence {
  const positions: Array<PositionEvidence | undefined> = [];
  for (let i: number = 0; i < samples.length; i++) {
    positions.push(positionOf(model, samples[i]));
  }
  return new TouchEvidence(positions);
}
