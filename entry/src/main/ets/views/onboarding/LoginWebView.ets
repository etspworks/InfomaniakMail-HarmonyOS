import { webview } from '@kit.ArkWeb';
import { Auth, REDIRECT_URI } from '../../api/Auth';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { iconTint } from '../../common/Tint';
import { appState } from '../../state/AppState';

/**
 * ASWebAuthenticationSession equivalent: the Infomaniak login page in a web view (ephemeral session),
 * returning the authorization code from the redirect.
 */
@ComponentV2
export struct LoginWebView {
  @Param keepSession: boolean = false;
  @Event onCode: (code: string) => void = () => {};
  @Event onCancel: () => void = () => {};
  @Event onError: () => void = () => {};
  @Local host: string = 'login.infomaniak.com';
  @Local progress: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();
  private url: string = '';
  private done: boolean = false;

  aboutToAppear(): void {
    if (!this.keepSession) {
      webview.WebCookieManager.clearAllCookiesSync();
      // Incognito web views share one cookie store across sessions: without this, Add account reuses the signed-in session.
      webview.WebCookieManager.clearAllCookiesSync(true);
    }
    this.url = Auth.authorizeUrl();
  }

  private handle(url: string): boolean {
    if (this.done || !url.startsWith(REDIRECT_URI)) {
      return false;
    }
    this.done = true;
    const m = /[?&]code=([^&]+)/.exec(url);
    if (m) {
      this.onCode(decodeURIComponent(m[1]));
    } else {
      this.onError();
    }
    return true;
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
        .margin({ left: 16, right: 16 })
        .backgroundColor($r('app.color.backgroundSecondaryColor'))
        .accessibilityText(Res.s('buttonCancel'))
        .onClick(() => this.onCancel())
        Text(this.host)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.textPrimaryColor'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
        Blank()
          .width(76)
      }
      .width('100%')
      .height(52)
      .margin({ top: appState.topInset })

      if (this.progress < 100) {
        Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
          .width('100%')
          .height(2)
          .color(settings.primary())
      }

      Web({ src: this.url, controller: this.controller, incognitoMode: !this.keepSession })
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .layoutWeight(1)
        .width('100%')
        .onLoadIntercept((ev) => this.handle(ev.data.getRequestUrl()))
        .onOverrideUrlLoading((req: WebResourceRequest) => this.handle(req.getRequestUrl()))
        .onPageBegin((ev) => {
          const m = /^https?:\/\/([^/]+)/.exec(ev.url);
          if (m) {
            this.host = m[1];
          }
        })
        .onProgressChange((ev) => {
          this.progress = ev.newProgress;
        })
        .onErrorReceive((ev) => {
          const u = ev.request.getRequestUrl();
          if (u.startsWith(REDIRECT_URI)) {
            this.handle(u);
          }
        })
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: appState.bottomInset })
    .backgroundColor($r('app.color.backgroundColor'))
  }
}
