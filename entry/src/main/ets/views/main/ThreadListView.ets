import { curves } from '@kit.ArkUI';
import { RootController } from '../../state/RootController';
import { accountManager } from '../../data/AccountManager';
import { QuotasAlertView } from './QuotasAlertView';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { impact } from '../../common/Haptics';
import { ActionRunner, ComposeIntent } from '../thread/ActionRunner';
import { MainState } from '../../state/MainState';
import { MailboxStore } from '../../data/MailboxStore';
import { iconTint, tint } from '../../common/Tint';
import { Dialogs } from '../components/Dialogs';
import { Folder, Message, Thread } from '../../api/Models';
import { Act, lastActionMessage, MailAction, messagesInFolder } from '../../data/Actions';
import { ActionsPanelView, PanelActions } from '../thread/ActionsPanel';
import { MailError } from '../../api/Api';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { Db } from '../../data/Db';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { ThreadCell } from './ThreadCell';

export class ThreadSection {
  key: string;
  title: string;
  threads: Thread[];

  constructor(key: string, threads: Thread[]) {
    this.key = key;
    this.title = Fmt.sectionTitle(key);
    this.threads = threads;
  }
}

export function folderName(f: Folder | undefined): string {
  if (!f) {
    return '';
  }
  const keys: Record<string, string> = {
    'INBOX': 'inboxFolder', 'COMMERCIAL': 'commercialFolder', 'SOCIALNETWORKS': 'socialNetworksFolder',
    'SENT': 'sentFolder', 'SCHEDULED_DRAFTS': 'scheduledMessagesFolder', 'SNOOZED': 'snoozedFolder',
    'DRAFT': 'draftFolder', 'SPAM': 'spamFolder', 'TRASH': 'trashFolder', 'ARCHIVE': 'archiveFolder'
  };
  if (f.role && keys[f.role]) {
    return Res.s(keys[f.role]);
  }
  return f.name;
}

/** Empty state (EmptyStateView of iOS). */
@ComponentV2
export struct EmptyStateView {
  @Param image: Resource = $r('app.media.empty_state_inbox');
  @Param title: string = '';
  @Param text: string = '';
  @Param fabPadding: boolean = true;

  build() {
    Column() {
      // The image at its natural size (113 x 80, the trash 81 x 81).
      Image(this.image)
        .width(this.image.id === $r('app.media.empty_state_trash').id ? 81 : 113)
        .objectFit(ImageFit.Contain)
        .margin({ bottom: Pad.large })
      Text(this.title)
        .attributeModifier(TS.header2)
        .textAlign(TextAlign.Center)
        .margin({ bottom: Pad.micro })
      Text(this.text)
        .attributeModifier(TS.bodySecondary)
        .textAlign(TextAlign.Center)
    }
    .padding({ left: Pad.giant, right: Pad.giant, bottom: this.fabPadding ? 120 : 0 })
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}

/** AccountButton.switchToNextAccount */
function switchToNextAccount(goingUp: boolean): void {
  const accounts = accountManager.accounts();
  if (accounts.length <= 1) {
    return;
  }
  const i = accounts.findIndex((a) => a.user_id === accountManager.currentUserId);
  if (i < 0) {
    return;
  }
  const next = accounts[(i + (goingUp ? 1 : -1) + accounts.length) % accounts.length];
  accountManager.switchAccount(next.user_id);
  RootController.transitionToMainViewIfPossible();
}

/** Round icon button of the top bar (iOS 26 toolbar items). */
@ComponentV2
export struct TopBarButton {
  @Param icon: Resource = $r('app.media.burger');
  @Param label: string = '';
  @Param dim: number = 24;
  @Param tint: ResourceColor = $r('app.color.textPrimaryColor');
  @Event action: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Circle }) {
      Image(this.icon)
        .width(this.dim)
        .height(this.dim)
        .attributeModifier(iconTint(this.icon, this.tint))
    }
    .width(44)
    .height(44)
    .backgroundColor($r('app.color.backgroundColor'))
    .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
    .onClick(() => this.action())
    .accessibilityText(this.label)
  }
}

/** Capsule text button of the top bar (a component so its title follows the state). */
@ComponentV2
export struct PillButton {
  @Param text: string = '';
  @Event action: () => void = () => {
  };

