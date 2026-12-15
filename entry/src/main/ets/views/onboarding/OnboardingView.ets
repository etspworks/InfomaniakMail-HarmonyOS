import { ColorMetrics, SegmentButtonV2Items, TabSegmentButtonV2 } from '@kit.ArkUI';
import { iconTint } from '../../common/Tint';
import { settings } from '../../common/Settings';
import { Res } from '../../common/Res';
import { TS, Pad } from '../../common/Styles';
import { appState } from '../../state/AppState';
import { LottieView } from '../components/LottieView';

export class SlideInfo {
  background: Resource;
  illustration: Resource | undefined;
  animation: string;
  loopStart: number;
  loopEnd: number;
  title: string;
  description: string;

  constructor(background: Resource, illustration: Resource | undefined, animation: string, loopStart: number,
    loopEnd: number, title: string, description: string) {
    this.background = background;
    this.illustration = illustration;
    this.animation = animation;
    this.loopStart = loopStart;
    this.loopEnd = loopEnd;
    this.title = title;
    this.description = description;
  }
}

/** WaveView: the Infomaniak onboarding carousel (80% slides, 20% bottom buttons). */
@ComponentV2
export struct WaveView {
  @Param slides: SlideInfo[] = [];
  @Param selected: number = 0;
  @Param scrollEnabled: boolean = true;
  @Param pageIndicatorHidden: boolean = false;
  @Param themePickerOnFirst: boolean = false;
  /** OnboardingConfiguration.dismissHandler: an X button top left. */
  @Param dismissible: boolean = false;
  @Event onDismiss: () => void = () => {};
  @Event onSelected: (i: number) => void = () => {};
  @BuilderParam bottom: () => void;
  private swiper: SwiperController = new SwiperController();

  @Monitor('selected')
  onSel(): void {
    this.swiper.changeIndex(this.selected, true);
  }

  @Builder
  slide(s: SlideInfo, index: number) {
    Stack({ alignContent: Alignment.Top }) {
      Image(s.background)
        .width('100%')
        .objectFit(ImageFit.Fill)
        .aspectRatio(1206 / 1197)
        .attributeModifier(
          iconTint(s.background, appState.darkMode ? $r('app.color.backgroundSecondaryColor') : settings.secondary())
        )
      Column() {
        Stack() {
          if (s.animation.length > 0) {
            LottieView({
              file: s.animation, loopStart: s.loopStart, loopEnd: s.loopEnd, playing: this.selected === index,
              colorKey: `${settings.accentColor}${appState.darkMode}`
            })
              .width('100%')
              .height('100%')
          } else if (s.illustration) {
            Image(s.illustration)
              .objectFit(ImageFit.Contain)
              .width('100%')
              .height('100%')
          }
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 24, right: 24, top: 128 + appState.topInset, bottom: 24 })

        Column({ space: index === 0 && this.themePickerOnFirst ? 0 : Pad.large }) {
          Text(s.title)
            .attributeModifier(TS.header2)
            .textAlign(TextAlign.Center)
          if (index === 0 && this.themePickerOnFirst) {
            ThemePicker()
              .margin({ top: Pad.huge })
          } else {
            Text(s.description)
              .attributeModifier(TS.bodySecondary)
              .textAlign(TextAlign.Center)
          }
        }
        .width('100%')
        .height(200)
        .justifyContent(FlexAlign.Center)
        .padding({ left: 12, right: 12 })
        .margin({ bottom: 48 })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Top }) {
        Swiper(this.swiper) {
          ForEach(this.slides, (s: SlideInfo, i: number) => {
            this.slide(s, i)
          }, (s: SlideInfo, i: number) => `${i}`)
        }
        .index(this.selected)
        .loop(false)
        .indicator(this.pageIndicatorHidden ? false : new DotIndicator()
          .itemWidth(8).itemHeight(8).selectedItemWidth(8).selectedItemHeight(8)
          .color($r('app.color.elementsColor')).selectedColor(settings.primary()).bottom(8))
        .disableSwipe(!this.scrollEnabled)
        .onChange((i: number) => this.onSelected(i))
        .width('100%')
        .height('100%')

        Image($r('app.media.logo_text'))
          .height(50)
          .objectFit(ImageFit.Contain)
          .margin({ top: appState.topInset + 24 })
          .hitTestBehavior(HitTestMode.None)

        if (this.dismissible) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.close'))
              .width(20)
              .height(20)
              .attributeModifier(iconTint($r('app.media.close'), settings.primary()))
          }
          .width(40)
          .height(40)
          .backgroundColor(Color.Transparent)
          .position({ x: 16, y: appState.topInset + 24 })
          .accessibilityText(Res.s('buttonClose'))
          .onClick(() => this.onDismiss())
        }
      }
      .height('80%')
      .width('100%')

      Column() {
        this.bottom()
      }
      .height('20%')
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }
}

interface ThemeItem {
  text: string;
}

/** OnboardingThemePickerView: stock segmented control in the accent colours. */
@ComponentV2
export struct ThemePicker {
  private items: SegmentButtonV2Items = new SegmentButtonV2Items([
    { text: Res.s('accentColorPinkTitle') } as ThemeItem,
    { text: Res.s('accentColorBlueTitle') } as ThemeItem
  ]);

  build() {
    TabSegmentButtonV2({
      items: this.items,
      selectedIndex: settings.isPink() ? 0 : 1,
      $selectedIndex: (i: number) => settings.setAccent(i === 0 ? 'pink' : 'blue'),
      buttonBackgroundColor: ColorMetrics.resourceColor(settings.isPink() ? $r('app.color.secondaryBlueColor') :
        $r('app.color.secondaryPinkColor')),
      itemSelectedBackgroundColor: ColorMetrics.resourceColor(settings.primary()),
      itemFontColor: ColorMetrics.resourceColor(settings.isPink() ? $r('app.color.primaryBlueColor') :
        $r('app.color.primaryPinkColor')),
      itemSelectedFontColor: ColorMetrics.resourceColor(settings.onAccent())
    })
      .width(256)
  }
}

/** Large accent button (ikBorderedProminent, large). */
@ComponentV2
export struct BigButton {
  @Param title: string = '';
  @Param loading: boolean = false;
  @Param isEnabled: boolean = true;
  @Event action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      if (this.loading) {
        LoadingProgress()
          .width(24)
          .height(24)
          .color(settings.onAccent())
      } else {
        Text(this.title)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.onAccent())
      }
    }
    .width('100%')
    .height(56)
    .borderRadius(16)
    .backgroundColor(this.isEnabled ? settings.primary() : $r('app.color.elementsColor'))
    .enabled(this.isEnabled && !this.loading)
    .onClick(() => this.action())
    .accessibilityText(this.title)
  }
}
