import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Log';
import { KeySound } from './feedback/KeySound';
import { KeyboardState } from './KeyboardState';
import { hapticMsOf, soundVolumeOf } from './look/Appearance';

const MAX_FAILURES: number = 3;

/**
 * Rückmeldung bei einem Tastendruck: ein kurzer Vibrationsimpuls und, wenn eingeschaltet, ein Klick. Beides folgt den
 * Stufen im Zustand (Vibration: aus bis kräftig, Ton: aus bis laut), die Aufrufer fragen vorher nur noch „state.haptics“
 * (eines von beiden ist an). Ob der Vibrationsdienst im Tastaturprozess erreichbar ist, habe ich nicht geprüft; nach
 * drei Fehlschlägen schaltet sich die Vibration still ab, damit sie nie die Eingabe bremst. Für den Ton gilt dasselbe
 * (siehe KeySound).
 */
export class Haptics {
  private readonly state: KeyboardState;
  private readonly sound: KeySound = new KeySound();
  private failures: number = 0;

  constructor(state: KeyboardState) {
    this.state = state;
  }

  /** Cache-Ordner der Tastatur, in dem der erzeugte Klick liegt. */
  attach(cacheDir: string): void {
    this.sound.attach(cacheDir);
  }

  tick(): void {
    const ms: number = hapticMsOf(this.state.hapticLevel);
    if (ms > 0) {
      this.vibrate(ms);
    }
    const volume: number = soundVolumeOf(this.state.soundLevel);
    if (volume > 0) {
      this.sound.play(volume);
    }
  }

  release(): void {
    this.sound.release();
  }

  private vibrate(ms: number): void {
    if (this.failures >= MAX_FAILURES) {
      return;
    }
    try {
      const effect: vibrator.VibrateTime = { type: 'time', duration: ms };
      const attribute: vibrator.VibrateAttribute = { id: 0, usage: 'touch' };
      vibrator.startVibration(effect, attribute).catch((err: BusinessError): void => {
        this.failures++;
        if (this.failures === MAX_FAILURES) {
          Log.fail('Haptik', 'Vibration nicht verfügbar, schalte ab', err);
        }
      });
    } catch (e) {
      this.failures++;
      if (this.failures === MAX_FAILURES) {
        Log.fail('Haptik', 'Vibration nicht verfügbar, schalte ab', e as Error);
      }
    }
  }
}
