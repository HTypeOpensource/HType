import { LANG_AR, LANG_EN } from './lang/Languages';

/** Kennungen der beiden Untermodi, die die Tastatur beim System anmeldet (siehe input_method_config). */
export const SUBTYPE_DE: string = 'de_DE';
export const SUBTYPE_EN: string = 'en_US';

/**
 * Welchen Untermodus die Tastatur beim System einstellen soll, wenn sie in die Sprache wechselt; undefined, wenn nichts zu
 * tun ist (Teil 32). „seen“ ist der Untermodus, den das System zuletzt gemeldet oder die Tastatur zuletzt gesetzt hat. Vorher
 * rief jeder Sprachwechsel das System auf, auch wenn das System den Wechsel selbst ausgelöst hatte und längst im richtigen
 * Untermodus stand; dieser Rückruf an das System war überflüssig und konnte es dazu bringen, die Tastatur neu aufzubauen.
 * Die rein arabische Tastatur hat keinen Untermodus des Systems; er bleibt, wie er ist.
 */
export function subtypeToSwitch(language: string, seen: string): string | undefined {
  if (language === LANG_AR) {
    return undefined;
  }
  const id: string = language === LANG_EN ? SUBTYPE_EN : SUBTYPE_DE;
  return id === seen ? undefined : id;
}
