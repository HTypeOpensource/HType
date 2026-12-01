import { CLIP_MAX_CHARS, previewOf } from './ClipboardHistory';
import { findCode } from './CodeDetector';
import { Safe } from '../guard/Safe';

/** So lange nach dem Kopieren bietet die Leiste den Text an (fünf Minuten); danach steht er nur noch im Verlauf. */
export const CLIP_OFFER_MS: number = 300000;
/** So lange steht die Meldung „Einfügen nicht freigegeben“ in der Leiste. */
export const CLIP_OFFER_NOTE_MS: number = 2500;
/** So viele Zeichen des kopierten Textes zeigt die Leiste höchstens. */
export const CLIP_OFFER_PREVIEW_CHARS: number = 48;

/** Was die Leiste zur Zwischenablage gerade anbietet. */
export enum ClipOfferMode {
  NONE = 0,
  /** Die Tastatur kennt den kopierten Text und zeigt ihn; ein Tippen fügt ihn ein. */
  TEXT = 1,
  /**
   * Die Tastatur darf die Zwischenablage nicht selbst lesen: Die Leiste zeigt den Einfügen-Knopf des Systems. Ein Tippen
   * darauf gibt das Lesen für diesen Moment frei, der Text wird eingefügt.
   */
  BUTTON = 2,
  /** Das System hat das Lesen nach dem Tippen auf den Knopf nicht freigegeben; die Leiste meldet es kurz. */
  FAILED = 3,
  /**
   * Der kopierte Text enthält einen Bestätigungscode (Teil 34, etwa aus einer SMS): Die Leiste zeigt nur den Code, ein
   * Tippen fügt nur ihn ein. Der Code kommt nicht in den Verlauf der Zwischenablage.
   */
  CODE = 4
}

/** Ergebnis eines Leseversuchs. */
export class ClipText {
  /** Falsch, wenn das System das Lesen verweigert hat oder es gescheitert ist. */
  readonly ok: boolean;
  /** Der Text; leer, wenn die Zwischenablage keinen Text enthält. */
  readonly text: string;

  constructor(ok: boolean, text: string) {
    this.ok = ok;
    this.text = text;
  }
}

/** Zugang zur Zwischenablage des Systems; die Tastatur benutzt ClipboardReader, die Tests eine Nachbildung. */
export interface ClipSource {
  /** Darf die Tastatur die Zwischenablage ohne Zutun des Nutzers lesen (Berechtigung erteilt)? */
  canRead(): boolean;
  /** Enthält die Zwischenablage Text? Braucht keine Berechtigung. */
  hasText(): boolean;
  /** Zähler der Änderungen der Zwischenablage; -1, wenn er nicht lesbar ist. Braucht keine Berechtigung. */
  changeCount(): number;
  /** Liest den Text. Ohne Berechtigung gelingt das nur direkt nach einem Tippen auf den Einfügen-Knopf des Systems. */
  read(): Promise<ClipText>;
}

/** Wo der zuletzt gesehene Änderungszähler über einen Neustart der Tastatur hinaus liegt. */
export interface ClipSeenStore {
  /** Der gemerkte Zähler; -1, wenn es keinen gibt. */
  load(): number;
  save(count: number): void;
}

/** Was das Angebot von seiner Umgebung braucht (die Tastatur verbindet es mit Zustand, Feld und Verlauf). */
export interface ClipOfferHost {
  /** Ist das Angebot eingeschaltet (Einstellung „Kopierten Text anbieten“)? */
  enabled(): boolean;
  /** Ist gerade ein Feld offen, in dem etwas angeboten werden darf (kein Passwortfeld)? */
  fieldOpen(): boolean;
  /** Zeigt das Angebot in der Leiste (Modus und Kurzfassung des Textes). */
  show(mode: ClipOfferMode, preview: string): void;
  /** Fügt den Text an der Cursorstelle ein. */
  insert(text: string): void;
  /** Legt den Text in den Verlauf der Zwischenablage, wenn der eingeschaltet ist. */
  remember(text: string): void;
  /** Meldet, dass die Tastatur lesen darf oder nicht (für die Anzeige im Verlauf). */
  readable(allowed: boolean): void;
}

