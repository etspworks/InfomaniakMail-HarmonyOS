import { Pad, TS } from '../../common/Styles';
import { Res } from '../../common/Res';
import { appState } from '../../state/AppState';
import { TopBarButton } from '../main/ThreadListView';

@Builder
  function noTrailing() {
  Column()
    .width(44)
    .height(44)
}

/** Header of the iOS modal sheets: round close button, centred title, optional trailing button. */
@ComponentV2
export struct SheetHeader {
  @Param title: string = '';
  @Param closeIcon: Resource = $r('app.media.close');
  @Param tint: ResourceColor = $r('app.color.textPrimaryColor');
  @Event onClose: () => void = () => {
  };
  @BuilderParam trailing: () => void = noTrailing;

  build() {
    Row() {
      TopBarButton({
        icon: this.closeIcon,
        dim: 18,
        tint: this.tint,
        label: Res.s('buttonClose'),
        action: () => this.onClose()
      })
      Text(this.title)
        .attributeModifier(TS.bodyMedium)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      this.trailing()
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
  }
}

/** Card of an iOS page sheet shown over the current screen (NavDestination in DIALOG mode). */
@ComponentV2
export struct SheetCard {
  @BuilderParam content: () => void = noTrailing;
  @Local shown: boolean = false;

  aboutToAppear(): void {
    setTimeout(() => this.shown = true, 0);
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#4D000000')
        .opacity(this.shown ? 1 : 0)
        .animation({ duration: 250 })
      Column() {
        this.content()
      }
      .width('100%')
      .height(`calc(100% - ${appState.topInset + 12}vp)`)
      .backgroundColor($r('app.color.backgroundColor'))
      .borderRadius({ topLeft: 24, topRight: 24 })
      .clip(true)
      .translate({ y: this.shown ? 0 : 2000 })
      .animation({ duration: 300, curve: Curve.FastOutSlowIn })
    }
    .width('100%')
    .height('100%')
  }
}
