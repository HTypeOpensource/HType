import { BlurKind, ThemeMode } from '../look/Appearance';

/**
 * Übersetzt die Werte des Erscheinungsbilds in ArkUI-Werte. WithTheme (ab API 12) hält den Teilbaum fest im hellen oder
 * dunklen Modus; die Farben aus sys.color und app.color (mit Ordner dark) folgen dem dann.
 */
export function colorModeOf(mode: ThemeMode): ThemeColorMode {
  if (mode === ThemeMode.LIGHT) {
    return ThemeColorMode.LIGHT;
  }
  return mode === ThemeMode.DARK ? ThemeColorMode.DARK : ThemeColorMode.SYSTEM;
}

/** Weichzeichner-Stil des Komponenten-Materials; BlurKind.NONE hat keinen Stil und wird vorher abgefangen. */
export function blurStyleOf(kind: BlurKind): BlurStyle {
  if (kind === BlurKind.THIN) {
    return BlurStyle.COMPONENT_THIN;
  }
  return kind === BlurKind.REGULAR ? BlurStyle.COMPONENT_REGULAR : BlurStyle.COMPONENT_THICK;
}
