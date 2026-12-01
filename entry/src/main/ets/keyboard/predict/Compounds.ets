import { Dictionary, IndexRange } from './Dictionary';
import { variantRange } from './Variants';

/** Fugenelemente zwischen den Teilen: Arbeit|s|zeit, Garten|tür, Sonne|n|schein, Kind|er|garten. */
const JOINTS: string[] = ['', 's', 'es', 'n', 'en', 'e', 'er', 'ens'];
const MIN_PART_LENGTH: number = 3;
const MIN_COMPOUND_LENGTH: number = 6;
/** Höchstens so viele Teile (zwei Teile ergeben ein Kompositum, drei ein langes). */
const MAX_PARTS: number = 3;
/** Ein Teil muss mindestens so häufig vorkommen, damit seltene Zufallstreffer nicht zählen. */
const MIN_PART_PROBABILITY: number = 1e-7;

/**
 * Erkennt deutsche Zusammensetzungen aus bekannten Teilen, damit sie nicht als Tippfehler gelten.
 * Der letzte Teil muss ein Nomen sein (im Wörterbuch überwiegend großgeschrieben), die vorderen Teile
 * dürfen beliebige bekannte Wörter sein, auch mit Fugen-s oder -en.
 */
export class Compounds {
  static isCompound(dict: Dictionary, key: string): boolean {
    if (dict.language !== 'de' || key.length < MIN_COMPOUND_LENGTH) {
      return false;
    }
    return Compounds.splits(dict, key, MAX_PARTS - 1);
  }

  /** Lässt sich rest in Vorderteil (mit Fuge) und Hinterteil zerlegen? extra: weitere erlaubte Vorderteile. */
  private static splits(dict: Dictionary, rest: string, extra: number): boolean {
    for (let cut: number = MIN_PART_LENGTH; cut <= rest.length - MIN_PART_LENGTH; cut++) {
      const front: string = rest.substring(0, cut);
      if (!Compounds.isModifier(dict, front)) {
        continue;
      }
      const back: string = rest.substring(cut);
      if (Compounds.isHead(dict, back)) {
        return true;
      }
      if (extra > 0 && back.length >= 2 * MIN_PART_LENGTH && Compounds.splits(dict, back, extra - 1)) {
        return true;
      }
    }
    return false;
  }

  /** Bekanntes Wort, auch mit angehängtem Fugenelement. */
  private static isModifier(dict: Dictionary, front: string): boolean {
    for (let i: number = 0; i < JOINTS.length; i++) {
      const joint: string = JOINTS[i];
      if (!front.endsWith(joint)) {
        continue;
      }
      const stem: string = front.substring(0, front.length - joint.length);
      if (stem.length >= MIN_PART_LENGTH && Compounds.frequent(dict, stem)) {
        return true;
      }
    }
    return false;
  }

  /** Bekanntes Nomen: die häufigste Schreibweise des Schlüssels beginnt mit einem Großbuchstaben. */
  private static isHead(dict: Dictionary, back: string): boolean {
    if (back.length < MIN_PART_LENGTH) {
      return false;
    }
    const range: IndexRange = variantRange(dict, back);
    if (range.isEmpty()) {
      return false;
    }
    let best: number = range.lo;
    let sum: number = 0;
    for (let i: number = range.lo; i < range.hi; i++) {
      sum += dict.frequency(i);
      if (dict.frequency(i) > dict.frequency(best)) {
        best = i;
      }
    }
    return sum / dict.total >= MIN_PART_PROBABILITY && dict.form(best) !== back;
  }

  private static frequent(dict: Dictionary, word: string): boolean {
    const range: IndexRange = variantRange(dict, word);
    let sum: number = 0;
    for (let i: number = range.lo; i < range.hi; i++) {
      sum += dict.frequency(i);
    }
    return sum / dict.total >= MIN_PART_PROBABILITY;
  }
}
