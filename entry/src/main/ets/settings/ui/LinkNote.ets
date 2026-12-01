import { formatClock } from '../DisplayText';
import { SettingsModel } from '../SettingsModel';
import { BodyText, SettingsCard } from './Rows';

/**
 * Statuszeile der Verbindung zur Tastatur (Teil 40). Die Tastatur läuft in einer eigenen Sandbox und bekommt Einstellungen nur über
 * Nachrichten. Die Zeile zeigt, ob sie sich gemeldet hat und ob noch etwas auf sie wartet; so sieht man sofort, warum eine
 * Änderung noch nicht wirkt.
 */
@ComponentV2
export struct LinkNote {
  @Local model: SettingsModel = SettingsModel.get();

  build() {
    SettingsCard() {
      BodyText({ text: this.message() })
      if (this.errorText().length > 0) {
        BodyText({ text: $r('app.string.link_error', this.errorText()) })
      }
    }
  }

  /** Der letzte Fehler des Übertragungswegs; leer, wenn es keinen gab. */
  private errorText(): string {
    return this.model.linkTick >= 0 ? this.model.linkError() : '';
  }

  /** Der Text je nach Stand: Änderungen warten, Tastatur verbunden, Tastatur länger still, noch nie gemeldet. */
  private message(): Resource {
    // linkTick wird gelesen, damit sich die Zeile mit jeder Nachricht erneuert.
    const tick: number = this.model.linkTick;
    const pending: number = this.model.linkPending();
    const heardAt: number = this.model.linkHeardAt();
    if (pending > 0 && tick >= 0) {
      return $r('app.string.link_pending', pending);
    }
    if (heardAt <= 0) {
      return $r('app.string.link_never');
    }
    return this.model.linkAlive() ? $r('app.string.link_alive', formatClock(heardAt)) :
      $r('app.string.link_idle', formatClock(heardAt));
  }
}
