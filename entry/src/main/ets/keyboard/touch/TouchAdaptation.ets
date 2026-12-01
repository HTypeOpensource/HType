import { Log } from '../../common/Log';
import { Board, PlacedKey } from '../layout/Board';
import { PersonalFileIo } from '../predict/PersonalDictionary';
import { letterCode } from './TouchEvidence';
import { TouchModel } from './TouchModel';
import { TouchSample } from './TouchTrail';

const TAG: string = 'Tippanpassung';

/** Ein vp in Millimetern (1 vp = 1/160 Zoll). */
export const VP_TO_MM: number = 25.4 / 160;

export const PROFILE_PHONE_PORTRAIT: string = 'phone-portrait';
export const PROFILE_PHONE_LANDSCAPE: string = 'phone-landscape';
export const PROFILE_TABLET_PORTRAIT: string = 'tablet-portrait';
export const PROFILE_TABLET_LANDSCAPE: string = 'tablet-landscape';
/** Die vier getrennten Schätzungen: Handy und Tablet, jeweils Hoch- und Querformat. */
export const PROFILE_KEYS: string[] = [PROFILE_PHONE_PORTRAIT, PROFILE_PHONE_LANDSCAPE, PROFILE_TABLET_PORTRAIT,
  PROFILE_TABLET_LANDSCAPE];

/** Schlüssel der Schätzung für die Bauart (Handy oder Tablet) und die Ausrichtung. */
export function profileKeyOf(tablet: boolean, landscape: boolean): string {
  if (tablet) {
    return landscape ? PROFILE_TABLET_LANDSCAPE : PROFILE_TABLET_PORTRAIT;
  }
  return landscape ? PROFILE_PHONE_LANDSCAPE : PROFILE_PHONE_PORTRAIT;
}

/**
 * Wie stark die Schätzung zunächst am gemeinsamen Versatz festhält, in Berührungen mit Gewicht 1: Eine Taste mit
 * wenigen Berührungen wird kaum von ihm weg verschoben, eine oft getippte folgt ihren Berührungen. Teil 10: Bei 6
 * ergab die Übung (nur 2 Berührungen je Taste) bei einem Tipper ohne Versatz Zufallsversätze je Taste und senkte
 * die Trefferquote gegenüber dem unangepassten Tippmodell um 1,4 Punkte; bei 16 sind es 0,5 Punkte, und ein echter
 * Versatz (Daumen) wird gleich gut oder besser erkannt.
 */
export const KEY_PRIOR: number = 16;
/**
 * Der gemeinsame Versatz aller Tasten (Daumen, Haltung) ist der Mittelwert der Tastenmittel. Jede Taste zählt
 * höchstens mit GLOBAL_CAP Berührungen, und GLOBAL_PRIOR Berührungen mit Versatz null halten ihn zurück: Erst
 * wenn viele verschiedene Tasten dasselbe zeigen, gilt es auch für Tasten ohne eigene Berührungen.
 */
export const GLOBAL_PRIOR: number = 40;
export const GLOBAL_CAP: number = 8;
/** Alte Berührungen verlieren mit jeder neuen derselben Taste an Gewicht (Fenster von etwa 200 Berührungen). */
export const DECAY: number = 0.995;
/** Ein Versatz überschreitet nie diesen Anteil des Tastenmaßes und nie MAX_SHIFT_VP. */
export const MAX_SHIFT_FRACTION: number = 0.3;
export const MAX_SHIFT_VP: number = 12;
/** Eine Berührung weiter als dieser Anteil des Tastenmaßes von der Tastenmitte zählt nicht (Fehltipp, Ausreißer). */
export const ACCEPT_FACTOR: number = 0.75;
/** Gewicht einer Berührung aus der Übung (der Nutzer meint die Taste sicher) und einer aus dem Schreiben. */
export const CALIBRATION_WEIGHT: number = 3;
export const PASSIVE_WEIGHT: number = 0.5;

const FORMAT_NAME: string = 'tasta-touch';
const FORMAT_VERSION: number = 1;
const MAX_COUNT: number = 1000000;
const MAX_WEIGHT: number = 1000;
/** Ein gespeicherter Mittelwert weiter als das von der Tastenmitte ist kein Versatz, sondern beschädigt. */
const MAX_STORED_MEAN: number = 60;
const MIN_KEY_HEIGHT: number = 85;
const MAX_KEY_HEIGHT: number = 140;
const DAY_MS: number = 86400000;

