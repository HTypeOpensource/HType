import { hdsMaterial } from '@kit.UIDesignKit';

/**
 * Das System-Material der schwebenden Tab-Leiste. Beide Werte stehen auf „ADAPTIVE“: Das System wählt dann selbst das
 * immersive Material mit Licht und Transparenz, wenn das Gerät es kann, und sonst eine einfachere Stufe. Die Dokumentation
 * von hdsMaterial nennt außerdem EXQUISITE, GENTLE und SMOOTH; sie nur zu setzen, wenn getSystemMaterialTypes() das
 * immersive Material meldet, ist unnötig, solange das System wählen darf.
 * Dies ist die einzige Stelle der App, an der hdsMaterial vorkommt.
 */
export class FloatMaterial {
  static readonly TYPE: hdsMaterial.MaterialType = hdsMaterial.MaterialType.ADAPTIVE;
  static readonly LEVEL: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.ADAPTIVE;
}
