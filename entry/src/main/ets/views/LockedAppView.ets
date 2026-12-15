import { appLock } from '../common/AppLock';
import { Res } from '../common/Res';
import { settings } from '../common/Settings';
import { Pad, TS } from '../common/Styles';
import { appState } from '../state/AppState';

/** LockedAppView: logo, lock image, title and Unlock button; asks for authentication when it appears. */
@ComponentV2
export struct LockedAppView {
  aboutToAppear(): void {
    appLock.unlock(Res.s('applock_lockAppTitle'));
  }

  build() {
    Stack() {
      Column({ space: Pad.large }) {
        Image($r('app.media.lock'))
          .width(128)
          .height(128)
          .objectFit(ImageFit.Contain)
        Text(Res.s('applock_lockAppTitle'))
          .attributeModifier(TS.header2)
          .textAlign(TextAlign.Center)
      }
      Column() {
        Image($r('app.media.logo_text'))
          .height(56)
          .objectFit(ImageFit.Contain)
        Blank()
        Button(Res.s('applock_buttonUnlock'))
          .width('100%')
          .height(56)
          .borderRadius(16)
          .backgroundColor(settings.primary())
          .fontColor(settings.onAccent())
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .enabled(!appLock.evaluating)
          .onClick(() => appLock.unlock(Res.s('applock_lockAppTitle')))
      }
      .height('100%')
      .padding({ top: appState.topInset + Pad.large, bottom: appState.bottomInset + 48 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: Pad.large, right: Pad.large })
    .backgroundColor($r('app.color.backgroundColor'))
  }
}
