import { Board, PlacedKey, PlacedRow } from '../layout/Board';
import { letterCode } from '../touch/TouchEvidence';
import { LETTER_COUNT } from './LetterFold';

const CODE_LOWER_A: number = 97;
const CODE_LOWER_Z: number = 122;
/** Platzhalter für eine Taste, die auf der Tastenfläche fehlt. */
export const NO_KEY: number = -1;

/**
 * Die Mitten der 26 Buchstabentasten auf einer Tastenfläche und die Abstände von Taste zu Taste. Die Abstände
 * sind der Maßstab für alles Weitere: Eine Strecke von einem Tastenabstand ist beim Wischen ein kleiner Fehler,
 * von drei Tastenabständen ein anderer Buchstabe. Waagrecht und senkrecht sind sie verschieden (Tasten sind höher
 * als breit); deshalb wird in beiden Richtungen getrennt umgerechnet.
 */
export class LetterKeys {
  /** Mitte der Taste in vp auf der Tastenfläche; nur gültig, wenn present[code] wahr ist. */
  readonly xs: number[] = new Array<number>(LETTER_COUNT).fill(0);
  readonly ys: number[] = new Array<number>(LETTER_COUNT).fill(0);
  readonly present: boolean[] = new Array<boolean>(LETTER_COUNT).fill(false);
  /** Abstand benachbarter Tastenmitten in einer Reihe (vp). */
  readonly pitchX: number;
  /** Abstand benachbarter Reihenmitten (vp). */
  readonly pitchY: number;

  private constructor(board: Board) {
    let sumX: number = 0;
    let countX: number = 0;
    const rowCenters: number[] = [];
    for (let r: number = 0; r < board.rows.length; r++) {
      const row: PlacedRow = board.rows[r];
      let previous: PlacedKey | undefined = undefined;
      let rowY: number = 0;
      let rowCount: number = 0;
      for (let k: number = 0; k < row.keys.length; k++) {
        const key: PlacedKey = row.keys[k];
        const code: number = LetterKeys.codeOf(key);
        if (code < 0) {
          previous = undefined;
          continue;
        }
        this.xs[code] = key.x + key.w / 2;
        this.ys[code] = key.y + key.h / 2;
        this.present[code] = true;
        rowY += this.ys[code];
        rowCount++;
        if (previous !== undefined) {
          sumX += this.xs[code] - (previous.x + previous.w / 2);
          countX++;
        }
        previous = key;
      }
      if (rowCount > 0) {
        rowCenters.push(rowY / rowCount);
      }
    }
    let sumY: number = 0;
    for (let i: number = 1; i < rowCenters.length; i++) {
      sumY += rowCenters[i] - rowCenters[i - 1];
    }
    this.pitchX = countX > 0 && sumX > 0 ? sumX / countX : board.width / 10;
    this.pitchY = rowCenters.length > 1 && sumY > 0 ? sumY / (rowCenters.length - 1) : board.height / 4;
  }

  static of(board: Board): LetterKeys {
    return new LetterKeys(board);
  }

  /** Die Buchstabentaste für einen Tastencode (0 bis 25), sonst NO_KEY. */
  private static codeOf(key: PlacedKey): number {
    const code: number = letterCode(key);
    return code >= CODE_LOWER_A && code <= CODE_LOWER_Z ? code - CODE_LOWER_A : NO_KEY;
  }
}
