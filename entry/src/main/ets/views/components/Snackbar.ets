import { appState } from '../../state/AppState';
import { settings } from '../../common/Settings';

/** IKSnackBar with the mail style. */
@ComponentV2
export struct SnackbarView {
  build() {
    if (appState.snackVisible) {
      Row() {
        Text(appState.snackMessage)
          .fontSize(16)
          .fontColor($r('app.color.elementsColor'))
          .layoutWeight(1)
        if (appState.snackAction.length > 0) {
          Text(appState.snackAction)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(settings.snackbarAction())
            .margin({ left: 16 })
            .onClick(() => {
              appState.hideSnack();
              appState.snackHandler?.();
            })
        }
      }
      .constraintSize({ maxWidth: 600 })
      // IKSnackBar leaves 16 on each side; width 100% plus the margins would fill the Stack edge to edge.
      .width('calc(100% - 32vp)')
      .padding(16)
      .borderRadius(8)
      .backgroundColor($r('app.color.textPrimaryColor'))
      .margin({
        left: 16, right: 16, bottom: appState.bottomInset + 16 + (appState.snackAnchor > 0 ? appState.snackAnchor :
          (appState.navDepth === 0 ? appState.fabAnchor : 0))
      })
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 100 })).animation({ duration: 250 }))
      .gesture(SwipeGesture({ direction: SwipeDirection.Vertical }).onAction(() => appState.hideSnack()))
    }
  }
}