/** Kurzfassung für die Leiste: eine Zeile, höchstens CLIP_OFFER_PREVIEW_CHARS Zeichen. */
export function offerPreviewOf(text: string): string {
  const line: string = previewOf(text);
  return line.length > CLIP_OFFER_PREVIEW_CHARS ? line.substring(0, CLIP_OFFER_PREVIEW_CHARS - 1) + '…' : line;
}

/**
 * Das Angebot der Leiste, kopierten Text einzufügen (Teil 29, wie bei Gboard). Die Tastatur hört auf die Meldung des Systems
 * „die Zwischenablage hat sich geändert“ (das braucht keine Berechtigung). Gelesen wird erst, wenn ein Eingabefeld offen ist,
 * und nie in einem Passwortfeld:
 *  - Mit der Berechtigung READ_PASTEBOARD liest die Tastatur den Text und zeigt ihn in der Leiste (TEXT). Ein Tippen fügt ihn
 *    ein. Ist der Verlauf eingeschaltet, kommt der Text auch dorthin.
 *  - Ohne die Berechtigung (das System verweigert das Lesen) zeigt die Leiste den Einfügen-Knopf des Systems (BUTTON). Ein
 *    Tippen darauf gibt das Lesen frei, und der Text wird eingefügt.
 *  - Steht im gelesenen Text ein Bestätigungscode (Teil 34, etwa die kopierte SMS), zeigt die Leiste nur den Code (CODE), und ein
 *    Tippen fügt nur ihn ein. Er kommt nicht in den Verlauf. Ohne Leserecht (Knopf-Weg) sieht die Tastatur den Text nicht
 *    und kann keinen Code erkennen.
 * Das Angebot verschwindet, sobald der Nutzer tippt, es benutzt oder wegwischt, und spätestens nach CLIP_OFFER_MS. Der Text
 * wird nie protokolliert und außerhalb des Verlaufs nur im Arbeitsspeicher gehalten.
 */
export class ClipOffer {
  /** Uhr in Millisekunden seit 1970 (die Tests ersetzen sie). */
  clock: () => number = (): number => Date.now();

  private readonly host: ClipOfferHost;
  private source: ClipSource | undefined = undefined;
  private mode: ClipOfferMode = ClipOfferMode.NONE;
  private text: string = '';
  /** Die Zwischenablage hat sich geändert, und die Tastatur hat noch nicht darauf reagiert. */
  private pending: boolean = false;
  /** Zeitpunkt der Änderung, auf die sich das Angebot bezieht. */
  private copiedAt: number = 0;
  /** Zuletzt gesehener Zählerstand der Zwischenablage; -1, solange er unbekannt ist. */
  private seenCount: number = -1;
  private seenStore: ClipSeenStore | undefined = undefined;
  /** Zählt jeden neuen Stand; eine späte Antwort auf ein Lesen gilt nur, wenn sich inzwischen nichts geändert hat. */
  private epoch: number = 0;
  private timer: number = -1;

  constructor(host: ClipOfferHost) {
    this.host = host;
  }

  /**
   * Verbindet die Zwischenablage des Systems. Mit „seen“ erkennt ein frisch gestarteter Prozess, dass seit seinem letzten Lauf
   * etwas kopiert wurde, und bietet es im ersten Feld an (die fünf Minuten laufen ab dem ersten Blick). Ohne gemerkten Zähler
   * (erster Start, Daten gelöscht) gilt der Inhalt als alt und wird nicht angeboten.
   */
  attach(source: ClipSource, seen: ClipSeenStore | undefined = undefined): void {
    this.source = source;
    this.seenStore = seen;
    const count: number = source.changeCount();
    const saved: number = seen !== undefined ? seen.load() : -1;
    this.seenCount = count;
    if (count >= 0 && saved >= 0 && count !== saved) {
      this.pending = true;
      this.copiedAt = this.clock();
      this.epoch++;
    } else if (count >= 0 && saved < 0 && seen !== undefined) {
      seen.save(count);
    }
  }

  /** Der Stand der Zwischenablage ist verarbeitet (angeboten, leer oder nicht lesbar): Er wird für den nächsten Start gemerkt. */
  private settle(): void {
    this.pending = false;
    if (this.seenStore !== undefined && this.seenCount >= 0) {
      this.seenStore.save(this.seenCount);
    }
  }

