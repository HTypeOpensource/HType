import { OneHand } from '../look/Appearance';
import { KeyboardLayout, KeyRow } from './LayoutProvider';
import { KeyModel } from './KeyModel';

/** Alle Maße in vp. Die Panelhöhe ergibt sich aus Leiste, Tastenfläche und Rändern. */
export class KeyboardMetrics {
  widthVp: number = 360;
  heightVp: number = 0;
  landscape: boolean = false;
  tablet: boolean = false;
  rows: number = 4;
  keyHeight: number = 43;
  rowGap: number = 11;
  keyGap: number = 6;
  sidePad: number = 3;
  topPad: number = 4;
  bottomPad: number = 10;
  barHeight: number = 42;
  boardWidth: number = 354;
  boardLeft: number = 3;
  labelSize: number = 24;
  smallLabelSize: number = 16;
  /** Schriftgröße der Zweitzeichen über den Buchstaben (nur im Tablet-Layout sichtbar). */
  hintSize: number = 11;
  iconSize: number = 22;
  cornerRadius: number = 10;
  previewSize: number = 30;
  popupCellWidth: number = 40;
  /** Wirksamer Einhandmodus: nur auf dem Handy (auf dem Tablet bleibt es bei der vollen Breite). */
  oneHand: OneHand = OneHand.OFF;
  /** Breite der freien Fläche neben der schmalen Tastatur (für die Knöpfe); 0 ohne Einhandmodus. */
  stripWidth: number = 0;

  /** Jede Reihe belegt Tastenhöhe plus Reihenabstand. */
  boardHeight(rows: number): number {
    return rows * (this.keyHeight + this.rowGap);
  }

  panelHeight(rows: number): number {
    return this.barHeight + this.topPad + this.boardHeight(rows) + this.bottomPad;
  }
}

/** Ab dieser kurzen Bildschirmseite (vp) gilt ein Gerät als Tablet. */
const TABLET_SHORT_VP: number = 600;
const MIN_KEY_HEIGHT: number = 26;
/**
 * Tastenhöhe (vp, bei 100 %) auf dem Tablet im Querformat. Teil 44 hatte sie auf 46 gesenkt, damit die breite Tastatur nicht
 * höher wird; auf dem MatePad Pro 12.2 (nach deinem Screenshot etwa 1250 mal 820 vp) waren die Tasten damit selbst bei 120 % zu flach (Teil 61).
 * Bei 58 vp ist eine Taste etwa 0,57-mal so hoch wie breit, bei 120 % etwa 0,7-mal.
 */
const TABLET_LANDSCAPE_KEY_HEIGHT: number = 58;
const MAX_PANEL_SHARE: number = 0.55;
/** Einhandmodus: Anteil der Handybreite (der kurzen Seite), den die Tasten belegen. */
const ONE_HAND_SHARE: number = 0.8;
/** Einhandmodus: so breit muss die freie Fläche mindestens sein, damit die Knöpfe hineinpassen. */
const ONE_HAND_STRIP_MIN: number = 56;

/** Ist der Bildschirm ein Tablet? Ab 600 vp auf der kurzen Seite (die Grenze der Fensterklasse „mittel“). */
export function isTabletScreen(shortVp: number): boolean {
  return shortVp >= TABLET_SHORT_VP;
}

/**
 * Maße für Handy und Tablet, Hoch- und Querformat. „percent“ ist die einstellbare Tastenhöhe (85 bis 140).
 * Die Panelhöhe wird auf einen Anteil der Bildschirmhöhe begrenzt, damit das Panel nie abgeschnitten wird.
 * Mit „oneHand“ auf dem Handy wird die Tastenfläche schmaler (80 % der kurzen Bildschirmseite, höchstens so breit, dass
 * neben ihr noch Platz für die Knöpfe bleibt) und sitzt links oder rechts; das Tablet ignoriert den Einhandmodus.
 * Teil 44: Auf dem Tablet füllen die Buchstaben- und Symbolebenen die ganze Breite (wie bei der iPad-Tastatur, nur ein
 * schmaler Rand); „narrowPad“ hält den Ziffern- und Telefonblock dagegen auf der bisherigen, begrenzten Breite, weil vier
 * Spalten über 1600 vp unbrauchbar breit würden.
 */
