import { KeyboardState } from '../KeyboardState';
import { ClipAdd, ClipboardHistory, ClipNotice, ClipPin } from './ClipboardHistory';
import { ClipboardStorage } from './ClipboardStorage';
import { PersonalFileIo } from '../predict/PersonalDictionary';

/**
 * Bedeutung der Bedienung des Verlaufs der Zwischenablage: öffnen, aus der Zwischenablage übernehmen, Eintrag
 * einfügen, fixieren, löschen. Der Verlauf füllt sich auf zwei Wegen (Teil 29): Darf die Tastatur die Zwischenablage lesen
 * (Berechtigung erteilt), kommt jeder kopierte Text von selbst hinein, sobald ein Eingabefeld offen ist (remember). Sonst
 * füllt er sich über den Einfügen-Knopf des Systems in der Fläche: Der Knopf gibt der Tastatur für diesen Moment das Recht
 * zu lesen, die Oberfläche übergibt den Text an „captured“, und er wird nur in den Verlauf gelegt, nicht eingefügt.
 *
 * In Passwort-, Zahlen- und ähnlichen Feldern ist der Verlauf gesperrt: nichts wird übernommen, nichts gezeigt.
 */
export class ClipboardController {
  readonly history: ClipboardHistory = new ClipboardHistory();
  readonly storage: ClipboardStorage = new ClipboardStorage();
  /** Uhr in Millisekunden seit 1970 (die Tests ersetzen sie). */
  clock: () => number = (): number => Date.now();

  private readonly state: KeyboardState;
  /** Fügt einen Text an der Cursorstelle des Feldes ein. */
  private readonly insert: (text: string) => void;

  constructor(state: KeyboardState, insert: (text: string) => void) {
    this.state = state;
    this.insert = insert;
  }

  /** Verbindet die Ablage der fixierten Einträge und zeigt, was dort liegt. */
  attach(io: PersonalFileIo): void {
    this.storage.attach(io, this.history, this.clock());
    this.publish();
  }

  /** Der Schalter wurde umgelegt. Beim Ausschalten verschwinden alle nicht fixierten Einträge. */
  setEnabled(on: boolean): void {
    this.state.clipboardOn = on;
    if (!on) {
      this.state.closeClipboard();
      this.history.clearUnpinned();
    }
    this.publish();
  }

  /** Öffnet oder schließt die Fläche mit dem Verlauf. Wahr, wenn sie jetzt offen ist. */
  open(open: boolean): boolean {
    if (!open) {
      this.state.closeClipboard();
      return false;
    }
    if (!this.state.clipboardAllowed()) {
      return false;
    }
    // Hat die App die fixierten Einträge gelöscht, soll das sofort gelten.
    this.storage.reloadIfChanged(this.history, this.clock());
    this.state.clipNotice = ClipNotice.NONE;
    this.state.clipboardOpen = true;
    this.publish();
    return true;
  }

  /** Das System hat das Lesen der Zwischenablage nicht freigegeben oder das Lesen ist gescheitert. */
  readFailed(): void {
    if (this.state.clipboardOpen) {
      this.state.clipNotice = ClipNotice.READ_FAILED;
    }
  }

  /**
   * Der Text der Zwischenablage nach einem Tippen auf den Einfügen-Knopf in der Fläche. Er kommt nur in den Verlauf (oben)
   * und wird nicht von selbst eingefügt: Die Fläche bleibt offen, die Leiste sagt „übernommen“, und ein Tippen auf den Eintrag
   * fügt ihn ein. So geht nichts verloren, auch wenn das direkte Einfügen einmal nicht möglich ist. Leerer oder zu langer Text
   * kommt nicht hinein, die Leiste sagt warum.
   */
  captured(text: string): void {
    if (!this.state.clipboardOpen || !this.state.clipboardAllowed()) {
      return;
    }
    const result: ClipAdd = this.history.add(text, this.clock());
    if (result === ClipAdd.EMPTY) {
      this.state.clipNotice = ClipNotice.EMPTY;
      return;
    }
    if (result === ClipAdd.TOO_LONG) {
      this.state.clipNotice = ClipNotice.TOO_LONG;
      return;
    }
    this.state.clipNotice = ClipNotice.STORED;
    this.afterChange();
  }

  /**
   * Legt einen Text in den Verlauf, ohne dass die Fläche offen sein muss (kopierter Text, den die Leiste anbietet oder
   * einfügt). Ohne eingeschalteten Verlauf geschieht nichts. Wahr, wenn der Text jetzt im Verlauf steht.
   */
  remember(text: string): boolean {
    if (!this.state.clipboardOn) {
      return false;
    }
    const result: ClipAdd = this.history.add(text, this.clock());
    if (result === ClipAdd.EMPTY || result === ClipAdd.TOO_LONG) {
      return false;
    }
    this.afterChange();
    return true;
  }

  /** Ein Eintrag der Liste wird ins Feld eingefügt; danach schließt die Fläche. */
  insertEntry(id: number): void {
    if (!this.state.clipboardOpen || !this.state.clipboardAllowed()) {
      return;
    }
    this.history.purge(this.clock());
    const text: string | undefined = this.history.textOf(id);
    this.publish();
    if (text === undefined) {
      return;
    }
    this.insert(text);
    this.state.closeClipboard();
  }

  /** Fixiert einen Eintrag oder löst die Fixierung. */
  togglePin(id: number): void {
    const result: ClipPin = this.history.togglePin(id, this.clock());
    this.state.clipNotice = result === ClipPin.LIMIT ? ClipNotice.PIN_LIMIT : ClipNotice.NONE;
    this.afterChange();
  }

  /** Löscht einen Eintrag. */
  remove(id: number): void {
    this.history.remove(id);
    this.state.clipNotice = ClipNotice.NONE;
    this.afterChange();
  }

  /** „Leeren“: löscht alle nicht fixierten Einträge. */
  clear(): void {
    this.history.clearUnpinned();
    this.state.clipNotice = this.history.pinnedCount() > 0 ? ClipNotice.KEPT_PINNED : ClipNotice.NONE;
    this.afterChange();
  }

  /** Löscht alles, auch die fixierten Einträge und die Datei (für „alle Daten löschen“). */
  eraseAll(): void {
    this.history.clearAll();
    this.afterChange();
    this.storage.removeFile();
  }

  /** Abgelaufene Einträge verschwinden, die Anzeige wird neu aufgebaut. */
  publish(): void {
    this.state.clipList = this.history.items(this.clock());
  }

  private afterChange(): void {
    this.publish();
    if (this.history.takePinnedChange()) {
      this.storage.save(this.history);
    }
  }
}
