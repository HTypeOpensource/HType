/** So viele Einträge hält der Verlauf höchstens (fixierte eingerechnet). */
export const CLIP_MAX_ENTRIES: number = 20;
/** So viele Einträge dürfen fixiert sein; so bleibt immer Platz für neue. */
export const CLIP_MAX_PINNED: number = 10;
/** Nicht fixierte Einträge werden nach dieser Zeit gelöscht (eine Stunde). */
export const CLIP_MAX_AGE_MS: number = 3600000;
/** Längere Texte nimmt der Verlauf nicht auf. */
export const CLIP_MAX_CHARS: number = 5000;
/** So viele Zeichen eines Eintrags zeigt die Liste höchstens. */
export const CLIP_PREVIEW_CHARS: number = 160;
/** Geht die Uhr um mehr als diese Zeit nach, gilt ein Eintrag als gerade eben gespeichert. */
const CLOCK_SKEW_MS: number = 60000;

/** Ergebnis von add(). */
export enum ClipAdd {
  /** Neuer Eintrag. */
  ADDED = 0,
  /** Der Text stand schon im Verlauf und steht jetzt ganz oben. */
  MOVED = 1,
  /** Der Text ist leer oder besteht nur aus Leerraum. */
  EMPTY = 2,
  /** Der Text ist länger als CLIP_MAX_CHARS. */
  TOO_LONG = 3
}

/** Ergebnis von togglePin(). */
export enum ClipPin {
  PINNED = 0,
  UNPINNED = 1,
  /** Es sind schon CLIP_MAX_PINNED Einträge fixiert. */
  LIMIT = 2,
  /** Den Eintrag gibt es nicht (mehr). */
  MISSING = 3
}

/** Was die Leiste zur Zwischenablage zuletzt melden soll. */
export enum ClipNotice {
  NONE = 0,
  /** Die Zwischenablage enthält keinen Text. */
  EMPTY = 1,
  /** Der Text ist zu lang für den Verlauf. */
  TOO_LONG = 2,
  /** Das System hat das Lesen nicht freigegeben oder das Lesen ist fehlgeschlagen. */
  READ_FAILED = 3,
  /** Es sind schon alle Plätze zum Fixieren belegt. */
  PIN_LIMIT = 4,
  /** Nach „Leeren“ sind nur noch fixierte Einträge übrig. */
  KEPT_PINNED = 5,
  /** Der Text der Zwischenablage steht jetzt im Verlauf; ein Tippen auf den Eintrag fügt ihn ein (Teil 29). */
  STORED = 6
}

/** Ein Eintrag, wie ihn die Oberfläche sieht (unveränderlich). */
export class ClipItem {
  readonly id: number;
  readonly text: string;
  /** Kurzfassung für die Liste: eine Zeile, Leerraum zusammengefasst, auf CLIP_PREVIEW_CHARS gekürzt. */
  readonly preview: string;
  readonly pinned: boolean;
  /** Zeitpunkt (Millisekunden seit 1970), zu dem der Eintrag zuletzt übernommen wurde. */
  readonly savedAt: number;

  constructor(id: number, text: string, pinned: boolean, savedAt: number) {
    this.id = id;
    this.text = text;
    this.preview = previewOf(text);
    this.pinned = pinned;
    this.savedAt = savedAt;
  }
}

/** Ein Eintrag aus einer Sicherung, bevor er in den Verlauf kommt. */
export class ClipRestore {
  readonly text: string;
  readonly savedAt: number;

  constructor(text: string, savedAt: number) {
    this.text = text;
    this.savedAt = savedAt;
  }
}

/** Kurzfassung eines Textes für die Liste. */
export function previewOf(text: string): string {
  let out: string = '';
  let space: boolean = true;
  for (let i: number = 0; i < text.length && out.length <= CLIP_PREVIEW_CHARS; i++) {
    const c: string = text.charAt(i);
    const blank: boolean = c === ' ' || c === '\n' || c === '\r' || c === '\t';
    if (blank) {
      if (!space) {
        out += ' ';
      }
      space = true;
    } else {
      out += c;
      space = false;
    }
  }
  out = out.trim();
  if (out.length > CLIP_PREVIEW_CHARS) {
    return out.substring(0, CLIP_PREVIEW_CHARS - 1) + '…';
  }
  return out;
}

class ClipEntry {
  readonly id: number;
  readonly text: string;
  pinned: boolean;
  savedAt: number;

