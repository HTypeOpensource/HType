import { EmailMemory, isEmailChar } from './EmailMemory';

/** So viele Vorschläge zeigt die Leiste. */
export const EMAIL_HINT_COUNT: number = 3;

/**
 * Gängige Domains in der Reihenfolge, in der sie nach dem „@“ erscheinen: zuerst die weltweit großen Anbieter, dann die in
 * Deutschland verbreiteten. Eigene Domains (aus den gemerkten Adressen) stehen immer davor.
 */
export const COMMON_DOMAINS: string[] = [
  'gmail.com', 'outlook.com', 'icloud.com', 'gmx.de', 'web.de', 'yahoo.com', 'hotmail.de', 'hotmail.com', 't-online.de',
  'outlook.de', 'gmx.net', 'googlemail.com', 'yahoo.de', 'live.de', 'freenet.de', 'posteo.de', 'mail.de', 'proton.me',
  'protonmail.com', 'me.com', 'aol.com', 'mailbox.org', 'arcor.de', 'online.de', 'gmx.at', 'gmx.ch', 'bluewin.ch'
];

export enum EmailHintKind {
  /** Eine gemerkte Adresse ersetzt alles, was von der Adresse schon dasteht. */
  ADDRESS = 0,
  /** Eine Domain ersetzt, was hinter dem „@“ schon dasteht. */
  DOMAIN = 1
}

/** Ein Vorschlag der Leiste beim Tippen einer E-Mail-Adresse. */
export class EmailHint {
  readonly kind: EmailHintKind;
  /** Was die Leiste zeigt. */
  readonly label: string;
  /** Was ins Feld kommt. */
  readonly insert: string;
  /** So viele Zeichen vor dem Cursor werden dabei ersetzt. */
  readonly replaceLength: number;
  /** Die ganze Adresse, die danach im Feld steht (für das Gedächtnis). */
  readonly address: string;

  constructor(kind: EmailHintKind, label: string, insert: string, replaceLength: number, address: string) {
    this.kind = kind;
    this.label = label;
    this.insert = insert;
    this.replaceLength = replaceLength;
    this.address = address;
  }
}

/**
 * Das Stück am Textende, das zu einer Adresse gehören kann: alle Zeichen bis zum letzten Leerzeichen oder anderen Zeichen,
 * das in keiner Adresse vorkommt. Leer, wenn der Text mit so einem Zeichen endet.
 */
export function emailTokenOf(tail: string): string {
  let start: number = tail.length;
  while (start > 0 && isEmailChar(tail.charCodeAt(start - 1))) {
    start--;
  }
  return tail.substring(start);
}

/**
 * Vorschläge beim Tippen einer E-Mail-Adresse (Teil 30).
 *  - In einem E-Mail-Feld, bevor ein „@“ steht: die gemerkten Adressen, die so beginnen (in einem leeren Feld die meistbenutzten).
 *  - Nach dem „@“ (in jedem Feld, in dem die Tastatur mitliest): zuerst gemerkte Adressen, die so beginnen, dann Domains –
 *    die eigenen zuerst, dann die gängigen –, gefiltert nach dem, was hinter dem „@“ schon steht.
 * In normalen Textfeldern gibt es vor dem „@“ nichts: Dort gehören die Felder der Leiste den Wortvorschlägen.
 */
export class EmailSuggest {
  static hints(tail: string, complete: boolean, memory: EmailMemory, emailField: boolean): EmailHint[] {
    const out: EmailHint[] = [];
    const token: string = emailTokenOf(tail);
    // Steht vor dem Stück noch Unbekanntes (das mitgelesene Textende ist abgeschnitten), ist sein Anfang nicht sicher.
    if (token.length === tail.length && !complete && tail.length > 0) {
      return out;
    }
    const at: number = token.indexOf('@');
    const lower: string = token.toLowerCase();
    if (at < 0) {
      if (!emailField) {
        return out;
      }
      const known: string[] = memory.list();
      for (let i: number = 0; i < known.length && out.length < EMAIL_HINT_COUNT; i++) {
        if (known[i].toLowerCase().startsWith(lower)) {
          out.push(new EmailHint(EmailHintKind.ADDRESS, known[i], known[i], token.length, known[i]));
        }
      }
      return out;
    }
    if (at === 0 || at !== token.lastIndexOf('@')) {
      // „@name“ ist eine Erwähnung, zwei „@“ sind keine Adresse.
      return out;
    }
    const local: string = token.substring(0, at);
    const typedDomain: string = lower.substring(at + 1);
    const known: string[] = memory.list();
    for (let i: number = 0; i < known.length && out.length < EMAIL_HINT_COUNT - 1; i++) {
      const candidate: string = known[i].toLowerCase();
      if (candidate.startsWith(lower) && candidate !== lower) {
        out.push(new EmailHint(EmailHintKind.ADDRESS, known[i], known[i], token.length, known[i]));
      }
    }
    const domains: string[] = memory.domains();
    for (let i: number = 0; i < COMMON_DOMAINS.length; i++) {
      if (!domains.includes(COMMON_DOMAINS[i])) {
        domains.push(COMMON_DOMAINS[i]);
      }
    }
    for (let i: number = 0; i < domains.length && out.length < EMAIL_HINT_COUNT; i++) {
      const domain: string = domains[i];
      if (!domain.startsWith(typedDomain) || domain === typedDomain) {
        continue;
      }
      const address: string = `${local}@${domain}`;
      let shown: boolean = false;
      for (let k: number = 0; k < out.length; k++) {
        if (out[k].address.toLowerCase() === address.toLowerCase()) {
          shown = true;
          break;
        }
      }
      if (!shown) {
        out.push(new EmailHint(EmailHintKind.DOMAIN, domain, domain, typedDomain.length, address));
      }
    }
    return out;
  }
}
