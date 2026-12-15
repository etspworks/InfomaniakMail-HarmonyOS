import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';

@Builder
function noIllustration() {
}

/**
 * InfomaniakCoreSwiftUI DiscoveryView (shown by mailDiscoveryPresenter as a floating panel): the illustration,
 * a centred title and description, the full-width primary button and the "Later" text button.
 */
@ComponentV2
export struct DiscoveryView {
  /** DiscoveryItem.content .lottie: a custom illustration instead of the image. */
  @BuilderParam illustration: () => void = noIllustration;
  @Param hasIllustration: boolean = false;
  @Param image: ResourceStr = '';
  @Param title: string = '';
  @Param description: string = '';
  @Param primaryLabel: string = '';
  @Param showLater: boolean = true;
  /** completionHandler(true) */
  @Event onPrimary: () => void = () => {
  };
  /** completionHandler(false) */
  @Event onLater: () => void = () => {
  };

  build() {
    Column() {
      if (this.hasIllustration) {
        Column() {
          this.illustration()
        }
        .width('100%')
        .margin({ top: Pad.large, bottom: Pad.huge })
      } else {
        Image(this.image)
          .height(130)
          .objectFit(ImageFit.Contain)
          .margin({ top: Pad.large, bottom: Pad.huge })
          .accessibilityLevel('no')
      }
      Text(this.title)
        .attributeModifier(TS.header2)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .textAlign(TextAlign.Center)
        .width('100%')
        .margin({ bottom: Pad.large })
      Text(this.description)
        .attributeModifier(TS.bodySecondary)
        .textAlign(TextAlign.Center)
        .width('100%')
        .margin({ bottom: Pad.large })
      Button(this.primaryLabel)
        .width('100%')
        .height(56)
        .borderRadius(16)
        .backgroundColor(settings.primary())
        .fontColor(settings.onAccent())
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .onClick(() => this.onPrimary())
      if (this.showLater) {
        Text(Res.s('buttonLater'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .padding(Pad.medium)
          .margin({ top: Pad.mini })
          .onClick(() => this.onLater())
      }
    }
    .width('100%')
    .constraintSize({ maxWidth: 600 })
    .padding({ left: Pad.large, right: Pad.large, bottom: Pad.large })
  }
}