export function createMetrics(shortVp: number, longVp: number, landscape: boolean, percent: number,
  rows: number, oneHand: OneHand = OneHand.OFF, narrowPad: boolean = false): KeyboardMetrics {
  const m: KeyboardMetrics = new KeyboardMetrics();
  const tablet: boolean = isTabletScreen(shortVp);
  const factor: number = percent / 100;
  m.tablet = tablet;
  m.landscape = landscape;
  m.rows = rows;
  m.widthVp = landscape ? longVp : shortVp;
  const screenHeight: number = landscape ? shortVp : longVp;

  let baseKeyHeight: number;
  let maxBoardWidth: number;
  let edge: number;
  if (tablet) {
    baseKeyHeight = landscape ? TABLET_LANDSCAPE_KEY_HEIGHT : 56;
    m.rowGap = landscape ? 10 : 12;
    m.keyGap = 8;
    m.barHeight = 48;
    m.labelSize = 26;
    m.smallLabelSize = 18;
    m.hintSize = 13;
    m.iconSize = 26;
    m.cornerRadius = 13;
    m.previewSize = 34;
    m.popupCellWidth = 48;
    maxBoardWidth = narrowPad ? (landscape ? 820 : 760) : m.widthVp;
    edge = narrowPad ? (landscape ? 40 : 20) : (landscape ? 10 : 8);
  } else {
    baseKeyHeight = landscape ? 36 : 43;
    m.rowGap = landscape ? 6 : 11;
    m.keyGap = 6;
    m.barHeight = landscape ? 36 : 42;
    m.labelSize = landscape ? 20 : 24;
    m.smallLabelSize = 16;
    m.iconSize = landscape ? 20 : 22;
    m.cornerRadius = landscape ? 8 : 10;
    m.previewSize = 30;
    m.popupCellWidth = 40;
    maxBoardWidth = landscape ? 760 : 420;
    edge = landscape ? 24 : 6;
  }
  m.keyHeight = Math.round(baseKeyHeight * factor);

  const fixed: number = m.barHeight + m.topPad + m.bottomPad;
  const maxPanel: number = Math.floor(screenHeight * MAX_PANEL_SHARE);
  const fitting: number = Math.floor((maxPanel - fixed) / rows - m.rowGap);
  if (fitting < m.keyHeight) {
    m.keyHeight = Math.max(MIN_KEY_HEIGHT, fitting);
  }

  m.boardWidth = Math.min(m.widthVp - 2 * edge, maxBoardWidth);
  m.boardLeft = (m.widthVp - m.boardWidth) / 2;
  if (!tablet && oneHand !== OneHand.OFF) {
    const narrow: number = Math.min(m.boardWidth, shortVp * ONE_HAND_SHARE, m.widthVp - edge - ONE_HAND_STRIP_MIN);
    m.oneHand = oneHand;
    m.boardWidth = narrow;
    m.stripWidth = m.widthVp - narrow - edge;
    m.boardLeft = oneHand === OneHand.LEFT ? edge : m.stripWidth;
  }
  m.sidePad = m.boardLeft;
  m.heightVp = m.panelHeight(rows);
  return m;
}

/** Eine Taste mit ihrem sichtbaren Rechteck und der rechten Kante ihrer Trefferzelle. */
export class PlacedKey {
  readonly model: KeyModel;
  readonly x: number;
  readonly y: number;
  readonly w: number;
  readonly h: number;
  readonly cellRight: number;

  constructor(model: KeyModel, x: number, y: number, w: number, h: number, cellRight: number) {
    this.model = model;
    this.x = x;
    this.y = y;
    this.w = w;
    this.h = h;
    this.cellRight = cellRight;
  }
}

export class PlacedRow {
  readonly keys: PlacedKey[];
  readonly cellBottom: number;

  constructor(keys: PlacedKey[], cellBottom: number) {
    this.keys = keys;
    this.cellBottom = cellBottom;
  }
}

/**
 * Tastenfläche. Die Zellen füllen die Fläche lückenlos (die Lücken zwischen den sichtbaren Tasten gehören
 * je zur Hälfte den Nachbarn), deshalb gibt es für jeden Punkt eine nächste Taste.
 * Alle Koordinaten beziehen sich auf die linke obere Ecke der Tastenfläche.
 */
export class Board {
  readonly id: string;
  readonly width: number;
  readonly height: number;
  readonly rows: PlacedRow[];

  constructor(id: string, width: number, height: number, rows: PlacedRow[]) {
    this.id = id;
    this.width = width;
    this.height = height;
    this.rows = rows;
  }

  static build(layout: KeyboardLayout, m: KeyboardMetrics): Board {
    const rowCount: number = layout.rows.length;
    const totalHeight: number = m.boardHeight(m.rows);
    const rowPitch: number = totalHeight / rowCount;
    const unit: number = m.boardWidth / layout.units;
    const placedRows: PlacedRow[] = [];
    for (let r = 0; r < rowCount; r++) {
      const row: KeyRow = layout.rows[r];
      const keys: PlacedKey[] = [];
      let cursor: number = row.indent * unit;
      for (let k = 0; k < row.keys.length; k++) {
        const model: KeyModel = row.keys[k];
        const cellWidth: number = (model.weight + model.trailingGap) * unit;
        keys.push(new PlacedKey(
          model,
          cursor + m.keyGap / 2,
          r * rowPitch + m.rowGap / 2,
          model.weight * unit - m.keyGap,
          rowPitch - m.rowGap,
          cursor + cellWidth
        ));
        cursor += cellWidth;
      }
      placedRows.push(new PlacedRow(keys, (r + 1) * rowPitch));
    }
    return new Board(layout.id, m.boardWidth, totalHeight, placedRows);
  }

  /** Nächste Taste zu einem Punkt; undefined nur bei einer leeren Tastenfläche. */
  hit(x: number, y: number): PlacedKey | undefined {
    if (this.rows.length === 0) {
      return undefined;
    }
    let row: PlacedRow = this.rows[this.rows.length - 1];
    for (let r = 0; r < this.rows.length; r++) {
      if (y < this.rows[r].cellBottom) {
        row = this.rows[r];
        break;
      }
    }
    if (row.keys.length === 0) {
      return undefined;
    }
    for (let k = 0; k < row.keys.length; k++) {
      if (x < row.keys[k].cellRight) {
        return row.keys[k];
      }
    }
    return row.keys[row.keys.length - 1];
  }
}
