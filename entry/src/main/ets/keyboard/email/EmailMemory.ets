import { Log } from '../../common/Log';
import { PersonalFileIo } from '../predict/PersonalDictionary';

/** Name der Datei mit den gemerkten E-Mail-Adressen (liegt im App-Speicher, verlässt das Gerät nie). */
export const EMAIL_FILE: string = 'emails.json';
/** So viele Adressen merkt sich die Tastatur höchstens; die am längsten nicht benutzte fällt heraus. */
export const EMAIL_MAX: number = 30;
/** Längere Adressen merkt sie sich nicht (das mitgelesene Textende ist ohnehin kürzer). */
export const EMAIL_MAX_CHARS: number = 80;

const FORMAT_NAME: string = 'tasta-emails';
const FORMAT_VERSION: number = 1;
const TAG: string = 'E-Mail';

class EmailJson {
  a: string = '';
  n: number = 0;
  t: number = 0;
}

class EmailFileJson {
  format: string = '';
  version: number = 0;
  list: EmailJson[] = [];
}

/** Eine gemerkte Adresse. */
export class EmailEntry {
  readonly address: string;
  /** Wie oft die Adresse eingegeben oder aus der Leiste gewählt wurde. */
  count: number;
  /** Zeitpunkt der letzten Nutzung (Millisekunden seit 1970). */
  usedAt: number;

  constructor(address: string, count: number, usedAt: number) {
    this.address = address;
    this.count = count;
    this.usedAt = usedAt;
  }
}

function isLocalChar(c: number): boolean {
  return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 46 || c === 95 || c === 37 ||
    c === 43 || c === 45;
}

function isDomainChar(c: number): boolean {
  return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 45;
}

/** Zeichen, aus denen eine Adresse bestehen kann (Buchstaben, Ziffern, . _ % + - und @). */
export function isEmailChar(c: number): boolean {
  return isLocalChar(c) || c === 64;
}

/**
 * Ist der Text eine vollständige E-Mail-Adresse? Genau ein „@“, davor 1 bis 64 erlaubte Zeichen (kein Punkt am Rand), dahinter
 * eine Domain aus mindestens zwei Teilen, deren letzter aus mindestens zwei Buchstaben besteht.
 */
export function isEmailAddress(text: string): boolean {
  if (text.length < 6 || text.length > EMAIL_MAX_CHARS) {
    return false;
  }
  const at: number = text.indexOf('@');
  if (at < 1 || at > 64 || at !== text.lastIndexOf('@')) {
    return false;
  }
  if (text.charCodeAt(0) === 46 || text.charCodeAt(at - 1) === 46) {
    return false;
  }
  for (let i: number = 0; i < at; i++) {
    if (!isLocalChar(text.charCodeAt(i))) {
      return false;
    }
  }
  const domain: string = text.substring(at + 1);
  const parts: string[] = domain.split('.');
  if (parts.length < 2) {
    return false;
  }
  for (let p: number = 0; p < parts.length; p++) {
    const part: string = parts[p];
    if (part.length === 0 || part.charCodeAt(0) === 45 || part.charCodeAt(part.length - 1) === 45) {
      return false;
    }
    for (let i: number = 0; i < part.length; i++) {
      if (!isDomainChar(part.charCodeAt(i))) {
        return false;
      }
    }
  }
  const last: string = parts[parts.length - 1];
  if (last.length < 2) {
    return false;
  }
  for (let i: number = 0; i < last.length; i++) {
    const c: number = last.charCodeAt(i);
    if (!((c >= 65 && c <= 90) || (c >= 97 && c <= 122))) {
      return false;
    }
  }
  return true;
}

/** Die Adresse in der Form, in der sie gemerkt wird: Domain klein geschrieben, der Teil vor dem „@“ wie getippt. */
export function normalizeEmail(text: string): string {
  const at: number = text.indexOf('@');
  if (at < 0) {
    return text;
  }
  return text.substring(0, at) + '@' + text.substring(at + 1).toLowerCase();
}