/** Verschiebung in vp (positiv: nach rechts beziehungsweise nach unten). */
export class Offset {
  readonly x: number;
  readonly y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

const NO_OFFSET: Offset = new Offset(0, 0);

/** Eine Berührung, bezogen auf die Taste, die gemeint war. */
export class AdaptSample {
  /** Die gemeinte Buchstabentaste (ihr Zeichen, klein geschrieben). */
  readonly id: string;
  /** Abstand zur Tastenmitte in vp. */
  readonly dx: number;
  readonly dy: number;
  readonly weight: number;

  constructor(id: string, dx: number, dy: number, weight: number) {
    this.id = id;
    this.dx = dx;
    this.dy = dy;
    this.weight = weight;
  }
}

/** Kennung einer Taste in der Schätzung: das Zeichen der Buchstabentaste; andere Tasten haben keine. */
export function keyIdOf(key: PlacedKey): string | undefined {
  return letterCode(key) >= 0 ? key.model.output.toLowerCase() : undefined;
}

/**
 * Die Berührung an (x, y) für die gemeinte Taste target; undefined, wenn target keine Buchstabentaste ist oder
 * die Berührung zu weit von ihr entfernt liegt.
 */
export function sampleAt(x: number, y: number, target: PlacedKey, weight: number): AdaptSample | undefined {
  const id: string | undefined = keyIdOf(target);
  if (id === undefined) {
    return undefined;
  }
  const dx: number = x - (target.x + target.w / 2);
  const dy: number = y - (target.y + target.h / 2);
  if (Math.abs(dx) > ACCEPT_FACTOR * target.w || Math.abs(dy) > ACCEPT_FACTOR * target.h) {
    return undefined;
  }
  return new AdaptSample(id, dx, dy, weight);
}

/** Die Buchstabentaste für ein (klein geschriebenes) Zeichen auf der Tastenfläche. */
export function findLetterKey(board: Board, letter: string): PlacedKey | undefined {
  for (let r: number = 0; r < board.rows.length; r++) {
    for (let k: number = 0; k < board.rows[r].keys.length; k++) {
      if (keyIdOf(board.rows[r].keys[k]) === letter) {
        return board.rows[r].keys[k];
      }
    }
  }
  return undefined;
}

/** In wie vielen Buchstaben unterscheiden sich zwei gleich lange Wörter? -1, wenn sie nicht gleich lang sind. */
export function substitutions(typed: string, intended: string): number {
  if (typed.length !== intended.length) {
    return -1;
  }
  let count: number = 0;
  for (let i: number = 0; i < typed.length; i++) {
    if (typed.charAt(i).toLowerCase() !== intended.charAt(i).toLowerCase()) {
      count++;
    }
  }
  return count;
}

/**
 * Die Berührungen eines Wortes, bezogen auf die Tasten des gemeinten Wortes. Ist ein Buchstabe so gemeint, wie er
 * getippt wurde, zählt die ausgelöste Taste; sonst (eine Korrektur hat ihn ersetzt) die Taste des gemeinten
 * Buchstabens. Zeichen ohne Berührungspunkt und ohne Buchstabentaste bleiben außen vor.
 */
export function samplesForWord(board: Board, trail: TouchSample[], intended: string, weight: number): AdaptSample[] {
  const out: AdaptSample[] = [];
  if (trail.length !== intended.length) {
    return out;
  }
  for (let i: number = 0; i < trail.length; i++) {
    const point = trail[i].point;
    if (point === undefined) {
      continue;
    }
    const wanted: string = intended.charAt(i).toLowerCase();
    const target: PlacedKey | undefined = trail[i].text.toLowerCase() === wanted ? point.key :
      findLetterKey(board, wanted);
    if (target === undefined) {
      continue;
    }
    const item: AdaptSample | undefined = sampleAt(point.x, point.y, target, weight);
    if (item !== undefined) {
      out.push(item);
    }
  }
  return out;
}

/** Laufende Summen einer Taste: gewichtete Summe der Abstände, Summe der Gewichte, Anzahl der Berührungen. */
class KeyStat {
  readonly id: string;
  sx: number = 0;
  sy: number = 0;
  w: number = 0;
  n: number = 0;

  constructor(id: string) {
    this.id = id;
  }
}

class ProfileStat {
  readonly key: string;
  readonly keys: Map<string, KeyStat> = new Map<string, KeyStat>();
  samples: number = 0;
  /** Tag der letzten Änderung (Tage seit 1970). */
  day: number = 0;

