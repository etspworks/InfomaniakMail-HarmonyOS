import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

export type RootType = 'preloading' | 'onboarding' | 'authorization' | 'noMailboxes' | 'unavailableMailboxes' |
  'updateRequired' | 'main';

/** RootViewState of the iOS app plus the global snackbar (IKSnackbar). */
@ObservedV2
export class AppState {
  @Trace root: RootType = 'preloading';
  /** Bumped each time the current mailbox/account changes so the main view rebuilds. */
  @Trace mainGeneration: number = 0;
  /** A mailto: link given by another app (SplitView.onOpenURL), opened as a new message by MainView. */
  @Trace pendingMailto: string = '';
  /** A home-screen shortcut (HomeScreenShortcut): newMessage, search, contactCard or support. */
  @Trace pendingShortcut: string = '';
  /** A tapped new-mail notification: "userId|mailboxId|messageUid" (messageUid empty for an incomplete one). */
  @Trace pendingNotification: string = '';
  /** Content shared by another app (MailShareExtension), opened as a new message by MainView. */
  @Trace pendingShare: Object | undefined = undefined;
  @Trace snackMessage: string = '';
  @Trace snackAction: string = '';
  @Trace snackVisible: boolean = false;
  @Trace darkMode: boolean = false;
  @Trace windowWidth: number = 400;
  @Trace topInset: number = 0;
  @Trace bottomInset: number = 0;
  @Trace snackAnchor: number = 0;
  /** ExtendedFAB.snackBarAware: the floating New message button's height + medium padding while it is on screen. */
  @Trace fabAnchor: number = 0;
  /** Pages pushed on the main navigation stack (the FAB is covered when > 0). */
  @Trace navDepth: number = 0;
  snackHandler: (() => void) | undefined = undefined;
  private snackTimer: number = -1;
  ctx: common.UIAbilityContext | undefined = undefined;
  /** UIApplication.applicationState == .active (set by EntryAbility onForeground/onBackground). */
  inForeground: boolean = true;
  private nextLocalId: number = 1000;
  ui: UIContext | undefined = undefined;

  openLink(url: string): void {
    this.ctx?.openLink(url).catch(() => {
    });
  }

  showSnack(message: string, action: string = '', handler?: () => void, duration: number = 4000): void {
    if (!this.inForeground) {
      // UserAlertDisplayer.presentInLocalNotification: in the background the message becomes a local notification
      // (no action), removed again after 3.5 s as it is only feedback.
      this.presentInLocalNotification(message);
      return;
    }
    this.snackMessage = message;
    this.snackAction = action;
    this.snackHandler = handler;
    this.snackVisible = true;
    if (this.snackTimer >= 0) {
      clearTimeout(this.snackTimer);
    }
    this.snackTimer = setTimeout(() => {
      this.snackVisible = false;
      this.snackTimer = -1;
    }, duration);
  }

  private presentInLocalNotification(message: string): void {
    const id = this.nextLocalId++;
    // iOS shows the body under the app name; HarmonyOS needs a title: the app name.
    let title = 'Infomaniak Mail';
    try {
      title = this.ctx?.resourceManager.getStringByNameSync('app_name') ?? title;
    } catch (e) {
    }
    const request: notificationManager.NotificationRequest = {
      id: id,
      label: 'userAlert',
      notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: { title: title, text: message }
      }
    };
    notificationManager.publish(request).then(() => {
      setTimeout(() => {
        notificationManager.cancel(id, 'userAlert').catch(() => {
        });
      }, 3500);
    }).catch((e: Error) => {
      hilog.error(0x0000, 'App', 'local notification failed %{public}s', JSON.stringify(e));
    });
  }

  hideSnack(): void {
    this.snackVisible = false;
  }
}

export const appState: AppState = new AppState();
