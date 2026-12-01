import { Symbols } from '../../common/Symbols';
import { noContent } from './Chrome';

const ROW_PADDING_H: number = 20;
const ROW_PADDING_V: number = 14;

@Styles
function groupCard() {
  .width('100%')
  .borderRadius(28)
  .backgroundColor($r('app.color.card_bg'))
  .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
  .borderWidth(0.5)
  .borderColor($r('app.color.key_edge'))
  .clip(true)
}

function noToggle(): void {
}

function noSelect(): void {
}

function noTap(): void {
}

/** Eine wählbare Möglichkeit einer Auswahlzeile: Beschriftung und gespeicherter Zahlenwert. */
export class ChoiceOption {
  readonly label: Resource;
  readonly value: number;

  constructor(label: Resource, value: number) {
    this.label = label;
    this.value = value;
  }
}

/** Eine Gruppe von Zeilen in einer ruhigen Glaskarte, optional mit Überschrift und Fußnote. */
@ComponentV2
export struct SettingsGroup {
  @Param header: Resource | undefined = undefined;
  @Param footer: Resource | undefined = undefined;
  @BuilderParam content: () => void = noContent;

  build() {
    Column({ space: 8 }) {
      if (this.header !== undefined) {
        Text(this.header)
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 12, right: 12 })
      }
      Column() {
        this.content()
      }
      .groupCard()
      if (this.footer !== undefined) {
        Text(this.footer)
          .fontSize(13)
          .lineHeight(19)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')
          .padding({ left: 12, right: 12 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

/** Eine Karte mit freiem Inhalt und gleichem Aussehen (zum Beispiel für Hinweise und Schritte). */
@ComponentV2
export struct SettingsCard {
  @BuilderParam content: () => void = noContent;

  build() {
    Column({ space: 10 }) {
      this.content()
    }
    .alignItems(HorizontalAlign.Start)
    .padding(20)
    .groupCard()
  }
}

@Builder
function RowDivider() {
  Divider()
    .strokeWidth(0.5)
    .color($r('app.color.bar_divider'))
    .margin({ left: ROW_PADDING_H, right: ROW_PADDING_H })
}

/** Zeile mit Schalter. Der Text darunter erklärt, was der Schalter bewirkt. */
@ComponentV2
export struct ToggleRow {
  @Require @Param title: Resource;
  @Param note: Resource | undefined = undefined;
  @Require @Param checked: boolean;
  @Param divider: boolean = true;
  /** Falsch: Der Schalter ist ausgegraut und lässt sich nicht ändern (zum Beispiel die letzte aktive Sprache). */
  @Param canChange: boolean = true;
  @Event onToggle: (value: boolean) => void = noToggle;

  build() {
    Column() {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text(this.title)
            .fontSize(16)
            .fontColor($r('sys.color.font_primary'))
          if (this.note !== undefined) {
            Text(this.note)
              .fontSize(13)
              .lineHeight(18)
              .fontColor($r('sys.color.font_secondary'))
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Toggle({ type: ToggleType.Switch, isOn: this.checked })
          .enabled(this.canChange)
          .onChange((value: boolean): void => {
            if (value !== this.checked) {
              this.onToggle(value);
            }
          })
      }
      .width('100%')
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
  }
}

/** Zeile mit Auswahl aus wenigen Möglichkeiten, die als Reihe von Kapseln erscheinen. */
@ComponentV2
export struct ChoiceRow {
  @Require @Param title: Resource;
  @Param note: Resource | undefined = undefined;
  @Require @Param options: ChoiceOption[];
  @Require @Param selected: number;
  @Param divider: boolean = true;
  @Event onSelect: (value: number) => void = noSelect;

  build() {
    Column() {
      Column({ space: 10 }) {
        Text(this.title)
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.options, (option: ChoiceOption): void => {
            this.Chip(option)
          }, (option: ChoiceOption): string => `${option.value}`)
        }
        if (this.note !== undefined) {
          Text(this.note)
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
  }

  @Builder
  Chip(option: ChoiceOption) {
    Text(option.label)
      .fontSize(14)
      .fontColor(option.value === this.selected ? $r('sys.color.font_on_primary') : $r('sys.color.font_primary'))
      .backgroundColor(option.value === this.selected ? $r('sys.color.brand') : $r('app.color.chip_bg'))
      .borderRadius(18)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .margin({ right: 8, bottom: 8 })
      .onClick((): void => {
        if (option.value !== this.selected) {
          this.onSelect(option.value);
        }
      })
  }
}

/** Zeile mit Wert und zwei Knöpfen (weniger, mehr). */
@ComponentV2
export struct StepperRow {
  @Require @Param title: Resource;
  @Require @Param valueText: string;
  @Param canLess: boolean = true;
  @Param canMore: boolean = true;
  @Param divider: boolean = true;
  @Event onLess: () => void = noTap;
  @Event onMore: () => void = noTap;

  build() {
    Column() {
      Row({ space: 8 }) {
        Text(this.title)
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        this.Step('−', this.canLess, this.onLess)
        Text(this.valueText)
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .width(64)
          .textAlign(TextAlign.Center)
        this.Step('+', this.canMore, this.onMore)
      }
      .width('100%')
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
  }

  @Builder
  Step(label: string, enabled: boolean, action: () => void) {
    Text(label)
      .fontSize(22)
      .fontColor(enabled ? $r('sys.color.font_primary') : $r('sys.color.font_tertiary'))
      .width(40)
      .height(40)
      .textAlign(TextAlign.Center)
      .borderRadius(20)
      .backgroundColor($r('app.color.chip_bg'))
      .onClick((): void => {
        if (enabled) {
          action();
        }
      })
  }
}

/** Zeile, die eine Seite öffnet. */
@ComponentV2
export struct NavRow {
  @Require @Param title: Resource;
  @Param note: Resource | undefined = undefined;
  @Param divider: boolean = true;
  @Event onTap: () => void = noTap;

  build() {
    Column() {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text(this.title)
            .fontSize(16)
            .fontColor($r('sys.color.font_primary'))
          if (this.note !== undefined) {
            Text(this.note)
              .fontSize(13)
              .lineHeight(18)
              .fontColor($r('sys.color.font_secondary'))
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        SymbolGlyph(Symbols.CHEVRON_RIGHT)
          .fontSize(18)
          .fontColor([$r('sys.color.font_tertiary')])
      }
      .width('100%')
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
    .onClick((): void => {
      this.onTap();
    })
  }
}

/** Zeile mit Beschriftung links und Wert rechts, ohne Bedienung. */
@ComponentV2
export struct InfoRow {
  @Require @Param title: Resource;
  @Require @Param value: string;
  @Param divider: boolean = true;

  build() {
    Column() {
      Row({ space: 12 }) {
        Text(this.title)
          .fontSize(16)
          .fontColor($r('sys.color.font_primary'))
          .layoutWeight(1)
        Text(this.value)
          .fontSize(15)
          .fontColor($r('sys.color.font_secondary'))
      }
      .width('100%')
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
  }
}

/** Zeile mit einer Aktion als Text (zum Beispiel „Alles sichern“); gefährliche Aktionen erscheinen in der Warnfarbe. */
@ComponentV2
export struct ActionRow {
  @Require @Param title: Resource;
  @Param note: Resource | undefined = undefined;
  @Param danger: boolean = false;
  @Param active: boolean = true;
  @Param divider: boolean = true;
  @Event onTap: () => void = noTap;

  build() {
    Column() {
      Column({ space: 4 }) {
        Text(this.title)
          .fontSize(16)
          .fontColor(this.titleColor())
        if (this.note !== undefined) {
          Text(this.note)
            .fontSize(13)
            .lineHeight(18)
            .fontColor($r('sys.color.font_secondary'))
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: ROW_PADDING_H, right: ROW_PADDING_H, top: ROW_PADDING_V, bottom: ROW_PADDING_V })

      if (this.divider) {
        RowDivider()
      }
    }
    .width('100%')
    .onClick((): void => {
      if (this.active) {
        this.onTap();
      }
    })
  }

  private titleColor(): ResourceColor {
    if (!this.active) {
      return $r('sys.color.font_tertiary');
    }
    return this.danger ? $r('app.color.danger') : $r('sys.color.brand');
  }
}

/** Fließtext in einer Karte, in der Größe für Erklärungen. */
@ComponentV2
export struct BodyText {
  @Require @Param text: Resource;
  @Param secondary: boolean = true;

  build() {
    Text(this.text)
      .fontSize(14)
      .lineHeight(20)
      .fontColor(this.secondary ? $r('sys.color.font_secondary') : $r('sys.color.font_primary'))
      .width('100%')
  }
}
