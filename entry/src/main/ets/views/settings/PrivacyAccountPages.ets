import { webview } from '@kit.ArkWeb';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { accountManager } from '../../data/AccountManager';
import { RootController } from '../../state/RootController';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { SettingsHeader } from './SettingsCells';

const GITHUB_REPOSITORY = 'https://github.com/etspworks/InfomaniakMail-HarmonyOS';
const DELETE_ACCOUNT_URL = 'https://manager.infomaniak.com/v3/ng/profile/user/dashboard?open-terminate-account-modal';
const LOGIN_HOST = 'login.infomaniak.com';
/** The manager's security-check page puts a form row wider than its box in an overflow: hidden container, and
 * autofocuses the phone input; the WebView then scrolls that container sideways to show the input and the page
 * looks cut on the left. iOS doesn't autofocus there. Keep clipped containers unscrolled. */
const NO_CLIPPED_SCROLL = `document.addEventListener('scroll', (ev) => { const e = ev.target;
  if (e instanceof Element && e.scrollLeft && getComputedStyle(e).overflowX === 'hidden') { e.scrollLeft = 0; } }, true)`;

/** PrivacyManagementView (plain list style): illustration, description, source code link. The port sends no
 * Matomo or Sentry data, so the iOS tracker rows are left out. */
@ComponentV2
export struct DataManagementPage {
  @Event onBack: () => void = () => {
  };

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('pm_trackingManagementTitle'), onBack: () => this.onBack() })
        Scroll() {
          Column() {
            Image(settings.accentColor === 'blue' ? $r('app.media.document_signature_pencil_bulb_blue') :
              $r('app.media.document_signature_pencil_bulb_pink'))
              .width(160)
              .height(120)
              .objectFit(ImageFit.Contain)
              .margin(Pad.medium)
              .alignSelf(ItemAlign.Center)
              .accessibilityLevel('no')
            Text(Res.s('pm_trackingManagementDescription'))
              .attributeModifier(TS.body)
              .width('100%')
            Text(Res.s('pm_applicationSourceCode'))
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor(settings.primary())
              .padding({ top: Pad.medium, bottom: Pad.medium })
              .onClick(() => appState.openLink(GITHUB_REPOSITORY))
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: Pad.medium, right: Pad.medium })
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

/** DeleteAccountViewController: the manager's terminate-account page, logged in with the user's token. */
@ComponentV2
struct DeleteAccountWeb {
  @Param token: string = '';
  @Event onClose: () => void = () => {
  };
  @Event onDeleted: () => void = () => {
  };
  @Event onFailed: () => void = () => {
  };
  @Local progress: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();
  private done: boolean = false;
  private started: boolean = false;

  finish(deleted: boolean): void {
    if (this.done) {
      return;
    }
    this.done = true;
    if (deleted) {
      this.onDeleted();
    } else {
      this.onFailed();
    }
  }