  constructor(key: string) {
    this.key = key;
  }
}

/** Berührungen eines Wortes, die erst gelten, wenn der Nutzer das Wort stehen lässt. */
class StagedBatch {
  readonly profile: string;
  readonly samples: AdaptSample[];

  constructor(profile: string, samples: AdaptSample[]) {
    this.profile = profile;
    this.samples = samples;
  }
}

/** Was die Schätzung eines Profils zeigt (für die Anzeige in der App). */
export class AdaptSummary {
  /** Berührungen insgesamt, die in die Schätzung eingingen. */
  readonly samples: number;
  /** Tasten mit mindestens einer Berührung. */
  readonly keys: number;
  /** Mittlerer gemessener Versatz in vp (gewichtet, ohne Zurückhaltung). */
  readonly meanX: number;
  readonly meanY: number;

  constructor(samples: number, keys: number, meanX: number, meanY: number) {
    this.samples = samples;
    this.keys = keys;
    this.meanX = meanX;
    this.meanY = meanY;
  }
}

// Aufbau der JSON-Datei
class KeyJson {
  i: string = '';
  x: number = 0;
  y: number = 0;
  w: number = 0;
  n: number = 0;
}

class ProfileJson {
  k: string = '';
  n: number = 0;
  d: number = 0;
  keys: KeyJson[] = [];
}

class FileJson {
  format: string = '';
  version: number = 0;
  /** Laufende Anpassung beim Schreiben an. */
  passive: boolean = true;
  /** Tastenhöhe und Zahlenreihe der Tastatur, damit die Übung in der App dieselbe Tastenfläche zeigt. */
  keyHeight: number = 100;
  numberRow: boolean = false;
  profiles: ProfileJson[] = [];
}

function clampShift(value: number, dimension: number): number {
  const limit: number = Math.min(MAX_SHIFT_VP, MAX_SHIFT_FRACTION * dimension);
  return Math.max(-limit, Math.min(limit, value));
}

function round4(value: number): number {
  return Math.round(value * 10000) / 10000;
}

/**
 * Die persönliche Anpassung des Tippmodells: für jede Buchstabentaste ein laufend geschätzter Versatz zwischen
 * Tastenmitte und dem Punkt, an dem der Finger sie tatsächlich trifft (Daumen, Hand, Haltung). Es gibt vier
 * getrennte Schätzungen (Handy und Tablet, Hoch- und Querformat). Gespeichert wird nur eine Handvoll Zahlen je
 * Taste, nie Text. Die Datei liegt im App-Speicher; die Tastatur schreibt sie beim Ende eines Eingabefeldes, die
 * App bei der Übung und beim Zurücksetzen.
 *
 * Eine Taste mit wenigen Berührungen folgt dem gemeinsamen Versatz aller Tasten, eine oft getippte ihrem eigenen.
 * Berührungen aus dem Schreiben gelten erst, wenn der Nutzer das Wort stehen lässt (stage, dann confirmStaged);
 * ein Rückschritt direkt danach verwirft sie.
 */
export class TouchAdaptation {
  /** Zählt jede Änderung der Schätzung (für Zwischenspeicher). */
  version: number = 0;
  /** Die Tastatur passt sich beim Schreiben laufend an. */
  passive: boolean = true;
  /** Tastenhöhe (Prozent) und Zahlenreihe der Tastatur, zuletzt von der Tastatur gemeldet. */
  keyHeight: number = 100;
  numberRow: boolean = false;
  /** Uhr in Millisekunden (Tests ersetzen sie). */
  clock: () => number = (): number => Date.now();

  private readonly profiles: Map<string, ProfileStat> = new Map<string, ProfileStat>();
  private staged: StagedBatch | undefined = undefined;
  private io: PersonalFileIo | undefined = undefined;
  private dirty: boolean = false;
  /** Dateistand, den der Arbeitsspeicher zuletzt gelesen oder geschrieben hat. */
  private loadedStamp: string = '';

  // --- Ablage ---------------------------------------------------------------------------------

  /** Verbindet die Ablage und lädt, was dort liegt. */
  attach(io: PersonalFileIo): void {
    this.io = io;
    this.loadedStamp = io.stamp();
    const text: string | undefined = io.read();
    if (text === undefined) {
      return;
    }
    const data: FileJson | undefined = TouchAdaptation.parse(text);
    if (data === undefined) {
      Log.warn(TAG, 'Datei ist ungültig, sie wird ignoriert');
      return;
    }
    this.load(data);
  }

