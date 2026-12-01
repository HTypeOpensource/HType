import { systemDateTime } from '@kit.BasicServicesKit';
import { Log } from './Log';

const NANOS_PER_MILLI: number = 1000000;

/**
 * Zeitmesser für Messungen im Millisekundenbereich. Date.now() zählt nur ganze Millisekunden und springt mit
 * der Uhrzeit; die Systemlaufzeit in Nanosekunden ist dafür genauer. Fällt sie aus, wird einmal protokolliert
 * und danach Date.now() genommen.
 */
export class Clock {
  private static preciseWorks: boolean = true;

  /** Millisekunden mit Nachkommastellen, nur für Zeitunterschiede zu gebrauchen. */
  static nowMs(): number {
    if (Clock.preciseWorks) {
      try {
        return systemDateTime.getUptime(systemDateTime.TimeType.ACTIVE, true) / NANOS_PER_MILLI;
      } catch (e) {
        Clock.preciseWorks = false;
        Log.fail('Uhr', 'Systemlaufzeit nicht lesbar, nutze Date.now()', e as Error);
      }
    }
    return Date.now();
  }
}