  constructor(id: number, text: string, pinned: boolean, savedAt: number) {
    this.id = id;
    this.text = text;
    this.pinned = pinned;
    this.savedAt = savedAt;
  }
}

/**
 * Der Verlauf der Zwischenablage: die letzten 20 Texte, neueste zuerst; bis zu 10 davon lassen sich fixieren
 * (sie stehen oben und bleiben, bis man sie löscht). Nicht fixierte Einträge verfallen nach einer Stunde.
 * Dieselben Texte stehen nur einmal drin: Wird ein Text erneut übernommen, rückt er nach oben.
 *
 * Die Klasse kennt weder Oberfläche noch Dateien noch Uhr: Die Uhrzeit kommt als Parameter, die Ablage
 * (ClipboardStorage) liest und schreibt nur die fixierten Einträge. Inhalte werden nie protokolliert.
 */
export class ClipboardHistory {
  /** Nach savedAt absteigend (neueste zuerst). */
  private entries: ClipEntry[] = [];
  private nextId: number = 1;
  private pinnedDirty: boolean = false;

  size(): number {
    return this.entries.length;
  }

  pinnedCount(): number {
    let count: number = 0;
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].pinned) {
        count++;
      }
    }
    return count;
  }

  /**
   * Nimmt einen Text auf. Leerer oder zu langer Text kommt nicht hinein. Ist der Verlauf voll, fällt der älteste
   * nicht fixierte Eintrag heraus (es gibt immer einen, weil höchstens CLIP_MAX_PINNED Einträge fixiert sind).
   */
  add(text: string, now: number): ClipAdd {
    if (text.trim().length === 0) {
      return ClipAdd.EMPTY;
    }
    if (text.length > CLIP_MAX_CHARS) {
      return ClipAdd.TOO_LONG;
    }
    this.purge(now);
    for (let i: number = 0; i < this.entries.length; i++) {
      const existing: ClipEntry = this.entries[i];
      if (existing.text === text) {
        existing.savedAt = now;
        this.entries.splice(i, 1);
        this.entries.unshift(existing);
        if (existing.pinned) {
          this.pinnedDirty = true;
        }
        return ClipAdd.MOVED;
      }
    }
    this.entries.unshift(new ClipEntry(this.nextId++, text, false, now));
    while (this.entries.length > CLIP_MAX_ENTRIES) {
      if (!this.dropOldestUnpinned()) {
        break;
      }
    }
    return ClipAdd.ADDED;
  }

  /** Löscht einen Eintrag; wahr, wenn es ihn gab. */
  remove(id: number): boolean {
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].id === id) {
        if (this.entries[i].pinned) {
          this.pinnedDirty = true;
        }
        this.entries.splice(i, 1);
        return true;
      }
    }
    return false;
  }

  /**
   * Fixiert einen Eintrag oder löst die Fixierung. Ein gelöster Eintrag bekommt eine frische Stunde, sonst wäre
   * er sofort abgelaufen.
   */
  togglePin(id: number, now: number): ClipPin {
    this.purge(now);
    const entry: ClipEntry | undefined = this.find(id);
    if (entry === undefined) {
      return ClipPin.MISSING;
    }
    if (entry.pinned) {
      entry.pinned = false;
      entry.savedAt = now;
      this.pinnedDirty = true;
      return ClipPin.UNPINNED;
    }
    if (this.pinnedCount() >= CLIP_MAX_PINNED) {
      return ClipPin.LIMIT;
    }
    entry.pinned = true;
    this.pinnedDirty = true;
    return ClipPin.PINNED;
  }

  /** Löscht alle nicht fixierten Einträge; Ergebnis: wie viele. */
  clearUnpinned(): number {
    const before: number = this.entries.length;
    this.entries = this.entries.filter((entry: ClipEntry): boolean => entry.pinned);
    return before - this.entries.length;
  }

  /** Löscht alles, auch die fixierten Einträge. */
  clearAll(): void {
    if (this.pinnedCount() > 0) {
      this.pinnedDirty = true;
    }
    this.entries = [];
  }

  /** Löscht abgelaufene nicht fixierte Einträge; wahr, wenn etwas gelöscht wurde. */
  purge(now: number): boolean {
    const before: number = this.entries.length;
    for (let i: number = 0; i < this.entries.length; i++) {
      const entry: ClipEntry = this.entries[i];
      if (entry.savedAt > now + CLOCK_SKEW_MS) {
        // Die Uhr wurde zurückgestellt: Der Eintrag gilt als gerade eben gespeichert.
        entry.savedAt = now;
      }
    }
    this.entries = this.entries.filter((entry: ClipEntry): boolean =>
      entry.pinned || now - entry.savedAt < CLIP_MAX_AGE_MS);
    return this.entries.length !== before;
  }

  /** Der Text eines Eintrags, undefined wenn es ihn nicht (mehr) gibt. */
  textOf(id: number): string | undefined {
    const entry: ClipEntry | undefined = this.find(id);
    return entry === undefined ? undefined : entry.text;
  }

  /** Die Einträge für die Anzeige: fixierte zuerst, dann die übrigen, jeweils neueste zuerst. */
  items(now: number): ClipItem[] {
    this.purge(now);
    const out: ClipItem[] = [];
    for (let i: number = 0; i < this.entries.length; i++) {
      const e: ClipEntry = this.entries[i];
      if (e.pinned) {
        out.push(new ClipItem(e.id, e.text, true, e.savedAt));
      }
    }
    for (let i: number = 0; i < this.entries.length; i++) {
      const e: ClipEntry = this.entries[i];
      if (!e.pinned) {
        out.push(new ClipItem(e.id, e.text, false, e.savedAt));
      }
    }
    return out;
  }

  /** Nur die fixierten Einträge (das, was die Ablage sichert), neueste zuerst. */
  pinnedItems(): ClipItem[] {
    const out: ClipItem[] = [];
    for (let i: number = 0; i < this.entries.length; i++) {
      const e: ClipEntry = this.entries[i];
      if (e.pinned) {
        out.push(new ClipItem(e.id, e.text, true, e.savedAt));
      }
    }
    return out;
  }

  /**
   * Ersetzt die fixierten Einträge durch die aus einer Sicherung (nicht fixierte bleiben). Ungültige Einträge
   * (leer, zu lang, doppelt) und alles über CLIP_MAX_PINNED hinaus werden übersprungen. Ändert nichts an
   * „pinnedChanged“, weil der Stand von der Platte kommt.
   */
  replacePinned(saved: ClipRestore[], now: number): void {
    const unpinned: ClipEntry[] = this.entries.filter((entry: ClipEntry): boolean => !entry.pinned);
    const restored: ClipEntry[] = [];
    for (let i: number = 0; i < saved.length && restored.length < CLIP_MAX_PINNED; i++) {
      const item: ClipRestore = saved[i];
      if (item.text.trim().length === 0 || item.text.length > CLIP_MAX_CHARS) {
        continue;
      }
      let seen: boolean = false;
      for (let k: number = 0; k < restored.length; k++) {
        if (restored[k].text === item.text) {
          seen = true;
          break;
        }
      }
      if (seen) {
        continue;
      }
      restored.push(new ClipEntry(this.nextId++, item.text, true, Math.min(item.savedAt, now)));
    }
    // Ein Text, der schon nicht fixiert im Verlauf steht, geht in der fixierten Fassung auf.
    const rest: ClipEntry[] = unpinned.filter((entry: ClipEntry): boolean => {
      for (let k: number = 0; k < restored.length; k++) {
        if (restored[k].text === entry.text) {
          return false;
        }
      }
      return true;
    });
    const merged: ClipEntry[] = restored.concat(rest);
    merged.sort((a: ClipEntry, b: ClipEntry): number => b.savedAt - a.savedAt);
    this.entries = merged;
    this.pinnedDirty = false;
  }

  /** Hat sich seit dem letzten Aufruf etwas an den fixierten Einträgen geändert? Setzt die Meldung zurück. */
  takePinnedChange(): boolean {
    const value: boolean = this.pinnedDirty;
    this.pinnedDirty = false;
    return value;
  }

  private find(id: number): ClipEntry | undefined {
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].id === id) {
        return this.entries[i];
      }
    }
    return undefined;
  }

  /** Entfernt den ältesten nicht fixierten Eintrag; falsch, wenn es keinen gibt. */
  private dropOldestUnpinned(): boolean {
    for (let i: number = this.entries.length - 1; i >= 0; i--) {
      if (!this.entries[i].pinned) {
        this.entries.splice(i, 1);
        return true;
      }
    }
    return false;
  }
}