/** Die Domain einer Adresse (klein geschrieben), leer ohne „@“. */
export function domainOf(address: string): string {
  const at: number = address.indexOf('@');
  return at < 0 ? '' : address.substring(at + 1).toLowerCase();
}

/**
 * Das Gedächtnis für E-Mail-Adressen (Teil 30): Adressen, die der Nutzer eingegeben hat, mit Zähler und letzter Nutzung. Die
 * Tastatur bietet sie in E-Mail-Feldern an. Die Liste liegt als kleine Datei im App-Speicher (kein Netz, keine andere App
 * kann sie lesen) und lässt sich in der App löschen. Adressen werden nie protokolliert.
 */
export class EmailMemory {
  private entries: EmailEntry[] = [];
  private io: PersonalFileIo | undefined = undefined;
  private stamp: string = '';
  private dirty: boolean = false;

  /** Verbindet die Datei und liest, was dort liegt. */
  attach(io: PersonalFileIo): void {
    this.io = io;
    this.load();
  }

  size(): number {
    return this.entries.length;
  }

  /** Alle Adressen, die besten zuerst (häufig und zuletzt benutzt). */
  list(): string[] {
    const sorted: EmailEntry[] = this.sorted();
    const out: string[] = [];
    for (let i: number = 0; i < sorted.length; i++) {
      out.push(sorted[i].address);
    }
    return out;
  }

  /** Die Domains der gemerkten Adressen, die häufigsten zuerst, jede einmal. */
  domains(): string[] {
    const sorted: EmailEntry[] = this.sorted();
    const out: string[] = [];
    for (let i: number = 0; i < sorted.length; i++) {
      const domain: string = domainOf(sorted[i].address);
      if (domain.length > 0 && !out.includes(domain)) {
        out.push(domain);
      }
    }
    return out;
  }

  /**
   * Vermerkt eine eingegebene Adresse. Ungültiges wird übergangen; eine bekannte Adresse zählt hoch (Groß- und
   * Kleinschreibung spielt keine Rolle). Ist die Liste voll, fällt die am längsten nicht benutzte heraus. Ergebnis: wahr,
   * wenn sich etwas geändert hat.
   */
  note(address: string, now: number): boolean {
    if (!isEmailAddress(address)) {
      return false;
    }
    const wanted: string = normalizeEmail(address);
    const key: string = wanted.toLowerCase();
    for (let i: number = 0; i < this.entries.length; i++) {
      const entry: EmailEntry = this.entries[i];
      if (entry.address.toLowerCase() === key) {
        entry.count++;
        entry.usedAt = now;
        this.dirty = true;
        return true;
      }
    }
    this.entries.push(new EmailEntry(wanted, 1, now));
    while (this.entries.length > EMAIL_MAX) {
      let oldest: number = 0;
      for (let i: number = 1; i < this.entries.length; i++) {
        if (this.entries[i].usedAt < this.entries[oldest].usedAt) {
          oldest = i;
        }
      }
      this.entries.splice(oldest, 1);
    }
    this.dirty = true;
    return true;
  }

