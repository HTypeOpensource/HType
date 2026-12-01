import { findCode } from '../clip/CodeDetector';

/**
 * Teil 35: Bestätigungscodes direkt aus dem Ereignis „SMS empfangen“ des Systems (Versuch).
 *
 * Offen ist, was das Ereignis auf dem Gerät mitbringt: Die Dokumentation nennt weder die Namen der Parameter noch ihre Form
 * (das Rohformat der SMS als Zahlenliste, als Hex-Text, schon fertiger Text). Diese Datei nimmt deshalb alles, was nach einer
 * SMS aussieht, und macht daraus Text: eine Zahlenliste oder ein langer Hex-Text gilt als Rohformat (PDU) und wird vom System
 * gelesen (sms.createMessage), jeder andere Text gilt als Nachricht. Zusätzlich beschreibt sie, was angekommen ist (Namen und
 * Art der Parameter, nie Inhalte), damit die Entwickler-Seite zeigt, woran es liegt, wenn kein Code erscheint.
 *
 * Nichts davon wird protokolliert oder gespeichert, was in der SMS steht; der Code lebt nur im Arbeitsspeicher (ClipOffer).
 */

/** So lang darf die Beschreibung der Parameter höchstens sein (Zeichen). */
export const SHAPE_MAX_CHARS: number = 160;
/** Kürzeste Zahlenliste, die als Rohformat einer SMS gilt (eine SMS-PDU ist länger). */
export const PDU_MIN_BYTES: number = 8;
/** Kürzester Hex-Text, der als Rohformat gilt (Zeichen). */
export const PDU_MIN_HEX: number = 20;
/** So tief werden verschachtelte Listen höchstens durchsucht. */
const MAX_DEPTH: number = 2;
/** Mehr Kandidaten als das schaut sich niemand an. */
const MAX_CANDIDATES: number = 6;

/** Was ein Ereignis an Nachrichtenmaterial mitbrachte. */
export class SmsMaterial {
  /** Rohformate (je ein Byte pro Zahl, 0 bis 255). */
  readonly pdus: number[][] = [];
  /** Fertige Texte. */
  readonly texts: string[] = [];
  /** Beschreibung der Parameter: Name und Art, zum Beispiel „pdu:Liste(31) slotId:Zahl“. */
  shape: string = '';
}

/** Macht aus einem Rohformat den Text der SMS; leer, wenn das System es nicht lesen kann. */
export interface SmsDecoder {
  decode(pdu: number[]): Promise<string>;
}

/** Wohin der Leser seine Ergebnisse gibt. */
export interface SmsSink {
  /** Ein Bestätigungscode wurde erkannt. */
  code(code: string): void;
  /** Kurzer Bericht für die Entwickler-Seite (nie Inhalt). */
  report(text: string): void;
}

