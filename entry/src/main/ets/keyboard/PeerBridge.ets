import { Log } from '../common/Log';
import {
  CLEAR_CRASH, CLEAR_STATS, CommonEventTransport, KeyboardPeer, KeyboardPeerHost, PeerClock, PeerItem, PeerReport, PeerTransport, SystemPeerClock
} from '../common/PeerLink';
import { CRASH_FILE } from './guard/CrashLog';
import { RUN_FILE } from './guard/RunLog';
import { DEVSTATS_FILE } from './DevStatsFile';
import { KeyActions } from './KeyActions';
import { KeyboardSettings } from './KeyboardSettings';
import { PersonalFileIo } from './predict/PersonalDictionary';
import { SandboxFileIo } from './predict/PersonalStorage';

const TAG: string = 'Verbindung';

/**
 * Die Verbindung der Tastatur zur Einstellungs-App (Teil 40; Aufbau und Gründe in common/PeerLink.ets). Die Tastatur läuft in einer
 * eigenen Sandbox und sieht die Dateien der App nicht; Werte der App kommen deshalb als Nachricht an, werden hier in die
 * Einstellungen der Tastatur geschrieben und gelten sofort. Umgekehrt meldet die Tastatur ihren Stand und ihren Bericht.
 */
export class KeyboardLink implements KeyboardPeerHost {
  private readonly settings: KeyboardSettings;
  private readonly actions: KeyActions;
  private readonly dir: string;
  private readonly beforeReport: () => void;
  private readonly peer: KeyboardPeer;
  /** Solange die Tastatur Werte der App übernimmt, soll das Speichern keine zweite Meldung an die App auslösen. */
  private applying: boolean = false;

  constructor(settings: KeyboardSettings, actions: KeyActions, dir: string, beforeReport: () => void,
    transport: PeerTransport = new CommonEventTransport(), clock: PeerClock = new SystemPeerClock()) {
    this.settings = settings;
    this.actions = actions;
    this.dir = dir;
    this.beforeReport = beforeReport;
    this.peer = new KeyboardPeer(transport, this, clock);
  }

  /** Beginnt zu lauschen und meldet sich bei der App. */
  start(): void {
    this.settings.watchCommits((): void => {
      if (!this.applying) {
        this.peer.changed();
      }
    });
    this.peer.start();
  }

  stop(): void {
    this.settings.watchCommits(undefined);
    this.peer.stop();
  }

  /** Ein Eingabefeld beginnt: Die App erfährt, dass die Tastatur läuft, und schickt, was noch aussteht. */
  announce(): void {
    this.peer.announce();
  }

  /** Wie viele Nachrichten die Tastatur gesendet hat (für Tests und die Messwerte). */
  sentCount(): number {
    return this.peer.sent;
  }

  settingsText(): string {
    return this.settings.exportText();
  }

  applyItems(items: PeerItem[]): void {
    this.applying = true;
    let applied: number = 0;
    try {
      for (let i: number = 0; i < items.length; i++) {
        if (this.settings.applyItem(items[i])) {
          applied++;
        }
      }
    } finally {
      this.applying = false;
    }
    if (applied > 0) {
      this.actions.applyRemoteSettings();
    }
  }

  applyErase(at: number): void {
    if (this.actions.eraseFromApp(at)) {
      Log.info(TAG, 'Alle Daten auf Wunsch der App vergessen');
    }
  }

  reportParts(): PeerReport {
    try {
      this.beforeReport();
    } catch (e) {
      Log.fail(TAG, 'Messwerte nicht gesichert', e as Error);
    }
    return new PeerReport(this.fileText(RUN_FILE), this.fileText(CRASH_FILE), this.fileText(DEVSTATS_FILE), Date.now());
  }

  clearReport(what: string): void {
    if (what === CLEAR_CRASH) {
      new SandboxFileIo(this.dir, CRASH_FILE, TAG).remove();
      new SandboxFileIo(this.dir, RUN_FILE, TAG).remove();
    } else if (what === CLEAR_STATS) {
      new SandboxFileIo(this.dir, DEVSTATS_FILE, TAG).remove();
    }
  }

  private fileText(name: string): string {
    const io: PersonalFileIo = new SandboxFileIo(this.dir, name, TAG);
    const text: string | undefined = io.read();
    return text === undefined ? '' : text;
  }
}