  build() {
    Button(this.text, { type: ButtonType.Capsule })
      .height(44)
      .fontSize(17)
      .fontColor($r('app.color.textPrimaryColor'))
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
      .padding({ left: Pad.medium, right: Pad.medium })
      .onClick(() => this.action())
  }
}

/** What a row shows: a section is rebuilt when one of its rows changes (else it keeps its old threads). */
export function cellKey(t: Thread): string {
  return `${t.uid}_${t.unseen_messages}_${t.flagged}_${t.messages.length}_${t.answered}_${t.forwarded}_${t.has_drafts}_${t.snooze_state ??
    ''}_${t.date}_${settings.threadDensity}`;
}

/** ThreadListView of the iOS app. */
@ComponentV2
export struct ThreadListView {
  @Param folderId: string = '';
  @Local threads: Thread[] = [];
  @Local store: MailboxStore = mailboxStore;
  @Local main: MainState = mainState;
  @Local sections: ThreadSection[] = [];
  @Local refreshing: boolean = false;
  @Local pullRefreshing: boolean = false;
  @Local loadingMore: boolean = false;
  @Local hasMore: boolean = false;
  @Local loaded: boolean = false;
  @Local offline: boolean = false;
  @Local unreadOnly: boolean = false;
  @Local unread: number = 0;
  @Local lastUpdate: number = 0;
  @Local now: number = Date.now();
  @Local fabExtended: boolean = true;
  @Local selection: string[] = [];
  @Local selecting: boolean = false;
  @Local panelOpen: boolean = false;
  @Local panel: PanelActions = new PanelActions();
  private panelThreads: Thread[] = [];
  private timer: number = -1;
  private scroller: ListScroller = new ListScroller();
  private lastScrollOffset: number = 0;

  get folder(): Folder | undefined {
    return mailboxStore.folder(this.folderId);
  }

  aboutToAppear(): void {
    this.timer = setInterval(() => this.now = Date.now(), 60000);
    this.reload();
    this.getUIContext().getUIObserver().on('navDestinationUpdate', this.navObserver);
    mainState.onBack = () => {
      if (this.selecting) {
        this.selecting = false;
        this.selection = [];
        return true;
      }
      return false;
    };
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
    this.getUIContext().getUIObserver().off('navDestinationUpdate', this.navObserver);
    appState.fabAnchor = 0;
  }

  private navObserver = (): void => {
    appState.navDepth = mainState.stack.size();
  };

  @Monitor('folderId')
  onFolder(): void {
    this.unreadOnly = false;
    this.selecting = false;
    this.selection = [];
    this.scroller.scrollToIndex(0);
    this.reload();
  }

  @Monitor('store.threadsVersion')
  onThreadsChanged(): void {
    this.showCached();
  }

  @Monitor('main.refreshToken')
  onRefreshAsked(): void {
    this.fetch();
  }

  showCached(): void {
    let list = mailboxStore.cachedThreads(this.folderId);
    if (this.unreadOnly) {
      list = list.filter((t) => t.unseen_messages > 0);
    }
    this.threads = list;
    mainState.listThreads = list;
    const sections: ThreadSection[] = [];
    list.forEach((t) => {
      // ThreadsSort.getReferenceDate
      const ref = this.folder?.role === 'SNOOZED' && t.snooze_end_date ? t.snooze_end_date : t.date;
      const key = Fmt.sectionKey(Fmt.parse(ref));
      const last = sections.length > 0 ? sections[sections.length - 1] : undefined;
      if (last && last.key === key) {
        last.threads.push(t);
      } else {
        sections.push(new ThreadSection(key, [t]));
      }
    });
    this.sections = sections;
    this.unread = this.folder?.unread_count ?? 0;
    // ThreadListViewModel.observeUnreadCount: no unread thread left turns the filter off.
    if (this.unreadOnly &&
      this.loaded &&
      mailboxStore.cachedThreads(this.folderId).every((t) => t.unseen_messages === 0)) {
      this.unreadOnly = false;
    }
    this.lastUpdate = mailboxStore.lastUpdate(this.folderId);
    this.hasMore = (Db.kvGet(mailboxStore.mb, `next_${this.folderId}`) ?? '').length > 0;
  }

  reload(): void {
    this.loaded = mailboxStore.lastUpdate(this.folderId) > 0;
    this.showCached();
    this.fetch();
  }

