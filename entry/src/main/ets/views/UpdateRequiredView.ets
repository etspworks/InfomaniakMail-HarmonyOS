import { Want } from '@kit.AbilityKit';
import { productViewManager } from '@kit.StoreKit';
import { Res } from '../common/Res';
import { settings } from '../common/Settings';
import { TS, Pad } from '../common/Styles';
import { appState } from '../state/AppState';

/**
 * URLConstants.getStoreURL(): the app's store page. On HarmonyOS the app's AppGallery page (the iOS app opens its
 * App Store page).
 */
export function openStorePage(): void {
  const ctx = appState.ctx;
  if (!ctx) {
    return;
  }
  const want: Want = { parameters: { 'bundleName': ctx.abilityInfo.bundleName } };
  try {
    productViewManager.loadProduct(ctx, want, {
      onError: () => {
      }
    });
  } catch (e) {
    // no store on this device: nothing to open
  }
}

/** MailUpdateRequiredView (VersionChecker UpdateRequiredView with the Mail style). */
@ComponentV2
export struct UpdateRequiredView {
  build() {
    Column({ space: Pad.huge }) {
      Column({ space: Pad.huge }) {
        Image($r('app.media.update_required'))
          .objectFit(ImageFit.Contain)
          .width('100%')
          .layoutWeight(1)
          .accessibilityLevel('no')
        Text(Res.s('vc_updateRequiredTitle'))
          .attributeModifier(TS.header2)
        Text(Res.s('vc_updateRequiredDescription'))
          .attributeModifier(TS.bodySecondary)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .constraintSize({ maxWidth: 496 })
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)

      Button(Res.s('vc_updateRequiredButton'))
        .width('100%')
        .constraintSize({ maxWidth: 496 })
        .height(56)
        .borderRadius(16)
        .backgroundColor(settings.primary())
        .fontColor(settings.onAccent())
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .onClick(() => openStorePage())
    }
    .width('100%')
    .height('100%')
    .padding({ left: Pad.large, right: Pad.large, top: appState.topInset, bottom: Pad.medium + appState.bottomInset })
    .backgroundColor($r('app.color.backgroundColor'))
  }
}