  /**
   * Liest die Datei neu, wenn jemand anderes (die App) sie seit dem letzten Lesen oder Schreiben geändert hat.
   * Dabei gehen eigene, noch nicht geschriebene Änderungen verloren: Die Übung und das Zurücksetzen in der App
   * sind eine ausdrückliche Entscheidung des Nutzers. Ergebnis: wahr, wenn sich der Inhalt geändert hat.
   */
  reloadIfChanged(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    const stamp: string = io.stamp();
    if (stamp === this.loadedStamp) {
      return false;
    }
    this.loadedStamp = stamp;
    this.dirty = false;
    const text: string | undefined = io.read();
    if (text === undefined) {
      this.clearAll();
      this.version++;
      return true;
    }
    const data: FileJson | undefined = TouchAdaptation.parse(text);
    if (data === undefined) {
      Log.warn(TAG, 'Geänderte Datei ist ungültig, sie wird ignoriert');
      return false;
    }
    this.load(data);
    return true;
  }

  /**
   * Schreibt ausstehende Änderungen der Tastatur. Hat die App die Datei inzwischen geändert, gilt deren Stand,
   * und die eigenen ungeschriebenen Änderungen entfallen (höchstens die eines Eingabefeldes).
   */
  flush(): void {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined || !this.dirty) {
      return;
    }
    if (io.stamp() !== this.loadedStamp) {
      this.reloadIfChanged();
      return;
    }
    this.save();
  }

  /** Schreibt sofort, auch wenn die Datei zwischenzeitlich geändert wurde (App: Übung, Zurücksetzen). */
  save(): boolean {
    const io: PersonalFileIo | undefined = this.io;
    if (io === undefined) {
      return false;
    }
    this.dirty = false;
    if (io.write(this.exportJson())) {
      this.loadedStamp = io.stamp();
      Log.info(TAG, `gesichert: ${this.describe()}`);
      return true;
    }
    this.dirty = true;
    Log.warn(TAG, 'Speichern fehlgeschlagen');
    return false;
  }

  // --- Einstellungen in der Datei ---------------------------------------------------------------

  setPassive(on: boolean): void {
    if (this.passive !== on) {
      this.passive = on;
      this.dirty = true;
      if (!on) {
        this.staged = undefined;
      }
    }
  }

  /** Tastenhöhe und Zahlenreihe der Tastatur merken (für die Übung in der App). */
  setGeometry(keyHeight: number, numberRow: boolean): void {
    const height: number = Math.min(MAX_KEY_HEIGHT, Math.max(MIN_KEY_HEIGHT, Math.round(keyHeight)));
    if (this.keyHeight !== height || this.numberRow !== numberRow) {
      this.keyHeight = height;
      this.numberRow = numberRow;
      this.dirty = true;
    }
  }

  // --- Berührungen aufnehmen ---------------------------------------------------------------------

  /** Merkt die Berührungen eines fertigen Wortes vor; sie gelten erst mit confirmStaged. */
  stage(profileKey: string, samples: AdaptSample[]): void {
    this.staged = samples.length > 0 && this.passive ? new StagedBatch(profileKey, samples) : undefined;
  }

  /** Das Wort steht: Die vorgemerkten Berührungen gehen in die Schätzung. Ergebnis: wahr, wenn sich etwas änderte. */
  confirmStaged(): boolean {
    const batch: StagedBatch | undefined = this.staged;
    this.staged = undefined;
    if (batch === undefined || !this.passive) {
      return false;
    }
    return this.observe(batch.profile, batch.samples) > 0;
  }

  /** Das Wort wurde wieder gelöscht oder eine Korrektur zurückgenommen: Die vorgemerkten Berührungen entfallen. */
  dropStaged(): void {
    this.staged = undefined;
  }

  hasStaged(): boolean {
    return this.staged !== undefined;
  }

  /** Nimmt Berührungen sofort auf. Ergebnis: Anzahl der aufgenommenen. */
  observe(profileKey: string, samples: AdaptSample[]): number {
    if (PROFILE_KEYS.indexOf(profileKey) < 0 || samples.length === 0) {
      return 0;
    }
    let stat: ProfileStat | undefined = this.profiles.get(profileKey);
    if (stat === undefined) {
      stat = new ProfileStat(profileKey);
      this.profiles.set(profileKey, stat);
    }
    for (let i: number = 0; i < samples.length; i++) {
      const s: AdaptSample = samples[i];
      let key: KeyStat | undefined = stat.keys.get(s.id);
      if (key === undefined) {
        key = new KeyStat(s.id);
        stat.keys.set(s.id, key);
      }
      key.sx = DECAY * key.sx + s.weight * s.dx;
      key.sy = DECAY * key.sy + s.weight * s.dy;
      key.w = DECAY * key.w + s.weight;
      key.n = Math.min(MAX_COUNT, key.n + 1);
      stat.samples = Math.min(MAX_COUNT, stat.samples + 1);
    }
    stat.day = Math.floor(this.clock() / DAY_MS);
    this.version++;
    this.dirty = true;
    return samples.length;
  }

