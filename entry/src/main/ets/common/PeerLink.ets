import { BusinessError, commonEventManager } from '@kit.BasicServicesKit';
import { Safe } from '../keyboard/guard/Safe';
import { Log } from './Log';

/**
 * Die Verbindung zwischen der Einstellungs-App und der Tastatur (Teil 40).
 *
 * Warum es sie gibt: Die Tastatur ist eine InputMethodExtensionAbility, und die läuft laut Huawei in einer eigenen, abgetrennten
 * Sandbox. Ihr Ordner „files“ ist ein anderer als der der App; Dateien, die die eine Seite schreibt, sieht die andere nie. Geteilte
 * Ordner gibt es nur über eine Datengruppe (data-group-ids), und die muss im Signaturprofil stehen, das Huawei ausstellt; das
 * automatisch erzeugte Debug-Profil von DevEco Studio trägt sie nicht. Bis Teil 39 baute HType auf geteilte Dateien, deshalb kamen
 * Einstellungen der App nie bei der Tastatur an und der Bericht der Tastatur nie bei der App.
 *
 * Was jetzt geht: Beide Seiten senden sich kleine Nachrichten als eigenes gemeinsames Ereignis des Systems (commonEventManager;
 * kein Recht nötig). Der Austausch gilt nur zwischen Prozessen desselben Pakets (bundleName beim Senden, publisherBundleName beim
 * Abonnieren) und kennt keine „klebrigen“ Ereignisse (die dürfen nur Systemanwendungen senden): Eine Nachricht erreicht nur, wer
 * in dem Moment läuft. Deshalb meldet sich die Tastatur bei jedem Eingabefeld mit „hello“, und die App antwortet darauf mit dem,
 * was noch nicht angekommen ist.
 *
 * Die Tastatur ist die Quelle der Wahrheit: Sie sendet ihre Einstellungen als Ganzes („state“); die App sendet Änderungen als
 * Liste von Schlüssel-Wert-Paaren („push“) und merkt sie, bis die Tastatur sie mit der Nummer des Pushs bestätigt.
 */

/** Name des Ereignisses. Er muss weltweit eindeutig sein, damit er nicht mit dem einer anderen App zusammenfällt. */
export const PEER_EVENT: string = 'de.privat.tasta.event.PEER';
/** Das eigene Paket: Nur dessen Prozesse dürfen die Nachrichten empfangen und senden. */
export const PEER_BUNDLE: string = 'de.privat.tasta';
/** Das System erlaubt höchstens 64 KB Daten je Ereignis; darunter bleiben wir mit Abstand. */
export const PEER_MAX_BYTES: number = 60000;
/** Die Tastatur meldet sich höchstens so oft (Millisekunden) mit „hello“. */
export const HELLO_GAP_MS: number = 4000;
/** Die App fragt höchstens so oft (Millisekunden) nach dem Stand der Tastatur. */
export const ASK_GAP_MS: number = 2000;
/** Nach so vielen Millisekunden ohne Änderung gibt die Tastatur ihren Stand an die App. */
export const CHANGE_DELAY_MS: number = 400;
/** So lange (Millisekunden) nach der letzten Nachricht der Tastatur gilt sie als verbunden. */
export const ALIVE_MS: number = 90000;
/** Eine nicht bestätigte Änderung der App wird nach so vielen Millisekunden verworfen (sonst überschriebe sie viel später Neueres). */
export const PENDING_TTL_MS: number = 600000;

const TAG: string = 'Verbindung';
const FORMAT_VERSION: number = 1;
const MAX_ITEMS: number = 64;
const MAX_KEY: number = 64;
const MAX_TEXT: number = 64;
const MAX_PART: number = 20000;

/** Wer eine Nachricht gesendet hat. */
export class PeerRole {
  static readonly APP: string = 'app';
  static readonly KEYBOARD: string = 'kbd';
}

