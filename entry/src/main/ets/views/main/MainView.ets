import { hilog } from '@kit.PerformanceAnalysisKit';
import { Thread } from '../../api/Models';
import { TokenStore } from '../../api/TokenStore';
import { RootController } from '../../state/RootController';
import { ComposeIntent } from '../thread/ActionRunner';
import { openSharedCompose } from '../compose/SelectComposeMailbox';
import { openStorePage } from '../UpdateRequiredView';
import { DiscoveryView } from '../components/DiscoveryView';
import { settings } from '../../common/Settings';
import { mailboxStore } from '../../data/MailboxStore';
import { contactStore } from '../../data/ContactStore';
import { AppState, appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { MenuDrawer } from './MenuDrawer';
import { LottieView } from '../components/LottieView';
import { ThreadListView } from './ThreadListView';
import { Routes } from './Routes';
import { UpSalePanel } from '../upsale/UpSalePanel';
import { AccountPanel } from '../account/AccountPanel';
import { ContactCardView } from '../account/ContactCardView';
import { RestoreEmailsView } from '../menu/HelpView';
import { OnboardingScreen } from '../onboarding/Onboarding';
import { accountManager } from '../../data/AccountManager';
import { Res } from '../../common/Res';
import { SchedulePanel } from '../schedule/SchedulePanel';

const DRAWER_MAX = 352;
const DRAWER_TRAILING = 64;

/** SplitView / main navigation of the iOS app (compact layout with the navigation drawer). */
@ComponentV2
export struct MainView {
  /** Observed so the @Monitor handlers see the pending notification, share, shortcut and mailto. */
  @Local app: AppState = appState;
  @Param generation: number = 0;
  @Local dragOffset: number = 0;

  aboutToAppear(): void {
    this.resetFolder();
    this.refreshFolders();
    contactStore.refreshIfNeeded();
    this.openPendingMailto();
    this.openPendingShortcut();
    this.openPendingShare();
    this.openPendingNotification();
  }

  /** NotificationCenterDelegate / MessageActionHandler.handleNotification(.tap) */
  @Monitor('app.pendingNotification')
  openPendingNotification(): void {
    const p = appState.pendingNotification;
    if (!p || !mailboxStore.mailbox) {
      return;
    }
    const parts = p.split('|');
    const userId = Number(parts[0]);
    const mailboxId = Number(parts[1]);
    const uid = parts[2] ?? '';
    const mailbox = accountManager.mailbox(mailboxId, userId);
    if (!mailbox || !TokenStore.tokenFor(userId)) {
      appState.pendingNotification = '';
      return;
    }
    // switchAccountIfNeeded: the main view is rebuilt for the other mailbox and handles the tap again.
    if (mailboxStore.mailbox.mailbox_id !== mailboxId || mailboxStore.mailbox.userId !== userId) {
      accountManager.switchMailbox(mailbox);
      RootController.transitionToMainViewIfPossible();
      return;
    }
    appState.pendingNotification = '';
    if (uid.length === 0) {
      return; // handleTapOnIncompleteNotification
    }
    const inbox = mailboxStore.folderWithRole('INBOX');
    if (!inbox) {
      return;
    }
    const find = (): Thread | undefined => mailboxStore.cachedThreads(inbox.id)
      .find((t) => t.messages.some((m) => m.uid === uid));
    const open = (t: Thread | undefined): void => {
      if (t) {
        mainState.drawerOpen = false;
        mainState.openThread(t);
      } else {
        appState.showSnack(Res.s('errorMessageNotFound'));
      }
    };
    const cached = find();
    if (cached) {
      open(cached);
      return;
    }
    mailboxStore.fetchThreads(inbox, 0, 'all').then((r) => {
      mailboxStore.storeThreads(inbox.id, r.threads ?? [], true);
      open(find());
    }).catch(() => open(undefined));
  }

  /** MailShareExtension: a new message holding what another app shared. */
  @Monitor('app.pendingShare')
  openPendingShare(): void {
    const share = appState.pendingShare;
    if (share && mailboxStore.mailbox) {
      appState.pendingShare = undefined;
      setTimeout(() => openSharedCompose(share as ComposeIntent), 300);
    }
  }

  /** SplitView.handleShortcutItem */
  @Monitor('app.pendingShortcut')
  openPendingShortcut(): void {
    const s = appState.pendingShortcut;
    if (!s || !mailboxStore.mailbox) {
      return;
    }
    appState.pendingShortcut = '';
    setTimeout(() => {
      if (s === 'newMessage') {
        mainState.push('compose');
      } else if (s === 'search') {
        mainState.push('search', mainState.folderId);
      } else if (s === 'support') {
        appState.openLink('https://www.infomaniak.com/chatbot');
      } else if (s === 'contactCard') {
        mainState.contactCardOpen = true;
      }
    }, 300);
  }

  @Builder
  contactCardSheet() {
    ContactCardView({
      user: accountManager.user(accountManager.currentUserId),
      onClose: () => mainState.contactCardOpen = false
    })
  }

  @Monitor('app.pendingMailto')
  openPendingMailto(): void {
    const url = appState.pendingMailto;
    if (url && mailboxStore.mailbox) {
      appState.pendingMailto = '';
      setTimeout(() => mainState.push('compose', url), 300);
    }
  }

  async refreshFolders(): Promise<void> {
    try {
      await mailboxStore.refreshAllFolders();
    } catch (e) {
    }
    mailboxStore.refreshCountedFolders();
  }

  @Monitor('generation')
  onGeneration(): void {
    mainState.accountOpen = false;
    mainState.addAccountOpen = false;
    mainState.stack.clear(false);
    this.resetFolder();
    this.refreshFolders();
  }

  resetFolder(): void {
    const inbox = mailboxStore.folderWithRole('INBOX');
    if (!mainState.folderId || !mailboxStore.folder(mainState.folderId)) {
      mainState.folderId = inbox?.id ?? '';
    } else if (inbox) {
      mainState.folderId = inbox.id;
    }
  }

  get drawerWidth(): number {
    return Math.min(DRAWER_MAX, appState.windowWidth - DRAWER_TRAILING);
  }

  close(): void {
    this.getUIContext().animateTo({ duration: 250, curve: Curve.EaseOut }, () => {
      mainState.drawerOpen = false;
      this.dragOffset = 0;
    });
  }

  @Builder
  routes(name: string, param: Object) {
    Routes({ name: name, param: param })
  }

  @Builder
  upgradeSheet() {
    Scroll() {
      UpSalePanel({ kind: mainState.upgradePanel, onClose: () => mainState.upgradeOpen = false })
    }
    .width('100%')
    .scrollBar(BarState.Off)
  }

  @Builder
  accountSheet() {
    AccountPanel({
      onClose: () => mainState.accountOpen = false,
      onAddAccount: () => {
        mainState.accountOpen = false;
        setTimeout(() => mainState.addAccountOpen = true, 300);
      }
    })
  }

  @Builder
  restoreSheet() {
    RestoreEmailsView({ onClose: () => mainState.restoreOpen = false })
  }

  @Builder
  scheduleSheet() {
    SchedulePanel({
      request: mainState.scheduleRequest,
      onClose: () => {
        mainState.scheduleOpen = false;
      }
    })
  }

  /** UpdateVersionView (VersionChecker) */
  @Builder
  updateAvailableSheet() {
    DiscoveryView({
      image: $r('app.media.document_stars_rocket'),
      title: Res.s('vc_updateAvailableTitle'),
      description: Res.s('vc_updateAvailableDescription'),
      primaryLabel: Res.s('vc_updateRequiredButton'),
      onPrimary: () => {
        mainState.updateAvailableOpen = false;
        openStorePage();
      },
      onLater: () => mainState.updateAvailableOpen = false
    })
  }

  @Builder
  addAccountCover() {
    OnboardingScreen({ single: true, onDismiss: () => mainState.addAccountOpen = false })
  }

  /** The page on top of the navigation stack ('' = the thread list). */
  private topPage(): string {
    const names = mainState.stack.getAllPathName();
    return names.length > 0 ? names[names.length - 1] : '';
  }

  /** Hardware keyboard: ShortcutModifier (thread list) + CustomCommands/MessageCommands (Ctrl stands for Cmd). */
  private onShortcut(id: string): void {
    const top = this.topPage();
    if (top === 'compose' || appState.root !== 'main') {
      return;
    }
    switch (id) {
      case 'newMessage':
        mainState.push('compose');
        return;
      case 'refresh':
        mainState.refreshToken++;
        return;
      case 'settings':
        if (top !== 'settings') {
          mainState.push('settings');
        }
        return;
      default:
        if (top === 'thread') {
          mainState.threadShortcut?.(id);
        }
    }
  }

  @Builder
  shortcutButton(id: string, key: string, mods: ModifierKey[]) {
    Button()
      .width(1)
      .height(1)
      .opacity(0)
      .hitTestBehavior(HitTestMode.None)
      .focusable(false)
      .accessibilityLevel('no')
      .keyboardShortcut(key, mods, () => this.onShortcut(id))
  }

  @Builder
  shortcutLayer() {
    Column() {
      this.shortcutButton('newMessage', 'n', [ModifierKey.CTRL])
      this.shortcutButton('refresh', 'n', [ModifierKey.SHIFT, ModifierKey.CTRL])
      this.shortcutButton('reply', 'r', [ModifierKey.CTRL])
      this.shortcutButton('replyAll', 'r', [ModifierKey.SHIFT, ModifierKey.CTRL])
      this.shortcutButton('forward', 'f', [ModifierKey.SHIFT, ModifierKey.CTRL])
      this.shortcutButton('print', 'p', [ModifierKey.CTRL])
      this.shortcutButton('settings', ',', [ModifierKey.CTRL])
    }
    .width(1)
    .height(7)
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack() {
      this.shortcutLayer()
      Navigation(mainState.stack) {
        Stack({ alignContent: Alignment.TopStart }) {
          Column() {
            ThreadListView({ folderId: mainState.folderId })
          }
          .width('100%')
          .height('100%')
          // SplitView: accessibilityHidden(navigationDrawerState.isOpen)
          .accessibilityLevel(mainState.drawerOpen ? 'no-hide-descendants' : 'auto')
          .bindSheet(mainState.restoreOpen, this.restoreSheet(), {
            onDisappear: () => mainState.restoreOpen = false,
            detents: [SheetSize.FIT_CONTENT],
            showClose: false,
            dragBar: true,
            backgroundColor: $r('app.color.backgroundSecondaryColor')
          })

          // NavigationDrawer
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(Color.Black)
            .opacity(mainState.drawerOpen ? 0.5 * (1 + Math.min(0, this.dragOffset) / this.drawerWidth) : 0)
            .hitTestBehavior(mainState.drawerOpen ? HitTestMode.Default : HitTestMode.None)
            .onClick(() => this.close())
            .accessibilityLevel('no')
            .animation({ duration: 250 })
            .bindSheet(mainState.contactCardOpen, this.contactCardSheet(), {
              height: SheetSize.LARGE,
              dragBar: false,
              showClose: false,
              onDisappear: () => mainState.contactCardOpen = false
            })
          Column() {
            MenuDrawer({ onClose: () => this.close() })
          }
          .width(this.drawerWidth)
          .height('100%')
          .accessibilityLevel(mainState.drawerOpen ? 'auto' : 'no-hide-descendants')
          .translate({ x: mainState.drawerOpen ? Math.min(0, this.dragOffset) : -this.drawerWidth - 20 })
          .bindContentCover(mainState.addAccountOpen, this.addAccountCover(), {
            modalTransition: ModalTransition.DEFAULT,
            onDisappear: () => mainState.addAccountOpen = false
          })
          .animation({ duration: 250, curve: Curve.EaseOut })
          .gesture(PanGesture({ direction: PanDirection.Horizontal })
            .onActionUpdate((e: GestureEvent) => {
              this.dragOffset = e.offsetX;
            })
            .onActionEnd((e: GestureEvent) => {
              if (e.offsetX < -this.drawerWidth / 2 || e.velocityX < -800) {
                this.close();
              } else {
                this.dragOffset = 0;
              }
            }))
        }
        .width('100%')
        .height('100%')
        .bindSheet(mainState.accountOpen, this.accountSheet(), {
          onDisappear: () => mainState.accountOpen = false,
          detents: [SheetSize.FIT_CONTENT],
          showClose: false,
          dragBar: true,
          backgroundColor: $r('app.color.backgroundSecondaryColor')
        })
      }
      .mode(NavigationMode.Stack)
      .hideTitleBar(true)
      .hideToolBar(true)
      .navDestination(this.routes)
      .onNavigationModeChange(() => {
      })
      .bindSheet(mainState.upgradeOpen, this.upgradeSheet(), {
        onDisappear: () => mainState.upgradeOpen = false,
        detents: [SheetSize.FIT_CONTENT],
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.backgroundSecondaryColor')
      })
      Column()
        .width(0)
        .height(0)
        .bindSheet(mainState.updateAvailableOpen, this.updateAvailableSheet(), {
          detents: [SheetSize.FIT_CONTENT],
          showClose: false,
          dragBar: true,
          backgroundColor: $r('app.color.backgroundColor'),
          onDisappear: () => mainState.updateAvailableOpen = false
        })
      if (mainState.easterEgg.length > 0) {
        // EasterEggViewModifier: full width, aspect fit, 96 above the bottom, plays once, no touches.
        Column() {
          LottieView({
            file: mainState.easterEgg, playing: true, once: true,
            onFinished: () => mainState.easterEgg = ''
          })
            .width('100%')
            .aspectRatio(mainState.easterEgg === 'easter_egg_xmas' ? 2 : 1)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .padding({ bottom: 96 })
        .hitTestBehavior(HitTestMode.Transparent)
        .accessibilityLevel('no-hide-descendants')
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet(mainState.scheduleOpen, this.scheduleSheet(), {
      onDisappear: () => {
        mainState.scheduleOpen = false;
      },
      onWillDismiss: (a: DismissSheetAction) => {
        a.dismiss();
        mainState.scheduleRequest.onDismiss();
      },
      detents: [SheetSize.FIT_CONTENT],
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.backgroundSecondaryColor')
    })
  }
}