  /** Ersetzt die Schätzung eines Profils durch die Berührungen aus der Übung. */
  replaceProfile(profileKey: string, samples: AdaptSample[]): number {
    this.profiles.delete(profileKey);
    this.staged = undefined;
    this.version++;
    this.dirty = true;
    return this.observe(profileKey, samples);
  }

  /** Setzt ein Profil oder (ohne Angabe) alle zurück; die Einstellungen in der Datei bleiben. */
  reset(profileKey: string | undefined = undefined): void {
    if (profileKey === undefined) {
      this.profiles.clear();
    } else {
      this.profiles.delete(profileKey);
    }
    this.staged = undefined;
    this.version++;
    this.dirty = true;
  }

  // --- Anwenden und Auskunft ---------------------------------------------------------------------

  /**
   * Setzt die Versätze des Profils in das Tippmodell. Tasten ohne eigene Berührungen (und alle Tasten ohne
   * Buchstaben) erhalten den gemeinsamen Versatz; gibt es keine Schätzung, ist der Versatz überall null.
   */
  apply(model: TouchModel, profileKey: string): void {
    const stat: ProfileStat | undefined = this.profiles.get(profileKey);
    const shared: Offset = stat === undefined ? NO_OFFSET : this.sharedOffset(stat);
    for (let i: number = 0; i < model.gauss.length; i++) {
      const gauss = model.gauss[i];
      const offset: Offset = this.offsetWith(stat, shared, gauss.key);
      gauss.configure(offset.x, offset.y, gauss.sigmaX, gauss.sigmaY);
    }
  }

  /** Der Versatz, der für eine Taste gilt (wie in apply). */
  offsetFor(profileKey: string, key: PlacedKey): Offset {
    const stat: ProfileStat | undefined = this.profiles.get(profileKey);
    if (stat === undefined) {
      return NO_OFFSET;
    }
    return this.offsetWith(stat, this.sharedOffset(stat), key);
  }

  /** Zahlen zur Anzeige: wie viele Berührungen, wie viele Tasten, mittlerer Versatz. */
  summary(profileKey: string): AdaptSummary {
    const stat: ProfileStat | undefined = this.profiles.get(profileKey);
    if (stat === undefined) {
      return new AdaptSummary(0, 0, 0, 0);
    }
    let sx: number = 0;
    let sy: number = 0;
    let w: number = 0;
    let keys: number = 0;
    stat.keys.forEach((key: KeyStat): void => {
      if (key.n > 0) {
        keys++;
      }
      sx += key.sx;
      sy += key.sy;
      w += key.w;
    });
    return new AdaptSummary(stat.samples, keys, w > 0 ? sx / w : 0, w > 0 ? sy / w : 0);
  }

  private offsetWith(stat: ProfileStat | undefined, shared: Offset, key: PlacedKey): Offset {
    if (stat === undefined) {
      return NO_OFFSET;
    }
    let x: number = shared.x;
    let y: number = shared.y;
    const id: string | undefined = keyIdOf(key);
    const own: KeyStat | undefined = id === undefined ? undefined : stat.keys.get(id);
    if (own !== undefined) {
      x = (own.sx + KEY_PRIOR * shared.x) / (own.w + KEY_PRIOR);
      y = (own.sy + KEY_PRIOR * shared.y) / (own.w + KEY_PRIOR);
    }
    return new Offset(clampShift(x, key.w), clampShift(y, key.h));
  }

  private sharedOffset(stat: ProfileStat): Offset {
    let weight: number = 0;
    let sx: number = 0;
    let sy: number = 0;
    stat.keys.forEach((key: KeyStat): void => {
      if (key.w <= 0) {
        return;
      }
      const share: number = Math.min(key.w, GLOBAL_CAP);
      weight += share;
      sx += share * (key.sx / key.w);
      sy += share * (key.sy / key.w);
    });
    const total: number = weight + GLOBAL_PRIOR;
    return new Offset(sx / total, sy / total);
  }

