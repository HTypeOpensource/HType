/**
 * Zentrale Liste der Systemsymbole. Diese sechs Namen hat der Build in DevEco nicht beanstandet (KEYBOARD, OK,
 * WARNING, HOUSE, LOCK, CHEVRON_RIGHT); der Name „ellipsis“ existiert im SDK nicht und ist ersetzt. Ein falscher
 * Name wird beim Bauen als „Unknown resource name“ gemeldet. Weitere Namen stehen unter
 * https://developer.huawei.com/consumer/cn/design/harmonyos-symbol/
 */
export class Symbols {
  static readonly KEYBOARD: Resource = $r('sys.symbol.keyboard');
  static readonly OK: Resource = $r('sys.symbol.checkmark_circle');
  static readonly WARNING: Resource = $r('sys.symbol.exclamationmark_circle');
  /** Reiter „Start“. */
  static readonly HOUSE: Resource = $r('sys.symbol.house');
  /** Reiter „Datenschutz“. */
  static readonly LOCK: Resource = $r('sys.symbol.lock');
  /** Reiter „Mehr“ (Entwickler, Info und Lizenzen). Ein Drei-Punkte-Symbol kann man hier eintragen, sobald man den Namen kennt. */
  static readonly MORE: Resource = $r('sys.symbol.exclamationmark_circle');
  /** Pfeil am Ende einer Zeile, die eine Seite öffnet. */
  static readonly CHEVRON_RIGHT: Resource = $r('sys.symbol.chevron_right');
}