  async fetch(): Promise<void> {
    const f = this.folder;
    if (!f || this.refreshing) {
      return;
    }
    this.refreshing = true;
    try {
      const r = await mailboxStore.fetchThreads(f, 0, this.unreadOnly ? 'unseen' : 'all');
      if (this.folderId !== f.id) {
        return;
      }
      if (!this.unreadOnly) {
        mailboxStore.storeThreads(f.id, r.threads ?? [], true);
        Db.kvSet(mailboxStore.mb, `next_${f.id}`, r.resource_next ?? '');
      } else {
        mailboxStore.storeThreads(f.id, r.threads ?? [], false);
      }
      // Folder.computeUnreadCount: the folder's threads holding an unseen message (not the server's message count).
      mailboxStore.setUnread(f.id, mailboxStore.cachedThreads(f.id).filter((t) => t.unseen_messages > 0).length);
      Db.kvSet(mailboxStore.mb, `lastUpdate_${f.id}`, `${Date.now()}`);
      this.offline = false;
      this.loaded = true;
      this.showCached();
      if (!this.unreadOnly) {
        // MailboxManager.fetchOldMessagesUids: the first Constants.messageQuantityLimit (500) messages come
        // without asking; "Load more conversations" is only for older ones.
        let next = r.resource_next ?? '';
        let count = 0;
        (r.threads ?? []).forEach((t) => count += t.messages.length);
        while (next.length > 0 && count < 500 && this.folderId === f.id) {
          const p = await mailboxStore.fetchThreadsResource(next);
          if (this.folderId !== f.id) {
            break;
          }
          mailboxStore.storeThreads(f.id, p.threads ?? [], false);
          (p.threads ?? []).forEach((t) => count += t.messages.length);
          next = p.resource_next ?? '';
          Db.kvSet(mailboxStore.mb, `next_${f.id}`, next);
          this.showCached();
        }
      }
    } catch (e) {
      const err = e as MailError;
      if (err.code === 'noConnection') {
        this.offline = true;
      } else {
        appState.showSnack(err.localized ? err.localized() : Res.s('errorUnknown'));
      }
      this.loaded = true;
    } finally {
      this.refreshing = false;
      this.pullRefreshing = false;
    }
  }

  async loadMore(): Promise<void> {
    const next = Db.kvGet(mailboxStore.mb, `next_${this.folderId}`) ?? '';
    if (next.length === 0 || this.loadingMore) {
      return;
    }
    this.loadingMore = true;
    try {
      const r = await mailboxStore.fetchThreadsResource(next);
      mailboxStore.storeThreads(this.folderId, r.threads ?? [], false);
      Db.kvSet(mailboxStore.mb, `next_${this.folderId}`, r.resource_next ?? '');
      this.showCached();
    } catch (e) {
      appState.showSnack((e as MailError).localized ? (e as MailError).localized() : Res.s('errorUnknown'));
    } finally {
      this.loadingMore = false;
    }
  }

  private selectedThreads(): Thread[] {
    return this.threads.filter((t) => this.selection.includes(t.uid));
  }

  private selectedMessages(): Message[] {
    const out: Message[] = [];
    this.selectedThreads().forEach((t) => t.messages.forEach((m) => out.push(m)));
    return out;
  }

  /** ActionsProvider.multipleSelectionActions */
  private selectionActions(): MailAction[] {
    const role = this.folder?.role ?? '';
    const messages = this.selectedMessages();
    if (role === 'SCHEDULED_DRAFTS' || (messages.length > 0 && messages.every((m) => m.is_scheduled_draft === true))) {
      return [Act.delete];
    }
    const last = this.selectedThreads()
      .map((t) => lastActionMessage(messagesInFolder(t)) ?? t.messages[t.messages.length - 1]);
    const read = messages.some((m) => !m.seen) ? Act.markAsRead : Act.markAsUnread;
    const star = last.length > 0 && last.every((m) => m.flagged) ? Act.unstar : Act.star;
    const archive = role === 'ARCHIVE' ? Act.openMovePanel : Act.archive;
    return [read, archive, star, Act.delete];
  }

  private endSelection(): void {
    this.selecting = false;
    this.selection = [];
  }

  private runSelection(a: MailAction): void {
    const threads = this.selectedThreads();
    const messages = this.selectedMessages();
    this.endSelection();
    ActionRunner.run(a, threads, messages, this.folder, false);
  }

