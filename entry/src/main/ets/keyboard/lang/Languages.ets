/**
 * Die Sprachen der Tastatur (Teil 26). Eine Sprache ist eine Kennung als Zeichenkette:
 *  - 'de'    Deutsch (QWERTZ, Standard oder erweitert)
 *  - 'en'    Englisch (QWERTY)
 *  - 'ar'    Arabisch mit arabischer Tastenbelegung
 *  - 'ar-tr' Arabisch transkribiert: deutsche Tasten, die Ausgabe ist arabische Schrift
 * Welche davon aktiv sind, entscheidet der Nutzer in der App; die Tastatur wechselt nur zwischen den aktiven.
 */

export const LANG_DE: string = 'de';
export const LANG_EN: string = 'en';
export const LANG_AR: string = 'ar';
export const LANG_AR_TR: string = 'ar-tr';

/** Alle Sprachen in der Reihenfolge, in der sie wechseln und in der Liste der aktiven stehen. */
export const ALL_LANGUAGES: string[] = [LANG_DE, LANG_EN, LANG_AR, LANG_AR_TR];

/** Belegung der deutschen Tastatur: wie bisher oder mit Ä, Ö, Ü und ß direkt auf den Buchstabenreihen. */
export enum GermanLayout {
  STANDARD = 0,
  EXTENDED = 1
}

export function germanLayoutOf(value: number): GermanLayout {
  return value === GermanLayout.EXTENDED ? GermanLayout.EXTENDED : GermanLayout.STANDARD;
}

export function isKnownLanguage(language: string): boolean {
  return ALL_LANGUAGES.includes(language);
}

/** Eine gespeicherte Kennung als gültige Sprache; Unbekanntes wird Deutsch. */
export function languageOf(language: string): string {
  return isKnownLanguage(language) ? language : LANG_DE;
}

/** Ist die Ausgabe arabische Schrift (arabisch oder transkribiert)? */
export function isArabicScript(language: string): boolean {
  return language === LANG_AR || language === LANG_AR_TR;
}

/** Hat die Sprache lateinische Tasten in deutscher Anordnung (Deutsch und die Umschrift)? */
export function usesGermanKeys(language: string): boolean {
  return language === LANG_DE || language === LANG_AR_TR;
}

/**
 * Welches Wörterbuch gehört zur Sprache? Deutsch und Englisch haben je eines, Arabisch und die Umschrift teilen sich das
 * arabische (die Umschrift schreibt arabische Schrift). undefined: kein Wörterbuch, keine Vorschläge.
 */
export function dictionaryLanguage(language: string): string | undefined {
  if (language === LANG_DE || language === LANG_EN) {
    return language;
  }
  if (language === LANG_AR || language === LANG_AR_TR) {
    return LANG_AR;
  }
  return undefined;
}

/** Gibt es zur Sprache Wischen (Wörter aus dem Fingerweg über lateinische Tasten)? */
export function hasSwipe(language: string): boolean {
  return language === LANG_DE || language === LANG_EN;
}

/**
 * Welche Wörterbücher werden gebraucht? Die der aktiven Sprachen; mit zweisprachigen Vorschlägen immer Deutsch und
 * Englisch zusammen (wenn eine davon aktiv ist).
 */
export function dictionaryLanguagesOf(active: string[], bilingual: boolean): string[] {
  const result: string[] = [];
  for (let i: number = 0; i < active.length; i++) {
    const dict: string | undefined = dictionaryLanguage(active[i]);
    if (dict !== undefined && !result.includes(dict)) {
      result.push(dict);
    }
  }
  if (bilingual && (result.includes(LANG_DE) || result.includes(LANG_EN))) {
    if (!result.includes(LANG_DE)) {
      result.push(LANG_DE);
    }
    if (!result.includes(LANG_EN)) {
      result.push(LANG_EN);
    }
  }
  return result;
}

/** Schreibt die Sprache Groß- und Kleinbuchstaben, sodass die Satzanfang-Automatik Sinn hat? */
export function hasCaseAutomation(language: string): boolean {
  return language === LANG_DE || language === LANG_EN;
}

/** Hat die Tastatur der Sprache eine Umschalttaste? Arabisch hat keine; die Umschrift nutzt sie für Varianten. */
export function hasShiftKey(language: string): boolean {
  return language !== LANG_AR;
}

/** Kurzzeichen für die Leertaste und das Sprachfeld der Leiste. */
export function languageTag(language: string): string {
  switch (language) {
    case LANG_EN:
      return 'EN';
    case LANG_AR:
      return 'AR';
    case LANG_AR_TR:
      return 'a→ع';
    default:
      return 'DE';
  }
}

/** Name der Sprache in ihrer eigenen Schrift (Beschriftung der Leertaste für Sprachausgaben). */
export function languageLabelOf(language: string): string {
  switch (language) {
    case LANG_EN:
      return 'English';
    case LANG_AR:
      return 'العربية';
    case LANG_AR_TR:
      return 'Arabisch (Umschrift)';
    default:
      return 'Deutsch';
  }
}

/**
 * Liest eine gespeicherte Liste (durch Komma getrennt) in die gültigen, nicht doppelten Sprachen in der Reihenfolge von
 * ALL_LANGUAGES. Eine leere oder unbrauchbare Liste ergibt Deutsch, denn mindestens eine Sprache muss aktiv sein.
 */
export function parseActive(text: string): string[] {
  const parts: string[] = text.split(',');
  const result: string[] = [];
  for (let i: number = 0; i < ALL_LANGUAGES.length; i++) {
    for (let p: number = 0; p < parts.length; p++) {
      if (parts[p].trim() === ALL_LANGUAGES[i]) {
        result.push(ALL_LANGUAGES[i]);
        break;
      }
    }
  }
  if (result.length === 0) {
    result.push(LANG_DE);
  }
  return result;
}

export function joinActive(list: string[]): string {
  return list.join(',');
}

export function isActive(list: string[], language: string): boolean {
  return list.includes(language);
}

/** Die Liste mit der Sprache ein- oder ausgeschaltet; die letzte aktive Sprache lässt sich nicht ausschalten. */
export function withActive(list: string[], language: string, on: boolean): string[] {
  if (!isKnownLanguage(language)) {
    return list;
  }
  const result: string[] = [];
  for (let i: number = 0; i < ALL_LANGUAGES.length; i++) {
    const entry: string = ALL_LANGUAGES[i];
    const wanted: boolean = entry === language ? on : list.includes(entry);
    if (wanted) {
      result.push(entry);
    }
  }
  return result.length === 0 ? list : result;
}

/** Die nächste aktive Sprache nach der aktuellen (im Kreis); ohne Auswahl bleibt es bei der aktuellen. */
export function nextLanguage(active: string[], current: string): string {
  if (active.length === 0) {
    return current;
  }
  const at: number = active.indexOf(current);
  if (at < 0) {
    return active[0];
  }
  return active[(at + 1) % active.length];
}

/** Die Sprache, die gelten soll, wenn die gewünschte nicht aktiv ist: die erste aktive. */
export function usableLanguage(active: string[], wanted: string): string {
  if (active.includes(wanted)) {
    return wanted;
  }
  return active.length > 0 ? active[0] : LANG_DE;
}
