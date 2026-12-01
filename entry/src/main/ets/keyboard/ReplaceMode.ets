/**
 * Teil 62: Wie die Tastatur ein Wort im Feld ersetzt (Autokorrektur, Tipp auf einen Vorschlag).
 *
 * Bisher sind es zwei Aufrufe nacheinander: das Ende des Wortes löschen, den neuen Text einfügen. Manche Eingabefelder (der Live-Chat
 * in EasyAbroad) zeichnen sich nach jeder Änderung neu und verlieren dabei das Einfügen, das kurz nach dem Löschen kommt: aus „gehz“
 * wird „geh“ statt „geht“. Die drei weiteren Arten sind ein Weg, das herauszufinden, welcher in solchen Feldern trägt. Die
 * Voreinstellung bleibt die bisherige Art, damit sich in allen anderen Apps nichts ändert.
 */
export enum ReplaceMode {
  /** Wie bisher: Löschen, dann Einfügen als zwei Aufträge in der Warteschlange. */
  DIRECT = 0,
  /** Löschen, kurze Pause, dann Einfügen; das Feld hat Zeit, sich nach dem Löschen neu zu zeichnen. */
  PAUSE = 1,
  /** Das Wort markieren und den neuen Text darüber einfügen; es gibt kein Löschen und damit keinen Zwischenstand ohne Wort. */
  MARK = 2,
  /** Das Wort als Vorschautext (wie bei einer Eingabemethode mit Markierung des Wortes) setzen und dann übernehmen. */
  PREVIEW = 3
}

/** Bringt eine Zahl von außen (Datei, Verbindung) auf eine gültige Ersetzungsart; Ungültiges ergibt die bisherige Art. */
export function replaceModeOf(value: number): ReplaceMode {
  switch (Math.round(value)) {
    case ReplaceMode.PAUSE:
      return ReplaceMode.PAUSE;
    case ReplaceMode.MARK:
      return ReplaceMode.MARK;
    case ReplaceMode.PREVIEW:
      return ReplaceMode.PREVIEW;
    default:
      return ReplaceMode.DIRECT;
  }
}