  private openSelectionPanel(): void {
    this.panelThreads = this.selectedThreads();
    this.panel = PanelActions.forMessages(
      this.selectedMessages(),
      this.panelThreads,
      this.folder,
      'threadList',
      false,
      false
    );
    this.panelOpen = true;
  }

  /** Action.isDestructive(for:) with the archive exception of the context menu. */
  private destructive(a: MailAction, t: Thread): boolean {
    const role = this.folder?.role ?? '';
    if (role === 'TRASH' || role === 'SPAM') {
      return false; // folder.shouldWarnBeforeDeletion
    }
    const snoozed = t.snooze_state === 'snoozed';
    const scheduled = t.messages.some((m) => m.is_scheduled_draft === true);
    return (a.id === 'delete' && !snoozed && !scheduled) || a.id === 'spam' || (a.id === 'moveToInbox' && !snoozed);
  }

  private menuAction(a: MailAction, t: Thread): void {
    this.getUIContext().getContextMenuController().close();
    const send = a.id === 'reply' || a.id === 'replyAll' || a.id === 'forward';
    if (send && mailboxStore.mailbox?.permissions?.can_send_emails === false) {
      appState.showSnack(Res.s('snackbarAdminDisabledEmailSendingFromAddress'));
      return;
    }
    ActionRunner.run(a, [t], t.messages, this.folder, false);
  }

  /** ActionsProvider.swipeActions: the configured actions of an edge, inverted for the thread (first = edge). */
  private swipeList(t: Thread, leading: boolean): MailAction[] {
    const role = this.folder?.role ?? '';
    const limited = role === 'DRAFT' || role === 'SCHEDULED_DRAFTS'; // Folder.hasLimitedSwipeActions
    let ids: MailAction[] = [];
    if (leading) {
      ids = limited ?
        [] :
        [Act.fromSwipeSetting(settings.swipeFullLeading), Act.fromSwipeSetting(settings.swipeLeading)];
    } else {
      ids = limited ? [Act.delete] :
        [Act.fromSwipeSetting(settings.swipeFullTrailing), Act.fromSwipeSetting(settings.swipeTrailing)];
    }
    return ids.map((a) => {
      if (a.id === 'archive' && role === 'ARCHIVE') {
        return Act.moveToInbox;
      }
      if (a.id === 'spam' && role === 'SPAM') {
        return Act.moveToInbox;
      }
      if (a.id === 'markAsRead' && t.unseen_messages === 0) {
        return Act.markAsUnread;
      }
      if (a.id === 'star' && t.flagged) {
        return Act.unstar;
      }
      return a;
    }).filter((a) => a.id !== 'noAction' &&
      (a.id !== 'snooze' || (mailboxStore.isAvailable('snooze') && (role === 'INBOX' || role === 'SNOOZED'))));
  }

  private swipeRun(a: MailAction, t: Thread): void {
    this.scroller.closeAllSwipeActions();
    if (a.id === 'quickActionPanel') {
      // ActionsManager: the panel gets messagesWithDuplicates.
      this.panelThreads = [t];
      this.panel = PanelActions.forMessages(t.messages.concat(t.duplicates ?? []), [t], this.folder, 'threadList',
        false, false);
      this.panelOpen = true;
      return;
    }
    ActionRunner.run(a, [t], t.messages, this.folder, false);
  }

  /** SwipeActionView: round tinted buttons, the first one at the edge. */
  @Builder
  swipeButtons(t: Thread, leading: boolean) {
    Row({ space: 10 }) {
      ForEach(leading ? this.swipeList(t, true) : this.swipeList(t, false).reverse(), (a: MailAction) => {
        Stack() {
          Image(a.icon)
            .width(24)
            .height(24)
            .attributeModifier(iconTint(a.icon, Color.White))
        }
        .width(50)
        .height(50)
        .borderRadius(25)
        .backgroundColor(
          a.id === 'moveToInbox' ? $r('app.color.grayActionColor') : (a.tint ?? $r('app.color.grayActionColor'))
        )
        .accessibilityText(a.title)
        .onClick(() => this.swipeRun(a, t))
      }, (a: MailAction) => a.id)
    }
    .height('100%')
    .padding({ left: 10, right: 10 })
  }

