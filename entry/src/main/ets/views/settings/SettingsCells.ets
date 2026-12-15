import { Pad, TS } from '../../common/Styles';
import { settings } from '../../common/Settings';
import { iconTint } from '../../common/Tint';
import { Res } from '../../common/Res';

/** SettingsSectionTitleView. */
@ComponentV2
export struct SettingsSectionTitle {
  @Param title: string = '';

  build() {
    Text(this.title)
      .attributeModifier(TS.bodySmallSecondary)
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
  }
}

/** IKDivider. */
@ComponentV2
export struct SettingsDivider {
  build() {
    Divider()
      .strokeWidth(1)
      .color($r('app.color.elementsColor'))
      .margin({ left: Pad.medium, right: Pad.medium })
  }
}

/** SettingsSubMenuLabel: icon, title + optional tertiary subtitle, right chevron. */
@ComponentV2
export struct SettingsSubMenuCell {
  @Param title: string = '';
  @Param subtitle: string = '';
  @Param icon: Resource | undefined = undefined;
  @Event action: () => void = () => {
  };

  build() {
    Row({ space: Pad.medium }) {
      if (this.icon) {
        Image(this.icon)
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
      }
      Column() {
        Text(this.title)
          .attributeModifier(TS.body)
          .width('100%')
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .attributeModifier(TS.bodySmallTertiary)
            .width('100%')
        }
      }
      .layoutWeight(1)
      Image($r('app.media.chevron_up'))
        .width(16)
        .height(16)
        .rotate({ angle: 90 })
        .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
    }
    .width('100%')
    .padding(Pad.medium)
    .backgroundColor($r('app.color.backgroundColor'))
    .stateStyles({ pressed: {.backgroundColor($r('app.color.backgroundCardSelectedColor')) } })
    .onClick(() => this.action())
  }
}

/** SettingsToggleCell. */
@ComponentV2
export struct SettingsToggleCell {
  @Param title: string = '';
  @Param subtitle: string = '';
  @Param isOn: boolean = false;
  @Event onChange: (on: boolean) => void = () => {
  };
  /** What the switch shows: follows isOn, also when the owner refuses a change (isOn stays the same). */
  @Local shown: boolean = false;
  private changes: number = 0;

  aboutToAppear(): void {
    this.shown = this.isOn;
  }

  @Monitor('isOn')
  onIsOn(): void {
    this.shown = this.isOn;
  }

  build() {
    Row({ space: Pad.medium }) {
      Column() {
        Text(this.title)
          .attributeModifier(TS.body)
          .width('100%')
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .attributeModifier(TS.bodySmallTertiary)
            .width('100%')
        }
      }
      .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.shown })
        .selectedColor(settings.primary())
        .onChange((on: boolean) => {
          this.shown = on;
          if (on === this.isOn) {
            return;
          }
          this.onChange(on);
          const change = ++this.changes;
          // The owner may refuse (isOn stays the same). Check only after its new isOn has arrived, so the
          // switch does not flip back mid-animation.
          setTimeout(() => {
            if (change === this.changes && this.isOn !== on) {
              this.shown = this.isOn;
            }
          }, 300);
        })
    }
    .width('100%')
    .padding(Pad.medium)
  }
}

/** One value of a SettingsOptionEnum. */
export class SettingsOption {
  value: string;
  title: string;
  icon: Resource | undefined;
  hint: string;
  tinted: boolean;

  constructor(value: string, title: string, icon?: Resource, hint?: string, tinted?: boolean) {
    this.value = value;
    this.title = title;
    this.icon = icon;
    this.hint = hint ?? '';
    this.tinted = tinted ?? true;
  }
}

/** SettingsOptionCell: optional tertiary icon, title, hint when selected, accent check mark, divider. */
@ComponentV2
export struct SettingsOptionCell {
  @Param option: SettingsOption = new SettingsOption('', '');
  @Param selected: boolean = false;
  @Param isLast: boolean = false;
  @Event action: () => void = () => {
  };

  build() {
    Column() {
      Row({ space: Pad.medium }) {
        Column({ space: Pad.mini }) {
          Row({ space: Pad.medium }) {
            if (this.option.icon) {
              if (this.option.tinted) {
                Image(this.option.icon)
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint(this.option.icon, $r('app.color.textTertiaryColor')))
              } else {
                Image(this.option.icon)
                  .width(24)
                  .height(24)
              }
            }
            Text(this.option.title)
              .attributeModifier(TS.body)
              .layoutWeight(1)
          }
          if (this.option.hint.length > 0 && this.selected) {
            Text(this.option.hint)
              .attributeModifier(TS.bodySmallSecondary)
              .width('100%')
          }
        }
        .layoutWeight(1)
        if (this.selected) {
          // .settingsOptionCellCheckmark: centred on the title line.
          Image($r('app.media.check'))
            .width(16)
            .height(16)
            .margin({ top: this.option.icon ? 4 : 3 })
            .attributeModifier(iconTint($r('app.media.check'), settings.primary()))
        }
      }
      .alignItems(VerticalAlign.Top)
      .width('100%')
      .padding(Pad.medium)
      if (!this.isLast) {
        SettingsDivider()
      }
    }
    .width('100%')
    .backgroundColor($r('app.color.backgroundColor'))
    .stateStyles({ pressed: {.backgroundColor($r('app.color.backgroundCardSelectedColor')) } })
    .accessibilityText(this.option.title)
    .accessibilitySelected(this.selected)
    .onClick(() => this.action())
  }
}

/** The page header of the settings stack: round back button, centred title. */
@ComponentV2
export struct SettingsHeader {
  @Param title: string = '';
  @Event onBack: () => void = () => {
  };

  build() {
    Row() {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontColor([$r('app.color.textPrimaryColor')])
      }
      .width(44)
      .height(44)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
      .accessibilityText(Res.s('contentDescriptionButtonBack'))
      .onClick(() => this.onBack())
      Text(this.title)
        .attributeModifier(TS.bodyMedium)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Column()
        .width(44)
        .height(44)
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
  }
}
