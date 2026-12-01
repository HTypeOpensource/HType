/** Stärke der Autokorrektur. Die Zahlenwerte stehen so in den Einstellungen. */
export enum AutocorrectLevel {
  OFF = 0,
  MILD = 1,
  NORMAL = 2,
  STRONG = 3
}

/** Gespeicherten Zahlenwert in eine Stärke umwandeln; unbekannte Werte ergeben „normal“. */
export function autocorrectLevelOf(value: number): AutocorrectLevel {
  if (value === 0) {
    return AutocorrectLevel.OFF;
  }
  if (value === 1) {
    return AutocorrectLevel.MILD;
  }
  if (value === 3) {
    return AutocorrectLevel.STRONG;
  }
  return AutocorrectLevel.NORMAL;
}

/** Zahlenwert einer Stärke für die Ablage in den Einstellungen. */
export function autocorrectValueOf(level: AutocorrectLevel): number {
  switch (level) {
    case AutocorrectLevel.OFF:
      return 0;
    case AutocorrectLevel.MILD:
      return 1;
    case AutocorrectLevel.STRONG:
      return 3;
    default:
      return 2;
  }
}
