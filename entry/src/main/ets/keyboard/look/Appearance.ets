/**
 * Werte des Erscheinungsbilds und der Rückmeldung. Hier steht nur Logik ohne Oberfläche: Welche Stufe was bedeutet
 * (Glas-Stärke, Randbreite, Dauer der Vibration, Lautstärke des Tons), welche Akzentfarben es gibt und wie ein
 * gespeicherter Zahlenwert wieder zu einer gültigen Stufe wird. Die Übersetzung in ArkUI-Werte (Hell/Dunkel, Weichzeichner)
 * steht in ui/ThemeBridge.ets.
 */

/** Darstellung der Tastatur: dem System folgen oder fest hell beziehungsweise dunkel. */
export enum ThemeMode {
  AUTO = 0,
  LIGHT = 1,
  DARK = 2
}

export function themeModeOf(value: number): ThemeMode {
  if (value === ThemeMode.LIGHT) {
    return ThemeMode.LIGHT;
  }
  return value === ThemeMode.DARK ? ThemeMode.DARK : ThemeMode.AUTO;
}

/** Wie stark der Weichzeichner hinter der Tastatur wirkt; ArkUI-Stile siehe ThemeBridge. */
export enum BlurKind {
  NONE = 0,
  THIN = 1,
  REGULAR = 2,
  THICK = 3
}

/** Glas-Stärke: je höher, desto durchsichtiger werden Tastaturfläche und Tasten. */
export enum GlassLevel {
  OFF = 0,
  SUBTLE = 1,
  MEDIUM = 2,
  STRONG = 3
}

export class GlassSpec {
  readonly blur: BlurKind;
  /** Deckkraft der Farbschicht auf dem Weichzeichner (1 = voll deckend). */
  readonly tintAlpha: number;
  /** Deckkraft der Tastenflächen von Buchstaben- und Funktionstasten; die Taste mit der Akzentfarbe bleibt voll. */
  readonly keyAlpha: number;

  constructor(blur: BlurKind, tintAlpha: number, keyAlpha: number) {
    this.blur = blur;
    this.tintAlpha = tintAlpha;
    this.keyAlpha = keyAlpha;
  }
}

/**
 * Stufe „Aus“ ist die Voreinstellung (ab Teil 22): eine voll deckende Fläche ohne Weichzeichner im Schwarz der iOS-Tastatur
 * (#1F1F1F), in jeder App gleich. Stufe „Dezent“ ist eine fast deckende Fläche (97 %) auf einem Weichzeichner, durch die
 * die Farbe der App dahinter schwach schimmert (in dunklen Apps mit Farbstich). „Mittel“ und „Stark“ zeigen die App durch.
 * Die Leiste des Systems darunter (Weltkugel, Einstellungen) zeichnet das System selbst; ihre Farbe kann die Tastatur
 * nicht setzen.
 */
const GLASS_SPECS: GlassSpec[] = [
  new GlassSpec(BlurKind.NONE, 1, 1),
  new GlassSpec(BlurKind.THICK, 0.97, 1),
  new GlassSpec(BlurKind.REGULAR, 0.7, 0.88),
  new GlassSpec(BlurKind.THIN, 0.45, 0.7)
];

/** Ungültige Werte werden zur Voreinstellung „Aus“ (deckende Fläche). */
export function glassLevelOf(value: number): GlassLevel {
  if (value === GlassLevel.SUBTLE) {
    return GlassLevel.SUBTLE;
  }
  if (value === GlassLevel.MEDIUM) {
    return GlassLevel.MEDIUM;
  }
  return value === GlassLevel.STRONG ? GlassLevel.STRONG : GlassLevel.OFF;
}

export function glassSpecOf(level: GlassLevel): GlassSpec {
  return GLASS_SPECS[level];
}

/** Animation beim Tippen einer Taste (Teil 25). */
export enum KeyAnimation {
  /** Wie bei iOS: Taste und Blase wechseln sofort, ohne Übergang. */
  IOS = 0,
  /** Die frühere Animation: weiche Rückblende der Taste, die Blase wächst kurz auf und blendet aus. */
  SOFT = 1,
  /** Nach der Android-Tastatur: Welle auf der Taste, schwebende Blase mit kurzem Zoom und Verweilen. */
  GBOARD = 2
}

