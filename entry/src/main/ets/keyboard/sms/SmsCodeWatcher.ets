import { BusinessError, commonEventManager } from '@kit.BasicServicesKit';
import { sms } from '@kit.TelephonyKit';
import { Log } from '../../common/Log';
import { Safe } from '../guard/Safe';
import { SmsCodeReader, SmsDecoder, SmsSink } from './SmsPayload';
import { SmsPermission } from './SmsPermission';

const TAG: string = 'SMS';

/**
 * Namen des Ereignisses „SMS empfangen“. Die Dokumentation nennt es COMMON_EVENT_SMS_RECEIVE_COMPLETED (Wert in der
 * Quelltext-Fassung des Systems: usual.event.SMS_RECEIVE_COMPLETED); eine Seite der Referenz schreibt „RECEIVED“. Ein Name,
 * den es nicht gibt, kostet nichts: Das Ereignis kommt dann einfach nie. Ich habe die Werte nicht gegen das installierte SDK
 * geprüft.
 */
export const SMS_EVENTS: string[] = ['usual.event.SMS_RECEIVE_COMPLETED', 'usual.event.SMS_RECEIVED_COMPLETED'];
/** Die Protokolle, in denen das System das Rohformat einer SMS lesen kann (GSM/UMTS/LTE, dann CDMA). */
const SPECIFICATIONS: string[] = ['3gpp', '3gpp2'];

/** Lässt das System das Rohformat einer SMS lesen (sms.createMessage); das braucht laut Referenz keine Berechtigung. */
class SystemSmsDecoder implements SmsDecoder {
  async decode(pdu: number[]): Promise<string> {
    for (const specification of SPECIFICATIONS) {
      try {
        const message: sms.ShortMessage = await sms.createMessage(pdu, specification);
        if (message.visibleMessageBody.length > 0) {
          return message.visibleMessageBody;
        }
      } catch (e) {
        Log.warn(TAG, `Rohformat nicht lesbar (${specification}, Code ${(e as BusinessError).code})`);
      }
    }
    return '';
  }
}

/**
 * Hört auf das Ereignis „SMS empfangen“ und reicht einen erkannten Bestätigungscode an die Leiste weiter (Teil 35, Versuch).
 *
 * Läuft nur, solange der Tastaturprozess lebt, und nur mit erteilter Berechtigung RECEIVE_SMS. Ohne sie, oder wenn das System das
 * Abonnieren verweigert, passiert nichts außer einem Vermerk für die Entwickler-Seite; die Tastatur arbeitet normal weiter, und
 * der Weg über die Zwischenablage bleibt. Von der SMS selbst wird nichts gespeichert oder protokolliert.
 */
export class SmsCodeWatcher {
  private readonly sink: SmsSink;
  private readonly reader: SmsCodeReader;
  private subscriber: commonEventManager.CommonEventSubscriber | undefined = undefined;
  private starting: boolean = false;
  private stopped: boolean = false;

  constructor(sink: SmsSink) {
    this.sink = sink;
    this.reader = new SmsCodeReader(new SystemSmsDecoder(), sink);
  }

  /** Ist das Ereignis abonniert? */
  get active(): boolean {
    return this.subscriber !== undefined;
  }

  /** Abonniert das Ereignis, wenn die Berechtigung da ist und noch nicht abonniert wurde. Darf beliebig oft aufgerufen werden. */
  start(): void {
    if (this.subscriber !== undefined || this.starting) {
      return;
    }
    this.stopped = false;
    if (!SmsPermission.granted()) {
      this.sink.report('Nicht abonniert: Berechtigung SMS empfangen fehlt (Einstellungen › Eingabe).');
      return;
    }
    this.starting = true;
    const info: commonEventManager.CommonEventSubscribeInfo = { events: SMS_EVENTS };
    commonEventManager.createSubscriber(info).then((created: commonEventManager.CommonEventSubscriber): void => {
      this.starting = false;
      if (this.stopped) {
        return;
      }
      try {
        commonEventManager.subscribe(created, (err: BusinessError, data: commonEventManager.CommonEventData): void => {
          this.received(err, data);
        });
        this.subscriber = created;
        this.sink.report('Abonniert: wartet auf das Ereignis „SMS empfangen“.');
      } catch (e) {
        this.sink.report(`Abonnieren abgelehnt (Code ${(e as BusinessError).code}).`);
      }
    }).catch((e: Error): void => {
      this.starting = false;
      this.sink.report(`Abonnent nicht erstellt (Code ${(e as BusinessError).code}).`);
    });
  }

  /** Meldet das Ereignis ab (Tastatur endet). */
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

  private received(err: BusinessError, data: commonEventManager.CommonEventData): void {
    Safe.run('SMS-Ereignis', (): void => {
      if (err) {
        this.sink.report(`Ereignis mit Fehler (Code ${err.code}).`);
        return;
      }
      const text: string = data.data === undefined ? '' : data.data;
      this.reader.handle(data.parameters, text).catch((e: Error): void => {
        this.sink.report(`SMS-Ereignis nicht auswertbar (${e.name}).`);
      });
    });
  }
}