  currentMode(): ClipOfferMode {
    return this.mode;
  }

  /** Das System meldet: Die Zwischenablage hat sich geändert. */
  systemChanged(): void {
    const source: ClipSource | undefined = this.source;
    if (source !== undefined) {
      this.seenCount = source.changeCount();
    }
    this.pending = true;
    this.copiedAt = this.clock();
    this.epoch++;
    this.hide();
    this.resolve();
  }

  /** Ein Eingabefeld beginnt (oder seine Art hat sich geändert): Jetzt darf gelesen und angeboten werden. */
  fieldStarted(): void {
    const source: ClipSource | undefined = this.source;
    if (source !== undefined) {
      // Ist eine Meldung verloren gegangen (die Tastatur war gerade nicht da), zeigt der Zähler die Änderung trotzdem.
      const count: number = source.changeCount();
      if (count >= 0 && this.seenCount >= 0 && count !== this.seenCount) {
        this.pending = true;
        this.copiedAt = this.clock();
        this.epoch++;
      }
      if (count >= 0) {
        this.seenCount = count;
      }
    }
    this.resolve();
  }

  /** Das Feld endet: Die Leiste zeigt nichts mehr; ein noch frisches Angebot kommt im nächsten Feld wieder. */
  fieldStopped(): void {
    this.cancelTimer();
    if (this.mode === ClipOfferMode.FAILED) {
      this.mode = ClipOfferMode.NONE;
    }
    this.host.show(ClipOfferMode.NONE, '');
  }

  /** Die Einstellung wurde umgelegt. */
  settingChanged(): void {
    if (!this.host.enabled()) {
      this.forget();
      return;
    }
    this.resolve();
  }

  /** Der Nutzer tippt (oder wischt das Angebot weg): Es verschwindet und kommt für diesen Text nicht wieder. */
  dismiss(): void {
    if (this.mode === ClipOfferMode.NONE && !this.pending) {
      return;
    }
    this.forget();
  }

  /**
   * Tippen auf das Angebot mit Text oder Code: einfügen, Angebot weg. Ein Text kommt dabei in den Verlauf, ein Code nie
   * (er ist kurzlebig und heikel). Wahr, wenn eingefügt wurde.
   */
  accept(): boolean {
    const code: boolean = this.mode === ClipOfferMode.CODE;
    if ((this.mode !== ClipOfferMode.TEXT && !code) || this.text.length === 0 || !this.host.fieldOpen()) {
      return false;
    }
    const text: string = this.text;
    this.forget();
    if (!code) {
      this.host.remember(text);
    }
    this.host.insert(text);
    return true;
  }

  /**
   * Der Einfügen-Knopf des Systems in der Leiste wurde getippt. Mit „granted“ hat das System das Lesen freigegeben: Der Text
   * wird gelesen, eingefügt und in den Verlauf gelegt. Sonst (oder wenn das Lesen trotzdem scheitert) meldet die Leiste es
   * kurz; nichts stürzt ab, und der Text bleibt über das Feld selbst einfügbar (Bearbeiten › Einfügen).
   */
  buttonTapped(granted: boolean): void {
    const source: ClipSource | undefined = this.source;
    if (this.mode !== ClipOfferMode.BUTTON) {
      return;
    }
    if (!granted || source === undefined) {
      this.fail();
      return;
    }
    const mark: number = this.epoch;
    source.read().then((result: ClipText): void => {
      if (mark !== this.epoch) {
        return;
      }
      if (!result.ok) {
        this.fail();
        return;
      }
      this.forget();
      if (result.text.trim().length === 0 || !this.host.fieldOpen()) {
        return;
      }
      this.host.remember(result.text);
      this.host.insert(result.text);
    }).catch((): void => {
      if (mark === this.epoch) {
        this.fail();
      }
    });
  }