  build() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(22)
            .fontColor([$r('app.color.textPrimaryColor')])
        }
        .width(44)
        .height(44)
        .backgroundColor($r('app.color.backgroundColor'))
        .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
        .accessibilityText(Res.s('core_buttonClose'))
        .onClick(() => this.onClose())
      }
      .width('100%')
      .height(64)
      .padding({ left: Pad.medium })
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .color(settings.primary())
        .width('100%')
        .height(2)
        .visibility(this.progress > 0 && this.progress < 100 ? Visibility.Visible : Visibility.Hidden)
      Web({ src: 'about:blank', controller: this.controller })
        .layoutWeight(1)
        .width('100%')
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .onPageEnd(() => {
          if (this.started) {
            this.controller.runJavaScript(NO_CLIPPED_SCROLL).catch(() => {
            });
            return;
          }
          this.started = true;
          try {
            this.controller.loadUrl(`https://manager.infomaniak.com/v3/mobile_login/?url=${DELETE_ACCOUNT_URL}`,
              [{ headerKey: 'Authorization', headerValue: `Bearer ${this.token}` }]);
          } catch (e) {
            hilog.warn(0x0000, 'DeleteAccount', 'load failed %{public}s', JSON.stringify(e));
            this.finish(false);
          }
        })
        .onProgressChange((ev) => this.progress = ev?.newProgress ?? 0)
        .onLoadIntercept((ev) => {
          const url = ev.data.getRequestUrl();
          if (!this.started || url.startsWith('about:blank')) {
            return false;
          }
          let host = '';
          const m = url.match(/^https?:\/\/([^/:?#]+)/);
          if (m) {
            host = m[1];
          }
          if (host === LOGIN_HOST) {
            // The manager sends the user to the login page once the account is gone.
            this.finish(true);
            return true;
          }
          if (url.includes('infomaniak.com')) {
            return false;
          }
          this.finish(false);
          return true;
        })
        .onHttpErrorReceive((ev) => {
          if (ev?.request.isMainFrame()) {
            this.finish(false);
          }
        })
        .onErrorReceive((ev) => {
          if (ev?.request.isMainFrame()) {
            this.finish(false);
          }
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }
}

/** SettingsAccountManagementView. */
@ComponentV2
export struct AccountManagementPage {
  @Event onBack: () => void = () => {
  };
  @Local showDelete: boolean = false;

  @Builder
  deleteSheet() {
    DeleteAccountWeb({
      token: accountManager.currentAccount()?.access_token ?? '',
      onClose: () => this.showDelete = false,
      onDeleted: () => {
        this.showDelete = false;
        this.didCompleteDeleteAccount();
      },
      onFailed: () => {
        this.showDelete = false;
        appState.showSnack('Failed to delete account');
      }
    })
  }

  /** SettingsAccountManagementViewDelegate.didCompleteDeleteAccount */
  didCompleteDeleteAccount(): void {
    const account = accountManager.currentAccount();
    if (!account) {
      return;
    }
    accountManager.removeTokenAndAccountFor(account.user_id);
    const next = accountManager.currentAccount();
    if (next) {
      accountManager.currentUserId = next.user_id;
    }
    mainState.stack.clear(false);
    RootController.transitionToMainViewIfPossible();
    appState.showSnack(Res.s('snackBarAccountDeleted'));
  }

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('settingsAccountManagementTitle'), onBack: () => this.onBack() })
        Scroll() {
          Column() {
            Column({ space: Pad.medium }) {
              Column({ space: Pad.micro }) {
                Text(Res.s('usernameTitle'))
                  .attributeModifier(TS.header2)
                  .maxLines(1)
                Text(accountManager.user(accountManager.currentUserId)?.display_name ?? '')
                  .attributeModifier(TS.bodySecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              Column({ space: Pad.micro }) {
                Text(Res.s('attachMailboxInputHint'))
                  .attributeModifier(TS.header2)
                  .maxLines(1)
                Text(accountManager.user(accountManager.currentUserId)?.email ?? '')
                  .attributeModifier(TS.bodySecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(Pad.medium)
            Divider()
              .color($r('app.color.elementsColor'))
              .margin({ left: Pad.medium, right: Pad.medium })
            // ActionButtonLabel(action: .deleteAccount)
            Row({ space: Pad.medium }) {
              Image($r('app.media.bin'))
                .width(24)
                .height(24)
                .attributeModifier(iconTint($r('app.media.bin'), $r('app.color.redColor')))
              Text(Res.s('buttonAccountDelete'))
                .attributeModifier(TS.bodyError)
                .layoutWeight(1)
            }
            .width('100%')
            .padding(Pad.medium)
            .onClick(() => this.showDelete = true)
            // InformationBlockView
            Row({ space: Pad.small }) {
              Image($r('app.media.warning_fill'))
                .width(16)
                .height(16)
                .margin({ top: 3 })
                .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
              Text(Res.s('deleteAccountWarning'))
                .attributeModifier(TS.body)
                .layoutWeight(1)
            }
            .alignItems(VerticalAlign.Top)
            .width('100%')
            .padding(Pad.medium)
            .borderRadius(8)
            .backgroundColor($r('app.color.textFieldColor'))
            .margin(Pad.medium)
            .width(`calc(100% - ${Pad.medium * 2}vp)`)
          }
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
      .bindSheet(this.showDelete, this.deleteSheet(), {
        height: SheetSize.LARGE,
        dragBar: false,
        showClose: false,
        backgroundColor: $r('app.color.backgroundColor'),
        onDisappear: () => this.showDelete = false
      })
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}