/** Art einer Nachricht. */
export class PeerKind {
  /** Tastatur → App: Die Tastatur läuft und ist bereit (neuer Prozess oder neues Eingabefeld). */
  static readonly HELLO: string = 'hello';
  /** App → Tastatur: Sende mir deinen Stand. */
  static readonly ASK: string = 'ask';
  /** Tastatur → App: Alle Einstellungen der Tastatur als Text, dazu die Nummer des letzten übernommenen Pushs. */
  static readonly STATE: string = 'state';
  /** App → Tastatur: Geänderte Werte und gegebenenfalls ein Löschvermerk. */
  static readonly PUSH: string = 'push';
  /** App → Tastatur: Sende mir deinen Bericht. */
  static readonly ASK_REPORT: string = 'askReport';
  /** Tastatur → App: Lebenslauf, letzter Fehler und Messwerte als Dateitexte. */
  static readonly REPORT: string = 'report';
  /** App → Tastatur: Lösche einen Teil des Berichts (Text: CLEAR_CRASH oder CLEAR_STATS) und sende ihn danach neu. */
  static readonly CLEAR: string = 'clear';
}

/** Zu löschen: der letzte Fehler und der Lebenslauf der Tastatur. */
export const CLEAR_CRASH: string = 'crash';
/** Zu löschen: die gesicherten Messwerte. */
export const CLEAR_STATS: string = 'stats';

const ALL_KINDS: string[] = [
  PeerKind.HELLO, PeerKind.ASK, PeerKind.STATE, PeerKind.PUSH, PeerKind.ASK_REPORT, PeerKind.REPORT, PeerKind.CLEAR
];

/** Ein Wert einer Einstellung: Zahl (Schalter sind 0 und 1) oder kurzer Text. */
export class PeerItem {
  readonly key: string;
  readonly isText: boolean;
  readonly num: number;
  readonly text: string;

  constructor(key: string, isText: boolean, num: number, text: string) {
    this.key = key;
    this.isText = isText;
    this.num = num;
    this.text = text;
  }

  static number(key: string, value: number): PeerItem {
    return new PeerItem(key, false, value, '');
  }

  static text(key: string, value: string): PeerItem {
    return new PeerItem(key, true, 0, value);
  }
}

/** Der Bericht der Tastatur: die Inhalte ihrer drei Dateien (leer, wenn es die Datei nicht gibt). */
export class PeerReport {
  readonly run: string;
  readonly crash: string;
  readonly stats: string;
  readonly at: number;

  constructor(run: string, crash: string, stats: string, at: number) {
    this.run = run;
    this.crash = crash;
    this.stats = stats;
    this.at = at;
  }
}

/** Eine Nachricht. Nicht benutzte Felder bleiben leer. */
export class PeerMessage {
  readonly kind: string;
  readonly from: string;
  seq: number = 0;
  ack: number = 0;
  text: string = '';
  items: PeerItem[] = [];
  eraseAt: number = 0;
  report: PeerReport | undefined = undefined;

  constructor(kind: string, from: string) {
    this.kind = kind;
    this.from = from;
  }
}

interface ItemJson {
  key?: string;
  num?: number;
  text?: string;
}

interface EnvelopeJson {
  v?: number;
  from?: string;
  kind?: string;
  seq?: number;
  ack?: number;
  text?: string;
  items?: ItemJson[];
  erase?: number;
  run?: string;
  crash?: string;
  stats?: string;
  at?: number;
}