  // --- Datei ----------------------------------------------------------------------------------

  exportJson(): string {
    const data: FileJson = new FileJson();
    data.format = FORMAT_NAME;
    data.version = FORMAT_VERSION;
    data.passive = this.passive;
    data.keyHeight = this.keyHeight;
    data.numberRow = this.numberRow;
    this.profiles.forEach((stat: ProfileStat): void => {
      const entry: ProfileJson = new ProfileJson();
      entry.k = stat.key;
      entry.n = stat.samples;
      entry.d = stat.day;
      stat.keys.forEach((key: KeyStat): void => {
        const item: KeyJson = new KeyJson();
        item.i = key.id;
        item.x = round4(key.sx);
        item.y = round4(key.sy);
        item.w = round4(key.w);
        item.n = key.n;
        entry.keys.push(item);
      });
      data.profiles.push(entry);
    });
    return JSON.stringify(data);
  }

  /** Ist der Text eine gültige Sicherung der Tippanpassung? (Die Gesamtsicherung prüft damit ihren Teil.) */
  static isValidExport(text: string): boolean {
    return TouchAdaptation.parse(text) !== undefined;
  }

  private static parse(text: string): FileJson | undefined {
    try {
      const data: FileJson | null = JSON.parse(text) as FileJson | null;
      if (data === null || data.format !== FORMAT_NAME || typeof data.version !== 'number' ||
        data.version > FORMAT_VERSION || data.version < 1 || !Array.isArray(data.profiles)) {
        return undefined;
      }
      return data;
    } catch (e) {
      // Der Text der Fehlermeldung kann Teile des Inhalts enthalten, deshalb nur die Art des Fehlers.
      Log.warn(TAG, `Datei nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }

  private clearAll(): void {
    this.profiles.clear();
    this.staged = undefined;
  }

  /** Übernimmt den Inhalt der Datei und ersetzt dabei alles. Ungültige Einträge werden übersprungen. */
  private load(data: FileJson): void {
    this.clearAll();
    this.passive = typeof data.passive === 'boolean' ? data.passive : true;
    const height: number = typeof data.keyHeight === 'number' && Number.isFinite(data.keyHeight) ? data.keyHeight : 100;
    this.keyHeight = Math.min(MAX_KEY_HEIGHT, Math.max(MIN_KEY_HEIGHT, Math.round(height)));
    this.numberRow = data.numberRow === true;
    for (let p: number = 0; p < data.profiles.length; p++) {
      const entry: ProfileJson = data.profiles[p];
      if (typeof entry.k !== 'string' || PROFILE_KEYS.indexOf(entry.k) < 0 || !Array.isArray(entry.keys)) {
        continue;
      }
      const stat: ProfileStat = new ProfileStat(entry.k);
      stat.samples = TouchAdaptation.count(entry.n);
      stat.day = typeof entry.d === 'number' && Number.isFinite(entry.d) && entry.d > 0 ? Math.floor(entry.d) : 0;
      for (let k: number = 0; k < entry.keys.length; k++) {
        const item: KeyJson = entry.keys[k];
        if (typeof item.i !== 'string' || item.i.length !== 1 || !Number.isFinite(item.x) || !Number.isFinite(item.y) ||
          !Number.isFinite(item.w) || item.w <= 0 || item.w > MAX_WEIGHT || Math.abs(item.x / item.w) > MAX_STORED_MEAN ||
          Math.abs(item.y / item.w) > MAX_STORED_MEAN) {
          continue;
        }
        const key: KeyStat = new KeyStat(item.i);
        key.sx = item.x;
        key.sy = item.y;
        key.w = item.w;
        key.n = TouchAdaptation.count(item.n);
        stat.keys.set(key.id, key);
      }
      this.profiles.set(stat.key, stat);
    }
    this.version++;
    Log.info(TAG, `geladen: ${this.describe()}`);
  }

  /** Kurzfassung für das Protokoll: Berührungen je Profil, nie Text. */
  private describe(): string {
    const parts: string[] = [];
    this.profiles.forEach((stat: ProfileStat): void => {
      parts.push(`${stat.key} ${stat.samples}`);
    });
    return parts.length > 0 ? parts.join(', ') : 'leer';
  }

  private static count(value: number): number {
    if (typeof value !== 'number' || !Number.isFinite(value) || value < 0) {
      return 0;
    }
    return Math.min(MAX_COUNT, Math.floor(value));
  }
}