export class KeyAnimSpec {
  /** Dauer der Überblendung der Tastenfläche beim Aufsetzen und beim Loslassen in Millisekunden (0: sofort). */
  readonly pressMs: number;
  readonly releaseMs: number;
  /** Blase der Tastenvorschau: Einblenden, Ausblenden, Verweilen nach dem Loslassen, Größe im unsichtbaren Zustand (1: ohne Zoom). */
  readonly bubbleInMs: number;
  readonly bubbleOutMs: number;
  readonly bubbleLingerMs: number;
  readonly bubbleStartScale: number;
  /** Eine Welle läuft von der Berührungsstelle über die Taste, statt die Fläche umzufärben. */
  readonly ripple: boolean;
  /** Die Blase schwebt über der Taste (ohne Hals) und deckt die Taste nicht ab. */
  readonly floating: boolean;
  /**
   * Mindestdauer ab dem Aufsetzen, die eine getippte Taste gedrückt gezeichnet bleibt und ihre Blase voll sichtbar steht
   * (Teil 29, in Teil 31 genauer gefasst). Ein schnelles Tippen dauert oft nur 30 bis 60 ms, also zwei bis vier Bilder; ohne
   * Mindestdauer war die Rückmeldung dann kaum zu sehen. Bei der Blase zählt das Verweilen nach dem Loslassen (bubbleLingerMs)
   * mit: Bei Gboard (100 ms, davon 70 Verweilen) wird sie schon 30 ms nach dem Aufsetzen weggenommen und steht dann noch 70 ms.
   * Auf das Tippen selbst wirkt das nicht: Das Zeichen steht beim Loslassen im Feld.
   */
  readonly holdMs: number;
  /** So lange wächst die Welle von der Berührungsstelle auf die ganze Taste (nur mit ripple). */
  readonly rippleGrowMs: number;

  constructor(pressMs: number, releaseMs: number, bubbleInMs: number, bubbleOutMs: number, bubbleLingerMs: number,
    bubbleStartScale: number, ripple: boolean, floating: boolean, holdMs: number, rippleGrowMs: number) {
    this.pressMs = pressMs;
    this.releaseMs = releaseMs;
    this.bubbleInMs = bubbleInMs;
    this.bubbleOutMs = bubbleOutMs;
    this.bubbleLingerMs = bubbleLingerMs;
    this.bubbleStartScale = bubbleStartScale;
    this.ripple = ripple;
    this.floating = floating;
    this.holdMs = holdMs;
    this.rippleGrowMs = rippleGrowMs;
  }
}

/**
 * Werte der drei Animationen, in der Reihenfolge von KeyAnimation (Teil 29 überarbeitet).
 *  - „iOS“: Taste und Blase sind beim Aufsetzen sofort da (ohne Übergang, wie bei iOS). Neu: Sie bleiben mindestens 70 ms
 *    stehen, die Blase blendet dann in 60 ms aus und die Taste in 90 ms zurück. Vorher verschwand beides im selben Bild wie
 *    das Loslassen; bei schnellem Tippen wirkte das abgehackt oder war gar nicht zu sehen.
 *  - „Sanft“: 160 ms Rückblende der Taste, Blase wächst in 80 ms von 90 % und blendet in 120 ms aus; mindestens 60 ms sichtbar.
 *  - „Gboard“: Die Welle wächst in 150 ms über die Taste und blendet in 180 ms aus. Die schwebende Blase wächst in 50 ms von
 *    80 % auf 100 %, bleibt nach dem Loslassen 70 ms stehen und schrumpft und verblasst in 60 ms; mindestens 100 ms sichtbar.
 */
const KEY_ANIM_SPECS: KeyAnimSpec[] = [
  new KeyAnimSpec(0, 90, 0, 60, 0, 1, false, false, 70, 0),
  new KeyAnimSpec(0, 160, 80, 120, 0, 0.9, false, false, 60, 0),
  new KeyAnimSpec(30, 180, 50, 60, 70, 0.8, true, true, 100, 150)
];

/** Ungültige Werte werden zur Voreinstellung „iOS“. */
export function keyAnimationOf(value: number): KeyAnimation {
  if (value === KeyAnimation.SOFT) {
    return KeyAnimation.SOFT;
  }
  return value === KeyAnimation.GBOARD ? KeyAnimation.GBOARD : KeyAnimation.IOS;
}