/** Länge eines Textes in Bytes (UTF-8); das Limit des Systems zählt Bytes. */
export function byteLength(text: string): number {
  let bytes: number = 0;
  for (let i: number = 0; i < text.length; i++) {
    const code: number = text.charCodeAt(i);
    if (code < 0x80) {
      bytes += 1;
    } else if (code < 0x800) {
      bytes += 2;
    } else if (code >= 0xD800 && code <= 0xDBFF) {
      bytes += 4;
      i++;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}

function limited(text: string | undefined, max: number): string {
  if (typeof text !== 'string') {
    return '';
  }
  return text.length > max ? text.substring(0, max) : text;
}

function validNumber(value: number | undefined): number {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 ? value : 0;
}

/** Wandelt Nachrichten in Text und zurück. Ungültiges wird nie geworfen, sondern ergibt undefined. */
export class PeerCodec {
  /** Der Text der Nachricht; leer, wenn er das Limit des Systems überschritte. */
  static encode(message: PeerMessage): string {
    const data: EnvelopeJson = { v: FORMAT_VERSION, from: message.from, kind: message.kind };
    if (message.seq > 0) {
      data.seq = message.seq;
    }
    if (message.ack > 0) {
      data.ack = message.ack;
    }
    if (message.text.length > 0) {
      data.text = message.text;
    }
    if (message.items.length > 0) {
      const items: ItemJson[] = [];
      for (let i: number = 0; i < message.items.length && i < MAX_ITEMS; i++) {
        const item: PeerItem = message.items[i];
        if (item.isText) {
          items.push({ key: item.key, text: item.text });
        } else {
          items.push({ key: item.key, num: item.num });
        }
      }
      data.items = items;
    }
    if (message.eraseAt > 0) {
      data.erase = message.eraseAt;
    }
    const report: PeerReport | undefined = message.report;
    if (report !== undefined) {
      data.run = report.run;
      data.crash = report.crash;
      data.stats = report.stats;
      data.at = report.at;
    }
    const text: string = JSON.stringify(data);
    return byteLength(text) > PEER_MAX_BYTES ? '' : text;
  }

  static decode(text: string): PeerMessage | undefined {
    if (text.length === 0 || text.length > PEER_MAX_BYTES) {
      return undefined;
    }
    try {
      const data: EnvelopeJson | null = JSON.parse(text) as EnvelopeJson | null;
      if (data === null || typeof data !== 'object' || data.v !== FORMAT_VERSION) {
        return undefined;
      }
      if (data.from !== PeerRole.APP && data.from !== PeerRole.KEYBOARD) {
        return undefined;
      }
      const kind: string | undefined = data.kind;
      if (typeof kind !== 'string' || !ALL_KINDS.includes(kind)) {
        return undefined;
      }
      const message: PeerMessage = new PeerMessage(kind, data.from);
      message.seq = validNumber(data.seq);
      message.ack = validNumber(data.ack);
      message.text = typeof data.text === 'string' ? data.text : '';
      message.eraseAt = validNumber(data.erase);
      if (Array.isArray(data.items)) {
        const count: number = Math.min(data.items.length, MAX_ITEMS);
        for (let i: number = 0; i < count; i++) {
          const entry: ItemJson = data.items[i];
          if (typeof entry !== 'object' || entry === null || typeof entry.key !== 'string' || entry.key.length === 0 ||
            entry.key.length > MAX_KEY) {
            continue;
          }
          if (typeof entry.text === 'string') {
            message.items.push(PeerItem.text(entry.key, limited(entry.text, MAX_TEXT)));
          } else if (typeof entry.num === 'number' && Number.isFinite(entry.num)) {
            message.items.push(PeerItem.number(entry.key, entry.num));
          }
        }
      }
      if (kind === PeerKind.REPORT) {
        message.report = new PeerReport(limited(data.run, MAX_PART), limited(data.crash, MAX_PART),
          limited(data.stats, MAX_PART), validNumber(data.at));
      }
      return message;
    } catch (e) {
      Log.warn(TAG, `Nachricht nicht lesbar (${(e as Error).name})`);
      return undefined;
    }
  }
}

/** Der Weg, auf dem Nachrichten laufen. Die Tests ersetzen ihn durch einen Speicher; im Betrieb ist es das Ereignis des Systems. */
export interface PeerTransport {
  /** Beginnt zu empfangen. Ein zweiter Aufruf ändert nichts. */
  start(onMessage: (text: string) => void): void;
  /** Sendet einen Text an alle anderen Prozesse des Pakets. Wahr, wenn das System ihn angenommen hat. */
  publish(text: string): boolean;
  /** Hört auf zu empfangen. */
  stop(): void;
  /** Ein Satz über den letzten Fehler; leer, wenn es keinen gab. */
  lastError(): string;
}

/** Uhr und Zeitgeber; die Tests geben ihre eigenen. */
export interface PeerClock {
  now(): number;
  later(action: () => void, ms: number): number;
  cancel(id: number): void;
}

export class SystemPeerClock implements PeerClock {
  now(): number {
    return Date.now();
  }

  later(action: () => void, ms: number): number {
    return Safe.later('Verbindung', action, ms);
  }

  cancel(id: number): void {
    clearTimeout(id);
  }
}

/** Das gemeinsame Ereignis des Systems als Weg. Jeder Fehler wird vermerkt, nie geworfen. */
export class CommonEventTransport implements PeerTransport {
  private subscriber: commonEventManager.CommonEventSubscriber | undefined = undefined;
  private starting: boolean = false;
  private stopped: boolean = false;
  private failure: string = '';

  start(onMessage: (text: string) => void): void {
    if (this.subscriber !== undefined || this.starting) {
      return;
    }
    this.stopped = false;
    this.starting = true;
    const info: commonEventManager.CommonEventSubscribeInfo = { events: [PEER_EVENT], publisherBundleName: PEER_BUNDLE };
    commonEventManager.createSubscriber(info).then((created: commonEventManager.CommonEventSubscriber): void => {
      this.starting = false;
      if (this.stopped) {
        return;
      }
      try {
        commonEventManager.subscribe(created, (err: BusinessError, data: commonEventManager.CommonEventData): void => {
          if (err) {
            this.failure = `Ereignis mit Fehler (Code ${err.code})`;
            return;
          }
          if (typeof data.data === 'string') {
            try {
              onMessage(data.data);
            } catch (e) {
              Log.fail(TAG, 'Nachricht nicht verarbeitbar', e as Error);
            }
          }
        });
        this.subscriber = created;
      } catch (e) {
        this.failure = `Abonnieren abgelehnt (Code ${(e as BusinessError).code})`;
        Log.warn(TAG, this.failure);
      }
    }).catch((e: Error): void => {
      this.starting = false;
      this.failure = `Abonnent nicht erstellt (Code ${(e as BusinessError).code})`;
      Log.warn(TAG, this.failure);
    });
  }

  publish(text: string): boolean {
    if (text.length === 0) {
      return false;
    }
    const options: commonEventManager.CommonEventPublishData = { bundleName: PEER_BUNDLE, data: text };
    try {
      commonEventManager.publish(PEER_EVENT, options, (err: BusinessError): void => {
        if (err) {
          this.failure = `Senden abgelehnt (Code ${err.code})`;
          Log.warn(TAG, this.failure);
        }
      });
      return true;
    } catch (e) {
      this.failure = `Senden nicht möglich (Code ${(e as BusinessError).code})`;
      Log.warn(TAG, this.failure);
      return false;
    }
  }

  stop(): void {
    this.stopped = true;
    const current: commonEventManager.CommonEventSubscriber | undefined = this.subscriber;
    this.subscriber = undefined;
    if (current === undefined) {
      return;
    }
    try {
      commonEventManager.unsubscribe(current, (err: BusinessError): void => {
        if (err) {
          Log.warn(TAG, `Abmelden fehlgeschlagen (Code ${err.code})`);
        }
      });
    } catch (e) {
      Log.warn(TAG, `Abmelden nicht möglich (Code ${(e as BusinessError).code})`);
    }
  }

  lastError(): string {
    return this.failure;
  }
}

/** Was die Tastatur der Verbindung bietet und von ihr annimmt. */
export interface KeyboardPeerHost {
  /** Alle Einstellungen als Text (KeyboardSettings.exportText). */
  settingsText(): string;
  /** Werte der App übernehmen, speichern und auf die Oberfläche anwenden. */
  applyItems(items: PeerItem[]): void;
  /** Die App hat „Alle Daten löschen“ ausgeführt (Zeitpunkt in Millisekunden); doppelte Aufrufe sind wirkungslos. */
  applyErase(at: number): void;
  /** Inhalte der Dateien für Lebenslauf, Fehlervermerk und Messwerte. */
  reportParts(): PeerReport;
  /** Löscht Fehlervermerk samt Lebenslauf (CLEAR_CRASH) oder die Messwerte (CLEAR_STATS). */
  clearReport(what: string): void;
}

/**
 * Die Tastaturseite. Sie meldet sich beim Start und bei jedem Eingabefeld (höchstens alle HELLO_GAP_MS), nimmt Pushs der App an,
 * bestätigt sie mit ihrem Stand und sendet den Stand auch von sich aus, wenn sie selbst etwas geändert hat.
 */
export class KeyboardPeer {
  private readonly transport: PeerTransport;
  private readonly host: KeyboardPeerHost;
  private readonly clock: PeerClock;
  private lastHelloAt: number = 0;
  private lastAck: number = 0;
  private changeTimer: number = -1;
  private started: boolean = false;
  /** Wann die App zuletzt etwas gesendet hat (0: nie). */
  heardAt: number = 0;
  sent: number = 0;

  constructor(transport: PeerTransport, host: KeyboardPeerHost, clock: PeerClock) {
    this.transport = transport;
    this.host = host;
    this.clock = clock;
  }

  start(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.transport.start((text: string): void => {
      this.received(text);
    });
    this.hello(true);
  }

  stop(): void {
    this.started = false;
    if (this.changeTimer !== -1) {
      this.clock.cancel(this.changeTimer);
      this.changeTimer = -1;
    }
    this.transport.stop();
  }

  /** Ein Eingabefeld beginnt: Die App erfährt, dass die Tastatur da ist, und schickt, was noch aussteht. */
  announce(): void {
    this.hello(false);
  }

  /** Die Tastatur hat selbst etwas geändert: kurz warten und den Stand an die App geben. */
  changed(): void {
    if (!this.started || this.changeTimer !== -1) {
      return;
    }
    this.changeTimer = this.clock.later((): void => {
      this.changeTimer = -1;
      this.publishState();
    }, CHANGE_DELAY_MS);
  }

  private hello(force: boolean): void {
    if (!this.started) {
      return;
    }
    const now: number = this.clock.now();
    if (!force && now - this.lastHelloAt < HELLO_GAP_MS) {
      return;
    }
    this.lastHelloAt = now;
    this.send(new PeerMessage(PeerKind.HELLO, PeerRole.KEYBOARD));
  }

  private received(text: string): void {
    if (!this.started) {
      return;
    }
    const message: PeerMessage | undefined = PeerCodec.decode(text);
    if (message === undefined || message.from !== PeerRole.APP) {
      return;
    }
    this.heardAt = this.clock.now();
    if (message.kind === PeerKind.ASK) {
      this.publishState();
    } else if (message.kind === PeerKind.PUSH) {
      this.applyPush(message);
    } else if (message.kind === PeerKind.ASK_REPORT) {
      this.publishReport();
    } else if (message.kind === PeerKind.CLEAR) {
      try {
        this.host.clearReport(message.text);
      } catch (e) {
        Log.fail(TAG, 'Bericht nicht löschbar', e as Error);
      }
      this.publishReport();
    }
  }

  private applyPush(message: PeerMessage): void {
    try {
      if (message.eraseAt > 0) {
        this.host.applyErase(message.eraseAt);
      }
      if (message.items.length > 0) {
        this.host.applyItems(message.items);
      }
    } catch (e) {
      Log.fail(TAG, 'Push nicht anwendbar', e as Error);
    }
    this.lastAck = Math.max(this.lastAck, message.seq);
    this.publishState();
  }

  private publishState(): void {
    const message: PeerMessage = new PeerMessage(PeerKind.STATE, PeerRole.KEYBOARD);
    message.ack = this.lastAck;
    message.text = this.host.settingsText();
    this.send(message);
  }

  private publishReport(): void {
    const parts: PeerReport = this.host.reportParts();
    // Passt alles nicht in eine Nachricht, fällt zuerst das Größte weg: die Messwerte, dann der Lebenslauf.
    const tries: PeerReport[] = [
      parts,
      new PeerReport(parts.run, parts.crash, '', parts.at),
      new PeerReport('', parts.crash, '', parts.at),
      new PeerReport('', '', '', parts.at)
    ];
    for (let i: number = 0; i < tries.length; i++) {
      const message: PeerMessage = new PeerMessage(PeerKind.REPORT, PeerRole.KEYBOARD);
      message.report = tries[i];
      if (this.send(message)) {
        return;
      }
    }
  }

  private send(message: PeerMessage): boolean {
    const text: string = PeerCodec.encode(message);
    if (text.length === 0) {
      return false;
    }
    const ok: boolean = this.transport.publish(text);
    if (ok) {
      this.sent++;
    }
    return ok;
  }
}

/** Was die App der Verbindung bietet und von ihr annimmt. */
export interface AppPeerHost {
  /** Der Stand der Tastatur liegt vor; pending sind die Werte der App, die die Tastatur noch nicht bestätigt hat und die darüber gelten. */
  keyboardState(text: string, pending: PeerItem[]): void;
  /** Der Bericht der Tastatur ist da. */
  keyboardReport(report: PeerReport): void;
  /** Zähler oder Zeiten der Verbindung haben sich geändert; die Anzeige darf sich erneuern. */
  linkChanged(): void;
}

/**
 * Die App-Seite. Jede Änderung der App wird gemerkt und als Push gesendet; die Tastatur bestätigt mit ihrem Stand. Antwortet sie nicht
 * (sie läuft nicht), bleibt die Änderung stehen und geht mit dem nächsten „hello“ der Tastatur noch einmal hinaus, höchstens
 * PENDING_TTL_MS lang.
 */
export class AppPeer {
  private readonly transport: PeerTransport;
  private readonly host: AppPeerHost;
  private readonly clock: PeerClock;
  private readonly pending: Map<string, PeerItem> = new Map<string, PeerItem>();
  private readonly pendingAt: Map<string, number> = new Map<string, number>();
  private pendingErase: number = 0;
  private pendingEraseAt: number = 0;
  private seq: number = 0;
  private pushedSeq: number = 0;
  private lastAskAt: number = 0;
  private started: boolean = false;
  /** Wann die Tastatur zuletzt etwas gesendet hat (0: nie). */
  heardAt: number = 0;
  /** Wann der letzte Bericht ankam (0: nie). */
  reportAt: number = 0;
  sent: number = 0;

  constructor(transport: PeerTransport, host: AppPeerHost, clock: PeerClock) {
    this.transport = transport;
    this.host = host;
    this.clock = clock;
  }

  start(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.transport.start((text: string): void => {
      this.received(text);
    });
    this.ask(true);
  }

  stop(): void {
    this.started = false;
    this.transport.stop();
  }

  /** Die Tastatur läuft, und sie hat sich in den letzten ALIVE_MS gemeldet. */
  alive(): boolean {
    return this.heardAt > 0 && this.clock.now() - this.heardAt <= ALIVE_MS;
  }

  /** Anzahl der Änderungen, die die Tastatur noch nicht bestätigt hat. */
  pendingCount(): number {
    this.prune();
    return this.pending.size + (this.pendingErase > 0 ? 1 : 0);
  }

  /** Der letzte Fehler des Weges (leer: keiner). */
  lastError(): string {
    return this.transport.lastError();
  }

  setNumber(key: string, value: number): void {
    this.setItems([PeerItem.number(key, value)]);
  }

  setText(key: string, value: string): void {
    this.setItems([PeerItem.text(key, value)]);
  }

  /** Merkt Werte und sendet sie. */
  setItems(items: PeerItem[]): void {
    const now: number = this.clock.now();
    for (let i: number = 0; i < items.length; i++) {
      this.pending.set(items[i].key, items[i]);
      this.pendingAt.set(items[i].key, now);
    }
    this.push();
  }

  /** „Alle Daten löschen“: Der Vermerk geht an die Tastatur und bleibt, bis sie ihn bestätigt. */
  erase(at: number): void {
    this.pendingErase = at;
    this.pendingEraseAt = this.clock.now();
    this.push();
  }

  /** Fragt die Tastatur nach ihrem Stand; höchstens alle ASK_GAP_MS. */
  ask(force: boolean = false): void {
    if (!this.started) {
      return;
    }
    const now: number = this.clock.now();
    if (!force && now - this.lastAskAt < ASK_GAP_MS) {
      return;
    }
    this.lastAskAt = now;
    this.send(new PeerMessage(PeerKind.ASK, PeerRole.APP));
  }

  /** Fragt die Tastatur nach ihrem Bericht. */
  askReport(): void {
    if (!this.started) {
      return;
    }
    this.send(new PeerMessage(PeerKind.ASK_REPORT, PeerRole.APP));
  }

  /** Löscht einen Teil des Berichts auf der Seite der Tastatur; sie sendet danach den neuen Stand. */
  clearReport(what: string): void {
    if (!this.started) {
      return;
    }
    const message: PeerMessage = new PeerMessage(PeerKind.CLEAR, PeerRole.APP);
    message.text = what;
    this.send(message);
  }

  private push(): void {
    if (!this.started) {
      return;
    }
    this.prune();
    if (this.pending.size === 0 && this.pendingErase === 0) {
      return;
    }
    this.seq = Math.max(this.seq + 1, this.clock.now());
    this.pushedSeq = this.seq;
    const message: PeerMessage = new PeerMessage(PeerKind.PUSH, PeerRole.APP);
    message.seq = this.seq;
    message.eraseAt = this.pendingErase;
    this.pending.forEach((item: PeerItem): void => {
      message.items.push(item);
    });
    this.send(message);
    this.host.linkChanged();
  }

  private prune(): void {
    const now: number = this.clock.now();
    const stale: string[] = [];
    this.pendingAt.forEach((at: number, key: string): void => {
      if (now - at > PENDING_TTL_MS) {
        stale.push(key);
      }
    });
    for (let i: number = 0; i < stale.length; i++) {
      this.pending.delete(stale[i]);
      this.pendingAt.delete(stale[i]);
    }
    if (this.pendingErase > 0 && now - this.pendingEraseAt > PENDING_TTL_MS) {
      this.pendingErase = 0;
    }
  }

  private received(text: string): void {
    if (!this.started) {
      return;
    }
    const message: PeerMessage | undefined = PeerCodec.decode(text);
    if (message === undefined || message.from !== PeerRole.KEYBOARD) {
      return;
    }
    this.heardAt = this.clock.now();
    if (message.kind === PeerKind.STATE) {
      this.takeState(message);
    } else if (message.kind === PeerKind.HELLO) {
      if (this.pendingCount() > 0) {
        this.push();
      } else {
        // Die Tastatur begrenzt ihr „hello“ selbst; hier wird nicht gedrosselt, sonst ginge die Antwort auf den Start der App verloren.
        this.ask(true);
      }
    } else if (message.kind === PeerKind.REPORT) {
      const report: PeerReport | undefined = message.report;
      if (report !== undefined) {
        this.reportAt = this.clock.now();
        this.host.keyboardReport(report);
      }
    }
    this.host.linkChanged();
  }

  private send(message: PeerMessage): boolean {
    const text: string = PeerCodec.encode(message);
    if (text.length === 0) {
      return false;
    }
    const ok: boolean = this.transport.publish(text);
    if (ok) {
      this.sent++;
    }
    return ok;
  }

  private takeState(message: PeerMessage): void {
    if (this.pushedSeq > 0 && message.ack >= this.pushedSeq) {
      // Die Tastatur hat den letzten Push übernommen, und er enthielt alles, was noch aussteht.
      this.pending.clear();
      this.pendingAt.clear();
      this.pendingErase = 0;
    }
    this.prune();
    const open: PeerItem[] = [];
    this.pending.forEach((item: PeerItem): void => {
      open.push(item);
    });
    this.host.keyboardState(message.text, open);
  }
}