  /**
   * Ein Bestätigungscode kommt direkt von außen (Teil 35: aus dem Ereignis „SMS empfangen“): Die Leiste zeigt ihn wie einen
   * kopierten Code, fünf Minuten lang, sobald ein passendes Feld offen ist. Er ist neuer als alles in der Zwischenablage und
   * ersetzt deren Angebot. Mit ausgeschaltetem Angebot geschieht nichts.
   */
  codeReceived(code: string): void {
    if (!this.host.enabled() || code.length === 0) {
      return;
    }
    this.epoch++;
    this.settle();
    this.text = code;
    this.mode = ClipOfferMode.CODE;
    this.copiedAt = this.clock();
    this.present(this.copiedAt);
  }

  /** Alles vergessen (Angebot aus, „Alle Daten löschen“, Tastatur endet). */
  forget(): void {
    this.settle();
    this.text = '';
    this.epoch++;
    this.hide();
  }

  /** Reagiert auf eine offene Änderung, sobald ein passendes Feld offen ist, und zeigt ein noch gültiges Angebot wieder. */
  private resolve(): void {
    const source: ClipSource | undefined = this.source;
    if (source === undefined || !this.host.enabled()) {
      return;
    }
    if (!this.host.fieldOpen()) {
      return;
    }
    const now: number = this.clock();
    if (!this.pending) {
      this.present(now);
      return;
    }
    const readable: boolean = source.canRead();
    this.host.readable(readable);
    if (!source.hasText()) {
      this.settle();
      return;
    }
    if (!readable) {
      this.settle();
      this.text = '';
      this.mode = ClipOfferMode.BUTTON;
      this.present(now);
      return;
    }
    const mark: number = this.epoch;
    source.read().then((result: ClipText): void => {
      if (mark !== this.epoch) {
        return;
      }
      this.settle();
      if (!result.ok) {
        // Trotz Berechtigung verweigert: Der Knopf des Systems bleibt als Weg.
        this.host.readable(false);
        this.text = '';
        this.mode = ClipOfferMode.BUTTON;
        this.present(this.clock());
        return;
      }
      if (result.text.trim().length === 0 || result.text.length > CLIP_MAX_CHARS) {
        return;
      }
      const code: string = findCode(result.text);
      if (code.length > 0) {
        // Ein Bestätigungscode: Die Leiste zeigt nur ihn, und er bleibt aus dem Verlauf heraus.
        this.text = code;
        this.mode = ClipOfferMode.CODE;
        this.present(this.clock());
        return;
      }
      this.text = result.text;
      this.mode = ClipOfferMode.TEXT;
      this.host.remember(result.text);
      this.present(this.clock());
    }).catch((): void => {
      if (mark === this.epoch) {
        this.settle();
      }
    });
  }

  /** Zeigt das Angebot, solange es frisch ist und ein passendes Feld offen ist; stellt die Uhr für sein Ende. */
  private present(now: number): void {
    this.cancelTimer();
    if (this.mode !== ClipOfferMode.TEXT && this.mode !== ClipOfferMode.BUTTON && this.mode !== ClipOfferMode.CODE) {
      return;
    }
    const left: number = this.copiedAt + CLIP_OFFER_MS - now;
    if (left <= 0) {
      this.forget();
      return;
    }
    if (!this.host.fieldOpen()) {
      return;
    }
    this.host.show(this.mode, this.previewText());
    this.timer = Safe.later('Angebot der Zwischenablage', (): void => {
      this.timer = -1;
      this.forget();
    }, left);
  }

  /** Was die Leiste zum Angebot zeigt: die Kurzfassung des Textes, der Code selbst, beim Knopf nichts. */
  private previewText(): string {
    if (this.mode === ClipOfferMode.TEXT) {
      return offerPreviewOf(this.text);
    }
    return this.mode === ClipOfferMode.CODE ? this.text : '';
  }

  private fail(): void {
    this.settle();
    this.text = '';
    this.cancelTimer();
    this.mode = ClipOfferMode.FAILED;
    this.host.show(ClipOfferMode.FAILED, '');
    this.timer = Safe.later('Angebot der Zwischenablage', (): void => {
      this.timer = -1;
      if (this.mode === ClipOfferMode.FAILED) {
        this.hide();
      }
    }, CLIP_OFFER_NOTE_MS);
  }

  private hide(): void {
    this.cancelTimer();
    this.mode = ClipOfferMode.NONE;
    this.host.show(ClipOfferMode.NONE, '');
  }

  private cancelTimer(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }
}
