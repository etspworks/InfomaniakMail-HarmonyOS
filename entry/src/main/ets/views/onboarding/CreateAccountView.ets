import { webview } from '@kit.ArkWeb';
import { LengthMetrics } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { appState } from '../../state/AppState';
import { BigButton } from './OnboardingView';

/** RegistrationProcess.mail of InfomaniakCreateAccount. */
const REGISTER_URL: string = 'https://welcome.infomaniak.com/signup/ikmail?app=true';
const LANDING_HOST: string = 'ksuite.infomaniak.com';

function hostOf(url: string): string {
  const m = /^[a-z]+:\/\/([^/?#:]+)/i.exec(url);
  return m ? m[1] : '';
}

/** RegisterView of InfomaniakCreateAccount: the sign-up page; the landing page means the account was created. */
@ComponentV2
export struct RegisterView {
  @Event onCompleted: () => void = () => {};
  @Event onClose: () => void = () => {};
  @Local isLoading: boolean = true;
  private controller: webview.WebviewController = new webview.WebviewController();
  private done: boolean = false;

  private decide(url: string, userLink: boolean): boolean {
    const host = hostOf(url);
    if (host.length === 0) {
      return false;
    }
    if (host === LANDING_HOST) {
      if (!this.done) {
        this.done = true;
        this.onCompleted();
      }
      return true;
    }
    if (host === 'login.infomaniak.com') {
      this.onClose();
      return true;
    }
    if (userLink) {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const want: Want = { action: 'ohos.want.action.viewData', uri: url, entities: ['entity.system.browsable'] };
      ctx.startAbility(want).catch(() => {});
      return true;
    }
    return false;
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.close'))
              .width(16)
              .height(16)
              .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textPrimaryColor')))
          }
          .width(44)
          .height(44)
          .backgroundColor($r('app.color.backgroundSecondaryColor'))
          .accessibilityText(Res.s('buttonCancel'))
          .onClick(() => {
            webview.WebCookieManager.clearAllCookiesSync();
            this.onClose();
          })
        }
        .width('100%')
        .padding({ left: Pad.medium, top: Pad.mini, bottom: Pad.mini })

        Web({ src: REGISTER_URL, controller: this.controller })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .layoutWeight(1)
          .width('100%')
          .onLoadIntercept((ev) => this.decide(ev.data.getRequestUrl(), false))
          .onOverrideUrlLoading((req: WebResourceRequest) => this.decide(req.getRequestUrl(), false))
          .onWindowNew((ev) => {
            this.decide(ev.targetUrl, true);
          })
          .multiWindowAccess(false)
          .onPageEnd(() => {
            animateTo({ duration: 250 }, () => {
              this.isLoading = false;
            });
          })
      }
      .width('100%')
      .height('100%')

      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color($r('app.color.textSecondaryColor'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.backgroundColor'))
        .opacity(0.9)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5FC')
  }
}

/** CreateAccountView of the iOS app (Switch User/CreateAccountView.swift). */
@ComponentV2
export struct CreateAccountView {
  @Param loading: boolean = false;
  @Event onClose: () => void = () => {};
  @Event onAccountCreated: () => void = () => {};
  @Local showRegister: boolean = false;

  @Builder
  registerSheet() {
    RegisterView({
      onCompleted: () => {
        this.showRegister = false;
        this.onAccountCreated();
      },
      onClose: () => {
        this.showRegister = false;
      }
    })
  }

  @Builder
  chip(text: string) {
    Text(text)
      .attributeModifier(TS.labelMedium)
      .fontColor(settings.primary())
      .textAlign(TextAlign.Center)
      .padding(Pad.mini)
      .borderRadius(100)
      .backgroundColor(settings.secondary())
      .flexGrow(1)
      .flexBasis(0)
  }

  build() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.close'))
            .width(16)
            .height(16)
            .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textPrimaryColor')))
        }
        .width(44)
        .height(44)
        .backgroundColor($r('app.color.backgroundSecondaryColor'))
        .accessibilityText(Res.s('buttonClose'))
        .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ top: Pad.medium })

      Image(settings.accentColor === 'blue' ? $r('app.media.create_account_blue') : $r('app.media.create_account_pink'))
        .objectFit(ImageFit.Contain)
        .width('100%')
        .aspectRatio(290 / 276)
        .flexShrink(1)
        .margin({ top: Pad.large, bottom: Pad.giant })

      Text(Res.s('newAccountTitle'))
        .attributeModifier(TS.header1)
        .textAlign(TextAlign.Center)
        .margin({ bottom: Pad.large })

      Flex({ alignItems: ItemAlign.Stretch, space: { main: LengthMetrics.vp(Pad.mini) } }) {
        this.chip(Res.s('newAccountStorageMail'))
        this.chip(Res.s('newAccountStorageDrive'))
      }
      .width('100%')
      .margin({ bottom: Pad.large })

      Text(Res.s('newAccountDescription'))
        .attributeModifier(TS.bodySmallSecondary)
        .textAlign(TextAlign.Center)
        .margin({ bottom: Pad.large })

      Blank()

      BigButton({
        title: Res.s('buttonStart'), loading: this.loading, action: () => {
          this.showRegister = true;
        }
      })
        .margin({ bottom: Pad.medium + appState.bottomInset })
    }
    .width('100%')
    .height('100%')
    .padding({ left: Pad.large, right: Pad.large })
    .backgroundColor($r('app.color.backgroundColor'))
    .bindSheet(this.showRegister, this.registerSheet(), {
      height: SheetSize.LARGE,
      dragBar: false,
      showClose: false,
      enableOutsideInteractive: false,
      onWillDismiss: () => {},
      onDisappear: () => {
        this.showRegister = false;
      }
    })
  }
}