function isHexChar(c: number): boolean {
  return (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
}

/** Ein langer Text aus Hex-Zeichen mit gerader Länge: das Rohformat einer SMS als Text. */
export function looksLikeHexPdu(text: string): boolean {
  if (text.length < PDU_MIN_HEX || text.length % 2 !== 0) {
    return false;
  }
  for (let i = 0; i < text.length; i++) {
    if (!isHexChar(text.charCodeAt(i))) {
      return false;
    }
  }
  return true;
}

export function hexToBytes(text: string): number[] {
  const out: number[] = [];
  for (let i = 0; i + 1 < text.length; i += 2) {
    out.push(parseInt(text.substring(i, i + 2), 16));
  }
  return out;
}

function kindName(value: Object): string {
  if (typeof value === 'string') {
    return `Text(${value.length})`;
  }
  if (typeof value === 'number') {
    return 'Zahl';
  }
  if (typeof value === 'boolean') {
    return 'Wahrheitswert';
  }
  if (value instanceof Array) {
    return `Liste(${(value as Object[]).length})`;
  }
  return 'Objekt';
}

/** Ist jedes Element eine Zahl? Dann ist es eine Folge von Bytes. */
function allNumbers(list: Object[]): boolean {
  for (const item of list) {
    if (typeof item !== 'number') {
      return false;
    }
  }
  return list.length > 0;
}

function toBytes(list: Object[]): number[] {
  const out: number[] = [];
  for (const item of list) {
    // Vorzeichenbehaftete Bytes (-128 bis 127) auf 0 bis 255 bringen.
    out.push(((item as number) % 256 + 256) % 256);
  }
  return out;
}

function collect(value: Object, material: SmsMaterial, depth: number): void {
  if (typeof value === 'string') {
    if (looksLikeHexPdu(value)) {
      if (material.pdus.length < MAX_CANDIDATES) {
        material.pdus.push(hexToBytes(value));
      }
    } else if (value.length >= 4 && material.texts.length < MAX_CANDIDATES) {
      material.texts.push(value);
    }
    return;
  }
  if (value instanceof Array && depth <= MAX_DEPTH) {
    const list: Object[] = value as Object[];
    if (allNumbers(list)) {
      if (list.length >= PDU_MIN_BYTES && material.pdus.length < MAX_CANDIDATES) {
        material.pdus.push(toBytes(list));
      }
      return;
    }
    for (const item of list) {
      collect(item, material, depth + 1);
    }
  }
}

/**
 * Sucht in den Parametern eines Ereignisses (und im Textfeld „data“, falls vorhanden) nach Rohformat und Text und beschreibt,
 * was angekommen ist.
 */
export function inspectEvent(parameters: Record<string, Object> | undefined, data: string): SmsMaterial {
  const material: SmsMaterial = new SmsMaterial();
  const parts: string[] = [];
  if (parameters !== undefined) {
    const keys: string[] = Object.keys(parameters);
    for (const key of keys) {
      const value: Object | undefined = parameters[key];
      if (value === undefined) {
        continue;
      }
      parts.push(`${key.substring(0, 20)}:${kindName(value)}`);
      collect(value, material, 0);
    }
  }
  if (data.length > 0) {
    parts.push(`data:Text(${data.length})`);
    collect(data, material, 0);
  }
  material.shape = parts.length === 0 ? 'keine Parameter' : parts.join(' ').substring(0, SHAPE_MAX_CHARS);
  return material;
}

/**
 * Liest ein Ereignis „SMS empfangen“: Rohformate vom System entschlüsseln lassen, in allen Texten nach einem Bestätigungscode
 * suchen, den ersten Fund melden. Der Bericht sagt, was geschah (Form der Parameter, wie viele Nachrichten gelesen wurden,
 * ob ein Code erkannt wurde), nie was in der Nachricht stand.
 */
export class SmsCodeReader {
  private readonly decoder: SmsDecoder;
  private readonly sink: SmsSink;

  constructor(decoder: SmsDecoder, sink: SmsSink) {
    this.decoder = decoder;
    this.sink = sink;
  }

  async handle(parameters: Record<string, Object> | undefined, data: string): Promise<boolean> {
    const material: SmsMaterial = inspectEvent(parameters, data);
    const texts: string[] = [];
    for (const text of material.texts) {
      texts.push(text);
    }
    let decoded: number = 0;
    let fault: string = '';
    for (const pdu of material.pdus) {
      let text: string = '';
      try {
        text = await this.decoder.decode(pdu);
      } catch (e) {
        // Nur die Art des Fehlers, nie dessen Meldung (sie könnte Teile der Nachricht enthalten).
        fault = (e as Error).name;
      }
      if (text.length > 0) {
        decoded++;
        texts.push(text);
      }
    }
    let code: string = '';
    for (const text of texts) {
      code = findCode(text);
      if (code.length > 0) {
        break;
      }
    }
    this.sink.report(`SMS-Ereignis. Parameter: ${material.shape}. Rohformate ${material.pdus.length}, gelesen ${decoded}, ` +
      `Texte ${material.texts.length}${fault.length > 0 ? ', Fehler beim Lesen: ' + fault : ''}. ` +
      `Code erkannt: ${code.length > 0 ? 'ja' : 'nein'}.`);
    if (code.length > 0) {
      this.sink.code(code);
      return true;
    }
    return false;
  }
}