  @Builder
  quickMenuRow(t: Thread, actions: MailAction[]) {
    Row() {
      ForEach(actions, (a: MailAction) => {
        Column() {
          Image(a.icon)
            .width(22)
            .height(22)
            .attributeModifier(iconTint(a.icon, this.destructive(a, t) ? $r('app.color.redColor') :
              $r('app.color.textPrimaryColor')))
        }
        .layoutWeight(1)
        .height(48)
        .justifyContent(FlexAlign.Center)
        .accessibilityText(a.title)
        .onClick(() => this.menuAction(a, t))
      }, (a: MailAction) => a.id)
    }
    .width('100%')
  }

  /** A context menu row: template icon (tinted like a SwiftUI Label) and title. */
  @Builder
  menuRow(icon: Resource, title: string, red: boolean) {
    Row({ space: Pad.small }) {
      if (icon.id === $r('app.media.kdrive_logo').id) {
        Image(icon)
          .width(20)
          .height(20)
      } else {
        Image(icon)
          .width(20)
          .height(20)
          .attributeModifier(iconTint(icon, red ? $r('app.color.redColor') : $r('app.color.textPrimaryColor')))
      }
      Text(title)
        .fontSize(16)
        .fontColor(red ? $r('app.color.redColor') : $r('app.color.textPrimaryColor'))
        .layoutWeight(1)
    }
    .padding({ left: Pad.mini, right: Pad.mini, top: 10, bottom: 10 })
    .constraintSize({ minWidth: 220 })
  }

  @Builder
  threadMenu(t: Thread) {
    Menu() {
      if (PanelActions.forMessages(t.messages, [t], this.folder, 'threadList', false, false).quick.length > 0) {
        MenuItemGroup() {
          MenuItem(() => {
            this.quickMenuRow(
              t,
              PanelActions.forMessages(t.messages, [t], this.folder, 'threadList', false, false).quick
            )
          })
        }
      }
      MenuItemGroup() {
        MenuItem(() => {
          this.menuRow($r('app.media.checklist'), Res.s('buttonMultiselect'), false)
        })
          .onClick(() => this.toggleSelect(t))
        ForEach(PanelActions.forMessages(t.messages, [t], this.folder, 'threadList', false, false).list,
          (a: MailAction) => {
            MenuItem(() => {
              this.menuRow(a.icon, a.title, this.destructive(a, t))
            })
              .onClick(() => this.menuAction(a, t))
          }, (a: MailAction) => a.id)
      }
    }
  }