  /** Vergisst eine Adresse; wahr, wenn es sie gab. */
  remove(address: string): boolean {
    const key: string = address.toLowerCase();
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].address.toLowerCase() === key) {
        this.entries.splice(i, 1);
        this.dirty = true;
        return true;
      }
    }
    return false;
  }

  /** Vergisst alles und löscht die Datei. */
  clear(): boolean {
    this.entries = [];
    this.dirty = false;
    this.stamp = '';
    const io: PersonalFileIo | undefined = this.io;
    return io === undefined ? true : io.remove();
  }

  /** Schreibt die Liste, wenn sie sich geändert hat (die Tastatur ruft das am Ende eines Feldes). */
  flush(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (!this.dirty || io === undefined) {
      return true;
    }
    const data: EmailFileJson = new EmailFileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    for (let i: number = 0; i < this.entries.length; i++) {
      const item: EmailJson = new EmailJson();
      item.a = this.entries[i].address;
      item.n = this.entries[i].count;
      item.t = this.entries[i].usedAt;
      data.list.push(item);
    }
    const ok: boolean = io.write(JSON.stringify(data));
    if (ok) {
      this.dirty = false;
      this.stamp = io.stamp();
    } else {
      Log.warn(TAG, 'Adressen nicht gesichert');
    }
    return ok;
  }

  /** Hat die App die Datei geändert (Adressen gelöscht)? Dann gilt ab jetzt ihr Stand. */
  reloadIfChanged(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || this.dirty || io.stamp() === this.stamp) {
      return false;
    }
    this.load();
    return true;
  }

  /** Die Liste als Text für die Sicherung (dasselbe Format wie die Datei). */
  exportText(): string {
    const data: EmailFileJson = new EmailFileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    for (let i: number = 0; i < this.entries.length; i++) {
      const item: EmailJson = new EmailJson();
      item.a = this.entries[i].address;
      item.n = this.entries[i].count;
      item.t = this.entries[i].usedAt;
      data.list.push(item);
    }
    return JSON.stringify(data);
  }

  /** Übernimmt eine Liste aus einer Sicherung und schreibt sie; falsch, wenn der Text keine Adressliste ist. */
  importText(text: string): boolean {
    const parsed: EmailEntry[] | undefined = EmailMemory.parse(text);
    if (parsed === undefined) {
      return false;
    }
    this.entries = parsed;
    this.dirty = true;
    return this.flush();
  }

  private sorted(): EmailEntry[] {
    const copy: EmailEntry[] = this.entries.slice();
    copy.sort((a: EmailEntry, b: EmailEntry): number => {
      if (a.count !== b.count) {
        return b.count - a.count;
      }
      return b.usedAt - a.usedAt;
    });
    return copy;
  }

  private load(): void {
    const io: PersonalFileIo | undefined = this.io;
    this.entries = [];
    this.dirty = false;
    if (io === undefined) {
      return;
    }
    this.stamp = io.stamp();
    const text: string | undefined = io.read();
    if (text === undefined) {
      return;
    }
    const parsed: EmailEntry[] | undefined = EmailMemory.parse(text);
    if (parsed === undefined) {
      Log.warn(TAG, 'Adressdatei nicht lesbar, beginne leer');
      return;
    }
    this.entries = parsed;
  }

  /** Liest den Dateitext in typisierte Einträge; ungültige Einträge und Doppelte werden übergangen. */
  private static parse(text: string): EmailEntry[] | undefined {
    try {
      const data: EmailFileJson | null = JSON.parse(text) as EmailFileJson | null;
      if (data === null || typeof data !== 'object' || data.format !== FORMAT_NAME || typeof data.version !== 'number' ||
        data.version < 1 || data.version > FORMAT_VERSION || !Array.isArray(data.list)) {
        return undefined;
      }
      const out: EmailEntry[] = [];
      const seen: string[] = [];
      for (let i: number = 0; i < data.list.length && out.length < EMAIL_MAX; i++) {
        const item: EmailJson | null = data.list[i];
        if (item === null || typeof item !== 'object' || typeof item.a !== 'string' || !isEmailAddress(item.a)) {
          continue;
        }
        const address: string = normalizeEmail(item.a);
        const key: string = address.toLowerCase();
        if (seen.includes(key)) {
          continue;
        }
        seen.push(key);
        const count: number = typeof item.n === 'number' && Number.isFinite(item.n) && item.n >= 1 ? Math.floor(item.n) : 1;
        const usedAt: number = typeof item.t === 'number' && Number.isFinite(item.t) && item.t >= 0 ? item.t : 0;
        out.push(new EmailEntry(address, count, usedAt));
      }
      return out;
    } catch (e) {
      Log.warn(TAG, `Adressdatei ungültig (${(e as Error).name})`);
      return undefined;
    }
  }
}
