import { KeyboardSettings, SettingKey } from '../KeyboardSettings';
import { KeyboardState } from '../KeyboardState';
import {
  accentIdOf, edgeLevelOf, glassLevelOf, hapticLevelOf, keyAnimationOf, oneHandOf, soundLevelOf, themeModeOf
} from './Appearance';

/**
 * Ändert das Erscheinungsbild und die Rückmeldung (Teil 19): prüft den Wert, speichert ihn und setzt ihn im Zustand,
 * damit die Oberfläche sofort folgt. Die Schnelleinstellungen und die Knöpfe des Einhandmodus rufen diese eine Methode.
 */
export class LookActions {
  private readonly state: KeyboardState;
  private readonly settings: KeyboardSettings;

  constructor(state: KeyboardState, settings: KeyboardSettings) {
    this.state = state;
    this.settings = settings;
  }

  /** Der aktuelle Wert einer Einstellung als Zahl (für die Auswahlzeilen der Oberfläche); -1 bei einem unbekannten Schlüssel. */
  valueOf(key: SettingKey): number {
    switch (key) {
      case SettingKey.THEME_MODE:
        return this.state.themeMode;
      case SettingKey.GLASS:
        return this.state.glass;
      case SettingKey.ACCENT:
        return this.state.accentId;
      case SettingKey.EDGE:
        return this.state.edge;
      case SettingKey.ONE_HAND:
        return this.state.oneHand;
      case SettingKey.HAPTIC_LEVEL:
        return this.state.hapticLevel;
      case SettingKey.SOUND_LEVEL:
        return this.state.soundLevel;
      case SettingKey.KEY_ANIMATION:
        return this.state.keyAnimation;
      default:
        return -1;
    }
  }

  /** Eine Einstellung setzen; ein ungültiger Wert wird zur nächsten gültigen Stufe, ein unbekannter Schlüssel ignoriert. */
  set(key: SettingKey, value: number): void {
    switch (key) {
      case SettingKey.THEME_MODE: {
        const mode = themeModeOf(value);
        this.settings.setNumber(key, mode);
        this.state.themeMode = mode;
        break;
      }
      case SettingKey.GLASS: {
        const level = glassLevelOf(value);
        this.settings.setNumber(key, level);
        this.state.glass = level;
        break;
      }
      case SettingKey.ACCENT: {
        const id: number = accentIdOf(value);
        this.settings.setNumber(key, id);
        this.state.setAccent(id);
        break;
      }
      case SettingKey.EDGE: {
        const level = edgeLevelOf(value);
        this.settings.setNumber(key, level);
        this.state.edge = level;
        break;
      }
      case SettingKey.ONE_HAND: {
        const side = oneHandOf(value);
        if (side === this.state.oneHand) {
          break;
        }
        this.settings.setNumber(key, side);
        this.state.oneHand = side;
        // Die Tastenfläche wird schmaler oder wieder breit: neues Layout, laufende Berührungen enden.
        this.state.relayout();
        break;
      }
      case SettingKey.HAPTIC_LEVEL: {
        const level = hapticLevelOf(value);
        this.settings.setNumber(key, level);
        this.state.hapticLevel = level;
        this.state.refreshFeedback();
        break;
      }
      case SettingKey.SOUND_LEVEL: {
        const level = soundLevelOf(value);
        this.settings.setNumber(key, level);
        this.state.soundLevel = level;
        this.state.refreshFeedback();
        break;
      }
      case SettingKey.KEY_ANIMATION: {
        const animation = keyAnimationOf(value);
        this.settings.setNumber(key, animation);
        this.state.keyAnimation = animation;
        break;
      }
      default:
        break;
    }
  }
}
