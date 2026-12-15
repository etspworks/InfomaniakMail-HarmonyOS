import { settings } from '../../common/Settings';
import { Pad } from '../../common/Styles';
import { iconTint } from '../../common/Tint';

/** MessageHeaderDivider */
@Builder
  export function headerActionDivider() {
  Divider()
    .vertical(true)
    .height(20)
    .strokeWidth(1)
    .color($r('app.color.elementsColor'))
}

/** .ikBorderless(isInlined: true) small button of the header banners. */
@Builder
  export function headerActionButton(title: string, action: () => void) {
  Text(title)
    .fontSize(14)
    .fontWeight(FontWeight.Medium)
    .fontColor(settings.primary())
    .padding({ top: Pad.micro, bottom: Pad.micro })
    .onClick(action)
}

@Builder
  function noActions() {
}

/** MessageHeaderActionView: icon + message, then the inlined actions, with separators. */
@ComponentV2
export struct HeaderActionView {
  @Param icon: Resource | undefined = undefined;
  @Param message: string = '';
  @Param showTopSeparator: boolean = true;
  @Param showBottomSeparator: boolean = false;
  @Param iconColor: ResourceColor = $r('app.color.textSecondaryColor');
  @Param textColor: ResourceColor = $r('app.color.textSecondaryColor');
  @Param shouldDisplayActions: boolean = true;
  @BuilderParam actions: () => void = noActions;

  topPadding(): number {
    if (!this.showTopSeparator && !this.showBottomSeparator) {
      return Pad.mini;
    }
    return this.showTopSeparator ? Pad.micro : 0;
  }

  bottomPadding(): number {
    if (!this.showTopSeparator && !this.showBottomSeparator) {
      return Pad.mini;
    }
    return this.showBottomSeparator ? Pad.micro : 0;
  }

  build() {
    Column({ space: Pad.mini }) {
      if (this.showTopSeparator) {
        Divider()
          .color($r('app.color.elementsColor'))
      }
      Column({ space: Pad.mini }) {
        Row({ space: Pad.small }) {
          if (this.icon) {
            Image(this.icon)
              .width(16)
              .height(16)
              .objectFit(ImageFit.Contain)
              .attributeModifier(iconTint(this.icon, this.iconColor))
          }
          Text(this.message)
            .fontSize(12)
            .fontColor(this.textColor)
            .layoutWeight(1)
        }
        .width('100%')
        if (this.shouldDisplayActions) {
          Row({ space: Pad.mini }) {
            this.actions()
          }
          .padding({ left: 16 + Pad.small })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: Pad.medium, right: Pad.medium, top: this.topPadding(), bottom: this.bottomPadding() })
      if (this.showBottomSeparator) {
        Divider()
          .color($r('app.color.elementsColor'))
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