export function keyAnimSpecOf(animation: KeyAnimation): KeyAnimSpec {
  return KEY_ANIM_SPECS[animation];
}

/** Randlinie der Tasten. */
export enum EdgeLevel {
  OFF = 0,
  THIN = 1,
  STRONG = 2
}

const EDGE_WIDTHS: number[] = [0, 0.5, 1.2];

export function edgeLevelOf(value: number): EdgeLevel {
  if (value === EdgeLevel.OFF) {
    return EdgeLevel.OFF;
  }
  return value === EdgeLevel.STRONG ? EdgeLevel.STRONG : EdgeLevel.THIN;
}

/** Breite der Randlinie in vp. */
export function edgeWidthOf(level: EdgeLevel): number {
  return EDGE_WIDTHS[level];
}

/** Einhandmodus: schmale Tastatur an einer Seite des Handys. */
export enum OneHand {
  OFF = 0,
  LEFT = 1,
  RIGHT = 2
}

export function oneHandOf(value: number): OneHand {
  if (value === OneHand.LEFT) {
    return OneHand.LEFT;
  }
  return value === OneHand.RIGHT ? OneHand.RIGHT : OneHand.OFF;
}

/** Stärke der Vibration bei einem Tastendruck. */
export enum HapticLevel {
  OFF = 0,
  LIGHT = 1,
  MEDIUM = 2,
  STRONG = 3
}

/** Dauer des Impulses in Millisekunden; „Mittel“ ist der Wert, den die Tastatur schon vor Teil 19 benutzt hat. */
const HAPTIC_MS: number[] = [0, 5, 9, 16];

export function hapticLevelOf(value: number): HapticLevel {
  if (value === HapticLevel.OFF) {
    return HapticLevel.OFF;
  }
  if (value === HapticLevel.LIGHT) {
    return HapticLevel.LIGHT;
  }
  return value === HapticLevel.STRONG ? HapticLevel.STRONG : HapticLevel.MEDIUM;
}

export function hapticMsOf(level: HapticLevel): number {
  return HAPTIC_MS[level];
}

/** Lautstärke des Tastentons (der Ton selbst ist ein kurzer Klick, der im Code erzeugt wird). */
export enum SoundLevel {
  OFF = 0,
  SOFT = 1,
  MEDIUM = 2,
  LOUD = 3
}

/** Faktor 0 bis 1 für SoundPool; er wirkt zusätzlich zur Medien-Lautstärke des Geräts. */
const SOUND_VOLUMES: number[] = [0, 0.18, 0.45, 0.9];

export function soundLevelOf(value: number): SoundLevel {
  if (value === SoundLevel.SOFT) {
    return SoundLevel.SOFT;
  }
  if (value === SoundLevel.MEDIUM) {
    return SoundLevel.MEDIUM;
  }
  return value === SoundLevel.LOUD ? SoundLevel.LOUD : SoundLevel.OFF;
}

export function soundVolumeOf(level: SoundLevel): number {
  return SOUND_VOLUMES[level];
}

/** Anzahl der Akzentfarben einschließlich „System“ (Nummer 0). */
export const ACCENT_COUNT: number = 7;

/**
 * Farben der Akzentfarbe. Nummer 0 ist die Farbe des Systems (leer, die Oberfläche nimmt dann $r('sys.color.brand')).
 * Die anderen sind so gewählt, dass weiße Schrift (Enter-Taste) und die Farbe als Schrift auf der hellen und der
 * dunklen Tastaturfläche mindestens 3 : 1 Kontrast haben (der Test rechnet das nach).
 */
const ACCENT_HEX: string[] = ['', '#2D6CDF', '#0E8F8B', '#2A9355', '#D9650F', '#D64545', '#7B5CD6'];

export function accentIdOf(value: number): number {
  const id: number = Math.round(value);
  return id >= 0 && id < ACCENT_COUNT ? id : 0;
}

/** Die Farbe als „#RRGGBB“; undefined für „System“. */
export function accentHexOf(id: number): string | undefined {
  const hex: string = ACCENT_HEX[accentIdOf(id)];
  return hex.length === 0 ? undefined : hex;
}