  @Builder
  selectionBar() {
    Row() {
      Row() {
        ForEach(this.selectionActions(), (a: MailAction) => {
          Column() {
            Image(a.icon)
              .width(24)
              .height(24)
              .attributeModifier(iconTint(a.icon, $r('app.color.textPrimaryColor')))
          }
          .width(52)
          .height(56)
          .justifyContent(FlexAlign.Center)
          .opacity(
            a.id === 'archive' && (this.folder?.role === 'DRAFT' || this.folder?.role === 'SCHEDULED_DRAFTS') ? 0.4 : 1
          )
          .enabled(!(a.id === 'archive' && (this.folder?.role === 'DRAFT' || this.folder?.role === 'SCHEDULED_DRAFTS')))
          .accessibilityText(a.title)
          .onClick(() => this.runSelection(a))
        }, (a: MailAction) => a.id)
      }
      .padding({ left: Pad.mini, right: Pad.mini })
      .height(56)
      .borderRadius(28)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 12, color: '#1F000000', offsetY: 2 })
      Blank()
      Stack() {
        Image($r('app.media.plus_actions'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.plus_actions'), $r('app.color.textPrimaryColor')))
      }
      .width(56)
      .height(56)
      .borderRadius(28)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 12, color: '#1F000000', offsetY: 2 })
      .accessibilityText(Res.s('buttonMore'))
      .onClick(() => this.openSelectionPanel())
    }
    .width('100%')
    .padding({ left: Pad.medium + 8, right: Pad.medium + 8, bottom: appState.bottomInset + Pad.mini, top: Pad.mini })
    .enabled(this.selection.length > 0)
    .opacity(this.selection.length > 0 ? 1 : 0.4)
  }

  @Builder
  panelSheet() {
    Scroll() {
      ActionsPanelView({
        actions: this.panel,
        canSend: mailboxStore.mailbox?.permissions?.can_send_emails !== false,
        onAction: (a: MailAction) => {
          this.panelOpen = false;
          const threads = this.panelThreads;
          const messages: Message[] = [];
          threads.forEach((t) => t.messages.forEach((m) => messages.push(m)));
          this.endSelection();
          setTimeout(() => ActionRunner.run(a, threads, messages, this.folder, false), 250);
        }
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  pill(text: string, action: () => void) {
    Button(text, { type: ButtonType.Capsule })
      .height(44)
      .fontSize(17)
      .fontColor($r('app.color.textPrimaryColor'))
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
      .padding({ left: Pad.medium, right: Pad.medium })
      .onClick(action)
  }

  toggleSelect(t: Thread): void {
    if (!this.selecting) {
      impact(); // toggleMultipleSelection(withImpact: true)
    }
    if (this.selection.includes(t.uid)) {
      this.selection = this.selection.filter((u) => u !== t.uid);
    } else {
      this.selection = this.selection.concat([t.uid]);
    }
    this.selecting = this.selection.length > 0;
  }

  @Builder
  topBar() {
    Column() {
      Row({ space: Pad.mini }) {
        if (this.selecting) {
          this.pill(Res.s('buttonCancel'), () => this.endSelection())
          Text(Res.p('multipleSelectionCount', this.selection.length, this.selection.length))
            .attributeModifier(TS.header2)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
          // MultipleSelectionViewModel.selectAll: all -> leaves selection mode.
          PillButton({
            text: this.selection.length === this.threads.length ? Res.s('buttonUnselectAll') : Res.s('buttonSelectAll'),
            action: () => {
              if (this.selection.length === this.threads.length) {
                this.endSelection();
              } else {
                this.selection = this.threads.map((t) => t.uid);
              }
              impact(60);
            }
          })
        } else {
          TopBarButton({
            icon: $r('app.media.burger'), label: Res.s('contentDescriptionButtonMenu'),
            action: () => mainState.drawerOpen = true
          })
          Text(folderName(this.folder))
            .attributeModifier(TS.header2)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
          TopBarButton({
            icon: $r('app.media.search'), label: Res.s('searchAction'),
            action: () => mainState.push('search', this.folderId)
          })
          Stack() {
            if (mailboxStore.user) {
              AvatarView({ info: AvatarInfo.forUser(mailboxStore.user), dim: 36 })
            }
          }
          .width(44)
          .height(44)
          .borderRadius(22)
          .backgroundColor($r('app.color.backgroundColor'))
          .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
          .onClick(() => mainState.accountOpen = true)
          .gesture(PanGesture({ direction: PanDirection.Vertical, distance: 5 })
            .onActionEnd((e: GestureEvent) => {
              // AccountButton: a vertical swipe switches to the next / previous logged-in account.
              if (Math.abs(e.offsetX) <= 100) {
                switchToNextAccount(e.offsetY < 0);
              }
            }))
          .accessibilityText(Res.p('titleMyAccount', 1))
        }
      }
      .width('100%')
      .height(56)
      .padding({ left: Pad.medium, right: Pad.medium })

      // ThreadListHeader
      Row() {
        Column() {
          if (this.offline) {
            Row({ space: Pad.mini }) {
              Image($r('app.media.no_signal'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.no_signal'), $r('app.color.textSecondaryColor')))
              Text(Res.s('noNetwork'))
                .attributeModifier(TS.bodySmallSecondary)
            }
          }
          if (this.refreshing && this.loaded) {
            Row({ space: Pad.mini }) {
              LoadingProgress()
                .width(16)
                .height(16)
              Text(Res.s('threadListHeaderUpdating'))
                .attributeModifier(TS.bodySmallSecondary)
            }
          } else if (this.lastUpdate > 0) {
            Text(Res.s('threadListHeaderLastUpdate', Fmt.lastUpdate(this.lastUpdate + 0 * this.now)))
              .attributeModifier(TS.bodySmallSecondary)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.unread > 0 && !this.selecting) {
          Row({ space: Pad.mini }) {
            Text(Res.s('threadListHeaderUnreadCount', this.unread >= 100 ? '99+' : `${this.unread}`))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.unreadOnly ? settings.onAccent() : settings.primary())
            if (this.unreadOnly) {
              Image($r('app.media.close'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.close'), settings.onAccent()))
            }
          }
          .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
          .borderRadius(16)
          .backgroundColor(this.unreadOnly ? settings.primary() : $r('app.color.backgroundColor'))
          .onClick(() => {
            this.unreadOnly = !this.unreadOnly;
            this.showCached();
            if (this.unreadOnly) {
              this.fetch();
            }
          })
        }
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.micro, bottom: Pad.mini })
    }
    .padding({ top: appState.topInset })
    .backgroundColor(settings.navBar())
  }

  @Builder
  sectionHeader(s: ThreadSection) {
    if (settings.threadDensity !== 'compact') {
      Text(s.title)
        .attributeModifier(TS.bodySmallSecondary)
        .width('100%')
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
        .backgroundColor($r('app.color.backgroundColor'))
    }
  }

  /** FlushFolderView: hint and "Empty trash/spam" with the destructive confirmation. */
  @Builder
  flushHeader() {
    Column() {
      Column({ space: Pad.mini }) {
        Text(Res.s(this.folder?.role === 'SPAM' ? 'threadListSpamHint' : 'threadListTrashHint'))
          .attributeModifier(TS.bodySmall)
        Row({ space: Pad.mini }) {
          Image($r('app.media.bin'))
            .width(16)
            .height(16)
            .colorFilter(tint(settings.primary()))
          Text(Res.s(this.folder?.role === 'SPAM' ? 'threadListEmptySpamButton' : 'threadListEmptyTrashButton'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(settings.primary())
        }
        .onClick(() => this.confirmFlush())
      }
      .alignItems(HorizontalAlign.Start)
      .padding(Pad.medium)
      Divider()
        .color($r('app.color.elementsColor'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  confirmFlush(): void {
    const f = this.folder;
    if (!f) {
      return;
    }
    Dialogs.confirm(Res.s(f.role === 'SPAM' ? 'threadListEmptySpamButton' : 'threadListEmptyTrashButton'),
      Res.s('threadListEmptyFolderAlertDescription'), Res.s('buttonConfirm'), async () => {
        try {
          await mailboxStore.flushFolder(f);
          mailboxStore.refreshCountedFolders();
        } catch (e) {
          appState.showSnack(e instanceof MailError ? (e as MailError).localized() : Res.s('errorUnknown'));
        }
      }, false);
  }

  @Builder
  list() {
    List({ scroller: this.scroller }) {
      if (this.folder?.role === 'TRASH' || this.folder?.role === 'SPAM') {
        ListItem() {
          this.flushHeader()
        }
      }
      ForEach(this.sections, (s: ThreadSection) => {
        ListItemGroup({ header: this.sectionHeader(s) }) {
          ForEach(s.threads, (t: Thread) => {
            ListItem() {
              ThreadCell({
                thread: t,
                role: this.folder?.role ?? '',
                density: settings.threadDensity,
                selectionEnabled: this.selecting,
                selected: this.selection.includes(t.uid),
                onAvatar: () => this.toggleSelect(t)
              })
            }
            .backgroundColor(this.selection.includes(t.uid) ?
              $r('app.color.backgroundCardSelectedColor') : $r('app.color.backgroundColor'))
            .onClick(() => {
              if (this.selecting) {
                this.toggleSelect(t);
              } else if (t.messages.length === 1 && t.messages[0].is_draft) {
                // Thread.shouldPresentAsDraft: DraftUtils.editDraft
                if (mailboxStore.mailbox?.permissions?.can_send_emails === false) {
                  appState.showSnack(Res.s('snackbarAdminDisabledMessageSending'));
                } else {
                  ActionRunner.openCompose(ComposeIntent.of('edit', t.messages[0]));
                }
              } else {
                mainState.openThread(t);
              }
            })
            // ThreadListCellContextMenu: the cell as preview, quick actions, Select and the list actions.
            .bindContextMenu(this.threadMenu(t), ResponseType.LongPress, { preview: MenuPreviewMode.IMAGE })
            // ThreadListSwipeActions: full swipe runs the edge action.
            .swipeAction(this.selecting ? {} : {
              start: this.swipeList(t, true).length === 0 ? undefined : {
                builder: () => this.swipeButtons(t, true),
                actionAreaDistance: 80,
                onAction: () => this.swipeRun(this.swipeList(t, true)[0], t)
              },
              end: this.swipeList(t, false).length === 0 ? undefined : {
                builder: () => this.swipeButtons(t, false),
                actionAreaDistance: 80,
                onAction: () => this.swipeRun(this.swipeList(t, false)[0], t)
              },
              edgeEffect: SwipeEdgeEffect.None
            })
          }, (t: Thread) => cellKey(t))
        }
      }, (s: ThreadSection) => `${s.key}_${s.threads.map((t) => cellKey(t)).join(',')}`)
      if (!this.unreadOnly && (this.hasMore || this.loadingMore)) {
        ListItem() {
          Row() {
            if (this.loadingMore) {
              LoadingProgress()
                .width(24)
                .height(24)
            } else {
              Text(Res.s('buttonLoadMore'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(settings.primary())
                .onClick(() => this.loadMore())
            }
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: Pad.mini, bottom: Pad.mini })
        }
      }
      ListItem() {
        Column()
          .height(this.selecting ? 100 : 96)
      }
    }
    .width('100%')
    .height('100%')
    .sticky(StickyStyle.None)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    // isFABExtended = scrollObserver.scrollDirection != .bottom: ScrollObserver.scrollViewDidScroll (top and bottom
    // bounces ignored, a direction change needs 80 vp from the offset of the last change).
    .onDidScroll(() => {
      const offset = this.scroller.currentOffset().yOffset;
      if (offset < 0 || this.scroller.isAtEnd()) {
        return;
      }
      const difference = this.lastScrollOffset - offset;
      if (Math.abs(difference) <= 80) {
        return;
      }
      this.lastScrollOffset = offset;
      const extended = difference > 0;
      if (extended !== this.fabExtended) {
        this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, () => this.fabExtended = extended);
      }
    })
  }

  @Builder
  content() {
    if (this.threads.length === 0 && this.loaded && !this.refreshing) {
      if (this.offline) {
        EmptyStateView({
          image: $r('app.media.empty_state_no_network'), title: Res.s('emptyStateNetworkTitle'),
          text: Res.s('emptyStateNetworkDescription')
        })
      } else if (this.folder?.role === 'INBOX') {
        EmptyStateView({
          image: $r('app.media.empty_state_inbox'), title: Res.s('emptyStateInboxTitle'),
          text: Res.s('emptyStateInboxDescription')
        })
      } else if (this.folder?.role === 'TRASH') {
        EmptyStateView({
          image: $r('app.media.empty_state_trash'), title: Res.s('emptyStateTrashTitle'),
          text: Res.s('emptyStateTrashDescription')
        })
      } else {
        EmptyStateView({
          image: $r('app.media.empty_state_folder'), title: Res.s('emptyStateFolderTitle'),
          text: Res.s('emptyStateFolderDescription')
        })
      }
    } else if (this.threads.length === 0 && !this.loaded) {
      Column() {
        LoadingProgress()
          .width(40)
          .height(40)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else {
      this.list()
    }
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        this.topBar()
        QuotasAlertView()
        Refresh({ refreshing: $$this.pullRefreshing }) {
          this.content()
        }
        .onRefreshing(() => this.fetch())
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))

      if (!this.selecting) {
        Button({ type: ButtonType.Normal }) {
          Row({ space: Pad.mini }) {
            Image($r('app.media.pencil_plain'))
              .width(24)
              .height(24)
              .attributeModifier(iconTint($r('app.media.pencil_plain'), settings.onAccent()))
            if (this.fabExtended) {
              Text(Res.s('buttonNewMessage'))
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor(settings.onAccent())
                .maxLines(1)
            }
          }
          .padding({ left: Pad.medium + 4, right: Pad.medium + 4 })
        }
        .height(64)
        .constraintSize({ minWidth: 64 })
        .borderRadius(16)
        .backgroundColor(mailboxStore.mailbox?.permissions?.can_send_emails === false ? $r('app.color.elementsColor') :
          settings.primary())
        .shadow({ radius: 12, color: '#26000000', offsetY: 4 })
        .margin({ right: Pad.medium, bottom: appState.bottomInset + Pad.large })
        .animation({ duration: 200 })
        // ExtendedFAB.snackBarAware(inset: height + medium): snackbars sit above the floating button.
        .onAppear(() => appState.fabAnchor = 64 + Pad.medium)
        .onDisAppear(() => appState.fabAnchor = 0)
        .onClick(() => {
          if (mailboxStore.mailbox?.permissions?.can_send_emails === false) {
            appState.showSnack(Res.s('snackbarAdminDisabledMessageSending'));
            return;
          }
          impact(100); // heavy impact of the iOS button
          mainState.push('compose');
        })
        .accessibilityText(Res.s('buttonNewMessage'))
      } else {
        this.selectionBar()
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.panelOpen, this.panelSheet(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.backgroundSecondaryColor')
    })
  }
}
