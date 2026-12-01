import { EVIDENCE_CODES, PositionEvidence, TouchEvidence } from '../touch/TouchEvidence';
import { COST_DIACRITIC, COST_OTHER, EditCosts, SubstitutionCosts } from './EditCosts';

/**
 * Umrechnung von nats (natürlicher Logarithmus des Wahrscheinlichkeitsverhältnisses) in Kosteneinheiten der
 * Autokorrektur. Ein Tausch, den die Berührung um den Faktor e^10 (rund 22000) unwahrscheinlicher macht als die
 * getippte Taste, kostet die volle Einheit eines beliebigen Tauschs; weniger Unwahrscheinliches kostet anteilig
 * weniger. Die Autokorrektur bewertet mit ln(Wahrscheinlichkeit) − lambda · Kosten, die Stufen „mild“ (lambda 5),
 * „normal“ (4) und „stark“ (3) gewichten die Berührung darüber unterschiedlich stark. Der Wert stammt aus Teil 10:
 * Die Simulation im Entwicklermenü (vier Tipper, je 1000 Wörter, Platzhalterwörterbuch) zeigt bei 4 eine höhere
 * Wortfehlerrate als ganz ohne Tippmodell (Stufe „normal“) und bei 6 nur wenig Gewinn. Ab 10 liegen die Stufen
 * „normal“ und „stark“ dicht beieinander; „mild“ gewinnt bis 12 noch etwas, verursacht dort aber etwas mehr falsche
 * Korrekturen. 10 ist der Mittelweg.
 */
export const TOUCH_COST_SCALE: number = 10.0;

/**
 * Tauschkosten aus den Berührungspunkten eines getippten Wortes. Wo ein Buchstabe Berührungsangaben hat,
 * kostet der Tausch gegen eine andere Buchstabentaste so viel, wie die Berührung diese Taste unwahrscheinlicher
 * macht als die getippte (höchstens so viel wie ein beliebiger Tausch). Eine Berührung genau auf der Grenze zweier
 * Tasten macht den Tausch also fast kostenlos, eine Berührung in der Tastenmitte macht ihn teuer. Ein vergessener
 * Umlaut bleibt billig. Stellen ohne Angaben und Zeichen ohne Taste behalten die festen Kosten.
 */
export class TouchCosts implements SubstitutionCosts {
  private readonly fixed: EditCosts;
  private readonly evidence: TouchEvidence;
  /** Je Stelle eine Tabelle der Kosten je Zeichencode; leer, wenn die Stelle keine Angaben hat. */
  private readonly tables: number[][] = [];

  private constructor(fixed: EditCosts, evidence: TouchEvidence, typedKey: string) {
    this.fixed = fixed;
    this.evidence = evidence;
    for (let i: number = 0; i < typedKey.length; i++) {
      const position: PositionEvidence | undefined = evidence.positions[i];
      const typed: number = typedKey.charCodeAt(i);
      if (position === undefined || position.typed !== typed) {
        this.tables.push([]);
      } else {
        this.tables.push(TouchCosts.tableFor(fixed, position, typed));
      }
    }
  }

  /** undefined, wenn die Angaben nichts nützen: keine Einträge oder nicht zum getippten Schlüssel passend. */
  static create(fixed: EditCosts, evidence: TouchEvidence, typedKey: string): TouchCosts | undefined {
    if (!evidence.informative || evidence.positions.length !== typedKey.length) {
      return undefined;
    }
    return new TouchCosts(fixed, evidence, typedKey);
  }

  private static tableFor(fixed: EditCosts, position: PositionEvidence, typed: number): number[] {
    const table: number[] = [];
    for (let c: number = 0; c < EVIDENCE_CODES; c++) {
      const base: number = fixed.substitution(typed, c);
      if (c === typed) {
        table.push(0);
      } else if (position.shareOf(c) >= 0) {
        const touch: number = Math.min(COST_OTHER, Math.max(0, position.logRatio(c)) / TOUCH_COST_SCALE);
        table.push(base === COST_DIACRITIC ? Math.min(touch, COST_DIACRITIC) : touch);
      } else {
        table.push(base);
      }
    }
    return table;
  }

  substitution(position: number, typed: number, word: number): number {
    const table: number[] = this.tables[position];
    if (table.length > 0 && word < EVIDENCE_CODES) {
      return table[word];
    }
    return this.fixed.substitution(typed, word);
  }

  /** Die Buchstaben, die die Berührung am Wortanfang zusätzlich in Frage kommen lässt. */
  extendFirstLetters(allowed: Set<number>): void {
    const position: PositionEvidence | undefined = this.evidence.positions[0];
    if (position === undefined) {
      return;
    }
    for (let i: number = 0; i < position.alternatives.length; i++) {
      allowed.add(position.alternatives[i]);
    }
  }
}
