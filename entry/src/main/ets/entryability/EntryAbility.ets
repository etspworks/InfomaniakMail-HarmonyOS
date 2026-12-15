import { ReviewManager } from '../common/ReviewManager';
import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window, display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Res } from '../common/Res';
import { Prefs } from '../common/Prefs';
import { settings } from '../common/Settings';
import { Db } from '../data/Db';
import { appState } from '../state/AppState';
import { appLock } from '../common/AppLock';
import { contactStore } from '../data/ContactStore';
import { VersionChecker } from '../common/VersionChecker';
import { RootController } from '../state/RootController';
import { mainState } from '../state/MainState';
import { mailboxStore } from '../data/MailboxStore';
import { TokenStore } from '../api/TokenStore';
import { Badge, sendDisconnectedNotification } from '../common/Badge';
import { scheduleBackgroundRefresh } from '../workability/RefreshWorkAbility';
import { accountManager } from '../data/AccountManager';
import { systemShare } from '@kit.ShareKit';
import { ComposeIntent } from '../views/thread/ActionRunner';
import { PushNotifications } from '../common/PushNotifications';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Res.ctx = this.context;
    appState.ctx = this.context;
    Prefs.init(this.context);
    settings.load();
    settings.applyTheme(this.context);
    appLock.onLaunch();
    appState.darkMode = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    // AccountManager.didFailRefreshToken: the account is removed and the user told so.
    accountManager.onDisconnected = (userId: number) => {
      accountManager.removeTokenAndAccountFor(userId);
      const next = accountManager.accounts()[0];
      if (next) {
        accountManager.switchAccount(next.user_id);
      }
      RootController.transitionToMainViewIfPossible();
      sendDisconnectedNotification(this.inForeground, Res.s('core_errorLoginTitle'),
        Res.s('core_youHaveBeenDisconnectedLabel'), (m: string) => appState.showSnack(m, '', undefined, 7000));
    };
    // AppDelegate: registerForRemoteNotifications at each launch
    PushNotifications.register(this);
    this.handleWant(want);
  }

  private inForeground: boolean = false;

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.handleWant(want);
  }

  /** SplitView.onOpenURL: a mailto: link (skill ohos.want.action.sendToData / scheme mailto) opens a new message. */
  private handleWant(want: Want): void {
    const uri = want?.uri ?? '';
    if (uri.toLowerCase().startsWith('mailto:')) {
      appState.pendingMailto = uri;
    }
    if (want?.action === 'ohos.want.action.sendData') {
      this.handleShare(want);
    }
    // NotificationCenterDelegate.handleMailAction (default action): a tapped new-mail notification
    const mailboxId = want?.parameters?.['mailboxId'];
    const userId = want?.parameters?.['userId'];
    if (typeof mailboxId === 'number' && typeof userId === 'number') {
      const uid = want?.parameters?.['messageUid'];
      appState.pendingNotification = `${userId}|${mailboxId}|${typeof uid === 'string' ? uid : ''}`;
    }
    const shortcut = want?.parameters?.['shortcut'];
    if (typeof shortcut === 'string' && shortcut.length > 0) {
      appState.pendingShortcut = shortcut as string;
    }
  }

  /**
   * MailShareExtension (ComposeMessageWrapperView): text and links go into the body as html (TxtToTextAttachment /
   * WeblocToTextAttachment / SafariKeyValueToTextAttachment), everything else is attached.
   */
  private handleShare(want: Want): void {
    systemShare.getSharedData(want).then((data: systemShare.SharedData) => {
      const intent = new ComposeIntent();
      let html = '';
      data.getRecords().forEach((r: systemShare.SharedRecord) => {
        const utd = r.utd ?? '';
        if (r.uri && r.uri.length > 0) {
          intent.attachments.push(r.uri);
        } else if (utd === 'general.hyperlink' || utd.indexOf('url') >= 0) {
          const url = (r.content ?? '').trim();
          if (url.length > 0) {
            html += `<div><a href="${url}">${url}</a></div>`;
          }
          if (intent.sharedTitle.length === 0 && r.title) {
            intent.sharedTitle = r.title;
          }
        } else if (r.content && r.content.length > 0) {
          html += `<div>${r.content}</div>`;
        }
      });
      intent.sharedHtml = html;
      appState.pendingShare = intent;
    }).catch((e: BusinessError) => {
      hilog.error(0x0000, 'App', 'getSharedData failed %{public}s', JSON.stringify(e));
    });
  }

  onForeground(): void {
    this.inForeground = true;
    appState.inForeground = true;
    appLock.onForeground();
    contactStore.refreshIfNeeded(); // CacheManager.refreshCacheData
    if (appState.root !== 'onboarding' && appState.root !== 'preloading') {
      ReviewManager.decreaseActionUntilReview();
    }
    if (appState.root === 'main' && mailboxStore.mailbox) {
      // SplitView.willEnterForeground fetchFolders + featureFlags; ThreadListView.willEnterForeground
      // updateFetchingTask (the shown folder's threads).
      mailboxStore.refreshAllFolders().catch(() => {
      });
      mailboxStore.refreshFeatures().catch(() => {
      });
      mainState.refreshToken++;
    }
    this.checkAppVersion();
  }

  /** UserAccountScene.checkAppVersion */
  private checkAppVersion(): void {
    VersionChecker.checkAppVersionStatus().then((status) => {
      if (status === 'updateIsRequired') {
        appState.root = 'updateRequired';
      } else if (status === 'canBeUpdated') {
        if (appState.root === 'main') {
          mainState.updateAvailableOpen = true;
        }
      } else if (appState.root === 'updateRequired') {
        RootController.transitionToMainViewIfPossible();
      }
    }).catch((e: Error) => {
      hilog.error(0x0000, 'App', 'Error while checking version status: %{public}s', e?.message);
    });
  }

  onBackground(): void {
    this.inForeground = false;
    appState.inForeground = false;
    appLock.onBackground();
    Badge.update();
    // UserAccountScene.didEnterBackground: refreshAppBackgroundTask.scheduleForBackgroundLaunchIfNeeded
    if (TokenStore.all().length > 0) {
      scheduleBackgroundRefresh(this.context.abilityInfo.bundleName);
    }
  }

  onConfigurationUpdate(config: import('@kit.AbilityKit').Configuration): void {
    appState.darkMode = config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }

  async onWindowStageCreate(windowStage: window.WindowStage): Promise<void> {
    await Db.init(this.context);
    const win = windowStage.getMainWindowSync();
    win.setWindowLayoutFullScreen(true);
    const top = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
    const bottom = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
    const density = display.getDefaultDisplaySync().densityPixels;
    appState.topInset = top.topRect.height / density;
    appState.bottomInset = bottom.bottomRect.height / density;
    appState.windowWidth = win.getWindowProperties().windowRect.width / density;
    win.on('windowSizeChange', (size: window.Size) => {
      appState.windowWidth = size.width / density;
    });
    win.on('avoidAreaChange', (d) => {
      if (d.type === window.AvoidAreaType.TYPE_SYSTEM) {
        appState.topInset = d.area.topRect.height / density;
      } else if (d.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
        appState.bottomInset = d.area.bottomRect.height / density;
      }
    });
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(0x0000, 'App', 'loadContent failed, code: %{public}d', err.code);
        return;
      }
      appState.ui = win.getUIContext();
    });
  }
}
