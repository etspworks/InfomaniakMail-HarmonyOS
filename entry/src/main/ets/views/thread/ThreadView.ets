import { LengthMetrics } from '@kit.ArkUI';
import { MailboxStore } from '../../data/MailboxStore';
import { Folder, Message, Recipient, Thread } from '../../api/Models';
import { MailError } from '../../api/Api';
import { Fmt, Names } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { Act, ActionsManager, lastActionMessage, MailAction } from '../../data/Actions';
import { externalIsUnknown, externalState } from '../../data/ContactStore';
import { mailboxStore } from '../../data/MailboxStore';
import { canReplyAll, repliesToNoReply } from '../../data/Reply';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { Dialogs } from '../components/Dialogs';
import { ChevronIcon } from '../main/MenuDrawer';
import { ActionsPanelView, euriaActions, PanelActions } from './ActionsPanel';
import { EuriaThreadState, MessageEuriaBanners } from './MessageEuria';
import { localPack } from '../upsale/UpSalePanel';
import { ActionRunner, ComposeIntent } from './ActionRunner';
import { hasRemoteContent, MentionTap, MessageBody } from './MessageBody';
import { AttachmentsView } from './AttachmentsView';
import { CalendarView, calendarAttachment } from './CalendarView';
import { notInlineAttachments } from '../../data/AttachmentStore';
import { MessageBanners } from './MessageBanners';
import { HeaderActionView, headerActionButton, headerActionDivider } from './HeaderActionView';
import { performCancelSnooze, performSnooze, ScheduleRequest, snoozeTargets } from '../schedule/SchedulePanel';
import { addToContacts, copyEmail, writeEmailTo } from './ContactMenu';
import { contactStore } from '../../data/ContactStore';
import { accountManager } from '../../data/AccountManager';
import { computeReactions, ReactionAuthorUI, sendReaction, ThreadReactions, UIReaction } from '../../data/Reactions';
import { ReactionsListView } from './Reactions';
import { ShimmerView } from '../components/ShimmerView';

/** Toolbar actions (ActionsProvider.compactToolbarActions). */
function toolbarActions(messages: Message[], role: string): MailAction[] {
  if (messages.length > 0 && messages.every((m) => m.is_scheduled_draft === true)) {
    return [Act.delete];
  }
  if (role === 'ARCHIVE') {
    return [Act.reply, Act.forward, Act.openMovePanel, Act.delete];
  }
  return [Act.reply, Act.forward, Act.archive, Act.delete];
}

export class Expansion {
  static EXPANDED: string = 'expanded';
  static COLLAPSED: string = 'collapsed';
  static SUPER: string = 'super';
}

/** ThreadView of the iOS app. */
@ComponentV2
export struct ThreadView {
  @Param thread: Thread | undefined = undefined;
  @Local t: Thread | undefined = undefined;
  @Local store: MailboxStore = mailboxStore;
  @Local messages: Message[] = [];
  @Local expansion: Record<string, string> = {};
  @Local superCount: Record<string, number> = {};
  @Local headerOpen: Record<string, boolean> = {};
  @Local showQuotes: Record<string, boolean> = {};
  @Local reactionData: ThreadReactions = new ThreadReactions();
  @Local localReactions: Record<string, string[]> = {};
  @Local mentionUid: string = '';
  @Local mention: MentionTap = new MentionTap();
  @Local mentionShown: boolean = false;
  @Local quotes: Record<string, number> = {};
  @Local allowRemote: Record<string, boolean> = {};
  @Local forcedLight: string[] = [];
  @Local loadError: Record<string, boolean> = {};
  @Local rendered: Record<string, boolean> = {};
  @Local panelOpen: boolean = false;
  @Local panel: PanelActions = new PanelActions();
  @Local panelTitle: string = '';
  @Local euria: EuriaThreadState = new EuriaThreadState();
  @Local titleInBar: boolean = false;
  private panelMessages: Message[] = [];
  private panelSingle: boolean = false;
  private scroller: Scroller = new Scroller();
  private pendingScrollUid: string = '';
  private pendingScrollUntil: number = 0;

  get folder(): Folder | undefined {
    return mailboxStore.folder(this.t?.folderId ?? '');
  }

  private shortcut = (id: string): void => {
    const all = this.t?.messages ?? [];
    const last = lastActionMessage(all);
    if (!last) {
      return;
    }
    if (id === 'reply' || id === 'replyAll' || id === 'forward' || id === 'print') {
      const a = id === 'reply' ?
        Act.reply :
        id === 'replyAll' ? Act.replyAll : id === 'forward' ? Act.forward : Act.print;
      this.runAction(a, [last], true);
    } else if (id === 'delete') {
      this.runAction(Act.delete, all, false);
    }
  };

  aboutToDisappear(): void {
    if (mainState.threadShortcut === this.shortcut) {
      mainState.threadShortcut = undefined;
    }
  }

  aboutToAppear(): void {
    this.t = this.thread;
    if (!this.t) {
      return;
    }
    mainState.threadShortcut = this.shortcut;
    this.messages = this.displayMessages(this.t);
    this.computeExpansion();
    this.loadMessages();
    this.scrollToFirstExpanded();
    if (this.t.unseen_messages > 0) {
      ActionsManager.markAsSeen([this.t], this.t.messages.filter((m) => !m.seen), true);
    }
  }

  @Monitor('store.threadsVersion')
  onThreads(): void {
    if (!this.t) {
      return;
    }
    // A search result is in no folder cache: its own object was updated in place (ActionsManager.updateLocal).
    const fresh = this.t.folderId ? mailboxStore.cachedThreads(this.t.folderId).find((x) => x.uid === this.t?.uid) :
      JSON.parse(JSON.stringify(this.t)) as Thread;
    if (fresh) {
      const full: Record<string, Message> = {};
      this.messages.forEach((m) => full[m.uid] = m);
      this.t = fresh;
      const before = this.messages.map((m) => m.uid).join(',');
      this.messages = this.displayMessages(fresh).map((m) => {
        const f = full[m.uid];
        if (f && f.fullyDownloaded) {
          f.seen = m.seen;
          f.flagged = m.flagged;
          return f;
        }
        return m;
      });
      // MessageListView .id(messages.id): a changed message list rebuilds the list (expansion, scroll, loading).
      if (this.messages.map((m) => m.uid).join(',') !== before) {
        this.computeExpansion();
        this.loadMessages();
        this.scrollToFirstExpanded();
      }
    }
  }

  /** MessageListView .task: scroll the first expanded message to the top (threads of more than one message). */
  scrollToFirstExpanded(): void {
    this.pendingScrollUid = '';
    if (this.messages.length <= 1) {
      return;
    }
    const first = this.messages.find((m) => this.expansion[m.uid] === Expansion.EXPANDED);
    if (!first) {
      return;
    }
    // Bodies load after this: scroll again as each one is laid out (the content grows), until the user scrolls.
    this.pendingScrollUid = first.uid;
    this.pendingScrollUntil = Date.now() + 3000;
    setTimeout(() => this.applyPendingScroll(), 150);
  }

  applyPendingScroll(): void {
    if (!this.pendingScrollUid || Date.now() > this.pendingScrollUntil) {
      this.pendingScrollUid = '';
      return;
    }
    try {
      const ui = this.getUIContext();
      const utils = ui.getComponentUtils();
      const target = utils.getRectangleById(`msg_${this.pendingScrollUid}`);
      const scroll = utils.getRectangleById('threadScroll');
      const delta = ui.px2vp(target.windowOffset.y - scroll.windowOffset.y);
      if (Math.abs(delta) > 1) {
        this.scroller.scrollTo({
          xOffset: 0,
          yOffset: Math.max(0, this.scroller.currentOffset().yOffset + delta),
          animation: true
        });
      }
    } catch (e) {
      // The message is no longer laid out (the thread closed): nothing to scroll.
      this.pendingScrollUid = '';
    }
  }

  /** Thread.messagesToDisplay: applied reactions (and reaction drafts) become chips on their target. */
  displayMessages(t: Thread): Message[] {
    this.reactionData = computeReactions(t.messages);
    return t.messages.filter((m) => !m.emoji_reaction || (!this.reactionData.applied.includes(m.uid) && !m.is_draft));
  }

  /** MessageReactionsView.computeUIReactions: server reactions plus the ones being sent. */
  reactionsFor(m: Message): UIReaction[] {
    const list = (this.reactionData.byUid[m.uid] ?? []).map((r) => {
      const c = new UIReaction();
      c.emoji = r.emoji;
      c.authors = r.authors.slice();
      c.hasUserReacted = r.hasUserReacted;
      return c;
    });
    const u = accountManager.user(accountManager.currentUserId);
    const me: Recipient = { email: u?.email ?? mailboxStore.mailbox?.email ?? '', name: u?.display_name ?? '' };
    (this.localReactions[m.uid] ?? []).forEach((e) => {
      const r = list.find((x) => x.emoji === e);
      if (r) {
        if (!r.hasUserReacted) {
          r.authors.push(new ReactionAuthorUI(me));
          r.hasUserReacted = true;
        }
      } else {
        const c = new UIReaction();
        c.emoji = e;
        c.authors = [new ReactionAuthorUI(me)];
        c.hasUserReacted = true;
        list.push(c);
      }
    });
    return list;
  }

  userReactions(m: Message): string[] {
    return this.reactionsFor(m).filter((r) => r.hasUserReacted).map((r) => r.emoji);
  }

  /** EmojiReactionNotAllowedReason.localizedDescription */
  notAllowedText(reason: string): string {
    const code = reason === 'folder_not_allowed_trash' ? 'emoji_reaction__folder_not_allowed_scheduled_trash' :
      `emoji_reaction__${reason}`;
    return new MailError(code).localized();
  }

  /** MessageReactionsView.ensureUserCanReact */
  canReact(m: Message, reaction?: string): boolean {
    let error = '';
    if (m.emoji_reaction_not_allowed_reason) {
      error = this.notAllowedText(m.emoji_reaction_not_allowed_reason);
    } else if (reaction && this.userReactions(m).includes(reaction)) {
      error = new MailError('emoji_reaction__already_used').localized();
    } else if (this.userReactions(m).length >= 5) {
      error = new MailError('emoji_reaction__max_reaction_reached').localized();
    }
    if (error) {
      appState.showSnack(error);
      return false;
    }
    return true;
  }

  disabledPicker(m: Message): void {
    if (mailboxStore.mailbox?.permissions?.can_send_emails === false) {
      appState.showSnack(Res.s('snackbarAdminDisabledMessageSending'));
      return;
    }
    this.canReact(m);
  }

  async addReaction(m: Message, emoji: string): Promise<void> {
    if (!this.canReact(m, emoji)) {
      return;
    }
    this.localReactions = this.setList(this.localReactions, m.uid, (this.localReactions[m.uid] ?? []).concat([emoji]));
    const ok = await sendReaction(m, emoji);
    if (!ok) {
      this.localReactions = this.setList(this.localReactions, m.uid,
        (this.localReactions[m.uid] ?? []).filter((x) => x !== emoji));
    }
  }

  setList(rec: Record<string, string[]>, key: string, v: string[]): Record<string, string[]> {
    const out: Record<string, string[]> = {};
    Object.keys(rec).forEach((k) => out[k] = rec[k]);
    out[key] = v;
    return out;
  }

  /** MessageListView.computeExpansion */
  computeExpansion(): void {
    const list = this.messages;
    const exp: Record<string, string> = {};
    const sup: Record<string, number> = {};
    let pending: string[] = [];
    const flush = () => {
      if (pending.length > 2) {
        pending.forEach((id) => exp[id] = Expansion.SUPER);
        sup[pending[0]] = pending.length;
      }
      pending = [];
    };
    list.forEach((m, i) => {
      const last = i === list.length - 1;
      const expanded = (last && !m.is_draft) || !m.seen || this.reactionData.unseen[m.uid] === true;
      exp[m.uid] = expanded ? Expansion.EXPANDED : Expansion.COLLAPSED;
      if (i === 0 || last) {
        return;
      }
      if (expanded) {
        flush();
      } else {
        pending.push(m.uid);
      }
    });
    flush();
    this.expansion = exp;
    this.superCount = sup;
  }

  async loadMessages(): Promise<void> {
    const list = this.messages.slice();
    await Promise.all(list.map(async (m, i) => {
      if (m.fullyDownloaded) {
        return;
      }
      const cached = mailboxStore.cachedMessage(m.uid);
      if (cached && cached.fullyDownloaded && cached.date === m.date) {
        this.replaceMessage(cached, m);
      }
      try {
        const full = await mailboxStore.fetchMessage(m);
        this.replaceMessage(full, m);
      } catch (e) {
        if (!cached) {
          const le: Record<string, boolean> = {};
          Object.keys(this.loadError).forEach((k) => le[k] = this.loadError[k]);
          le[m.uid] = true;
          this.loadError = le;
        }
      }
    }));
  }

  replaceMessage(full: Message, light: Message): void {
    full.seen = light.seen || full.seen;
    full.flagged = light.flagged;
    full.folder_id = light.folder_id;
    this.messages = this.messages.map((x) => x.uid === full.uid ? full : x);
  }

  setRec<T>(rec: Record<string, T>, key: string, v: T): Record<string, T> {
    const r: Record<string, T> = {};
    Object.keys(rec).forEach((k) => r[k] = rec[k]);
    r[key] = v;
    return r;
  }

  close(): void {
    mainState.stack.pop();
  }

  openPanel(messages: Message[], single: boolean): void {
    if (!this.t) {
      return;
    }
    this.panelMessages = messages;
    this.panelSingle = single;
    this.panel = PanelActions.forMessages(
      messages,
      [this.t],
      this.folder,
      single ? 'message' : 'thread',
      appState.darkMode,
      messages.length === 1 && this.forcedLight.includes(messages[0].uid)
    );
    this.panelTitle = '';
    this.panelOpen = true;
  }

  /** EuriaFloatingPanel: "Ask Euria" with the Euria actions for one message. */
  openEuria(m: Message): void {
    const p = new PanelActions();
    p.list = euriaActions();
    this.panelMessages = [m];
    this.panelSingle = true;
    this.panel = p;
    this.panelTitle = Res.s('askEuriaTitle');
    this.panelOpen = true;
  }

  /** ActionsManager.performReplyWithEuria */
  replyWithEuria(messages: Message[]): void {
    const pack = localPack();
    if (pack === 'myKSuiteFree') {
      mainState.showUpgrade('myKSuite');
      return;
    }
    if (pack === 'kSuiteFree' || pack === 'starterPack') {
      mainState.showUpgrade('kSuitePro');
      return;
    }
    const m = lastActionMessage(messages);
    if (!m) {
      return;
    }
    const intent = ComposeIntent.of(canReplyAll(m) ? 'replyAll' : 'reply', m);
    intent.euria = true;
    if (repliesToNoReply(m, intent.mode === 'replyAll')) {
      appState.ui?.showAlertDialog({
        message: Res.s('alertSenderNoReply'),
        autoCancel: true,
        alignment: DialogAlignment.Center,
        buttons: [
          {
            value: Res.s('buttonClose'), fontColor: $r('app.color.textSecondaryColor'), action: () => {
            }
          },
          {
            value: Res.s('buttonContinue'), fontColor: settings.primary(), action: () => {
              ActionRunner.openCompose(intent);
            }
          }
        ]
      });
      return;
    }
    ActionRunner.openCompose(intent);
  }

  async runAction(a: MailAction, messages: Message[], single: boolean): Promise<void> {
    if (!this.t) {
      return;
    }
    switch (a.id) {
      case 'summarize':
        this.euria.summarize(messages[0]);
        return;
      case 'translateMessage':
        this.euria.translate(messages[0]);
        return;
      case 'replyWithEuria':
        this.replyWithEuria(messages);
        return;
      case 'showEuriaActions':
        {
          const m = lastActionMessage(messages);
          if (m) {
            this.openEuria(m);
          }
          return;
        }
      default:
        break;
    }
    if (a.id === 'forceLightMode' || a.id === 'forceDarkMode') {
      const uid = messages[0].uid;
      this.forcedLight = a.id === 'forceLightMode' ?
        this.forcedLight.concat([uid]) :
        this.forcedLight.filter((u) => u !== uid);
      return;
    }
    const leavesThread = !single || this.messages.length === 1;
    const listBefore = mainState.listThreads;
    const uid = this.t.uid;
    await ActionRunner.run(a, [this.t], messages, this.folder, single && this.messages.length > 1, () => {
      if (leavesThread) {
        mainState.advance(listBefore, uid, settings.autoAdvance);
      }
    });
  }

  @Builder
  topBar() {
    Row({ space: Pad.mini }) {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontColor([$r('app.color.textPrimaryColor')])
      }
      .width(44)
      .height(44)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
      .onClick(() => this.close())
      .accessibilityText(Res.s('contentDescriptionButtonBack'))
      Text(this.titleInBar ? Fmt.subject(this.t?.subject) : '')
        .attributeModifier(TS.bodyMedium)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Button({ type: ButtonType.Circle }) {
        Image(this.t?.flagged ? $r('app.media.star_full') : $r('app.media.star'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint(this.t?.flagged ? $r('app.media.star_full') : $r('app.media.star'),
            this.t?.flagged ? $r('app.color.yellowColor') : $r('app.color.textPrimaryColor')))
      }
      .width(44)
      .height(44)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
      .onClick(() => {
        if (this.t) {
          this.runAction(this.t.flagged ? Act.unstar : Act.star, this.t.messages, false);
        }
      })
      .accessibilityText(this.t?.flagged ? Res.s('actionUnstar') : Res.s('actionStar'))
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: appState.topInset + Pad.mini, bottom: Pad.mini })
    .backgroundColor($r('app.color.backgroundColor'))
  }

  @Builder
  contactHeader(r: Recipient) {
    Row({ space: Pad.medium }) {
      AvatarView({ info: AvatarInfo.forRecipient(r), dim: 32 })
      Column() {
        Text(r.name && r.name !== r.email ? r.name : r.email)
          .attributeModifier(TS.bodyMedium)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .wordBreak(WordBreak.BREAK_ALL)
        if (r.name && r.name !== r.email) {
          Text(r.email)
            .attributeModifier(TS.bodySmallSecondary)
            .maxLines(2)
            .wordBreak(WordBreak.BREAK_ALL)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
  }

  /** ContactActionsMenuView: recipient header, then Write an email / Add to contacts / Copy email address. */
  @Builder
  contactMenu(r: Recipient) {
    Menu() {
      MenuItem(() => {
        this.contactHeader(r)
      })
      MenuItemGroup() {
        MenuItem({ startIcon: $r('app.media.pencil'), content: Res.s('contactActionWriteEmail') })
          .enabled(mailboxStore.mailbox?.permissions?.can_send_emails !== false)
          .onClick(() => writeEmailTo(r))
        if (contactStore.contact(r.email)?.remote !== true) {
          MenuItem({ startIcon: $r('app.media.user_add'), content: Res.s('contactActionAddToContacts') })
            .onClick(() => addToContacts(r))
        }
        MenuItem({ startIcon: $r('app.media.duplicate'), content: Res.s('contactActionCopyEmailAddress') })
          .onClick(() => copyEmail(r.email))
      }
    }
    .width(264)
  }

  @Builder
  recipientRow(title: string, list: Recipient[]) {
    Row({ space: Pad.mini }) {
      Text(title)
        .attributeModifier(TS.bodySmallSecondary)
        .width(48)
      Column({ space: 4 }) {
        ForEach(list, (r: Recipient) => {
          Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
            Text(r.name ? r.name : r.email)
              .fontSize(14)
              .fontColor(settings.primary())
              .margin({ right: Pad.micro })
              .bindMenu(this.contactMenu(r))
            if (r.name && r.name !== r.email) {
              Text(r.email)
                .attributeModifier(TS.labelSecondary)
            }
          }
        }, (r: Recipient) => r.email + r.name)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .alignItems(VerticalAlign.Top)
    .width('100%')
  }

  @Builder
  header(m: Message) {
    Column({ space: Pad.medium }) {
      Row() {
        Row({ space: Pad.mini }) {
          if (m.from.length > 0) {
            Stack() {
              AvatarView({ info: AvatarInfo.forRecipient(m.from[0], m.bimi), dim: 40 })
            }
            .bindMenu(this.contactMenu(m.from[0]))
          }
          Column({ space: Pad.micro }) {
            if (m.is_draft && !m.scheduled) {
              Text(Res.s('messageIsDraftOption'))
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.redColor'))
            } else {
              Row({ space: Pad.mini }) {
                Row({ space: Pad.micro }) {
                  Text(m.from.map((r) => Names.fullName(r, mailboxStore.mailbox?.email ?? '')).join(', '))
                    .attributeModifier(TS.bodyMedium)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .flexShrink(1)
                  if (m.bimi && m.bimi.is_certified) {
                    Image($r('app.media.checkmark_authentication'))
                      .width(16)
                      .height(16)
                  }
                }
                .flexShrink(1)
                // HeaderDateView: DisplayDate.scheduled shows the clock
                Row({ space: Pad.micro }) {
                  if (m.is_scheduled_draft === true) {
                    Image($r('app.media.clock_thick'))
                      .width(16)
                      .height(16)
                      .attributeModifier(iconTint($r('app.media.clock_thick'), $r('app.color.coralColor')))
                  }
                  Text(Fmt.headerDate(Fmt.parse(m.date)))
                    .attributeModifier(TS.labelSecondary)
                    .maxLines(1)
                }
                .flexShrink(0)
              }
              .accessibilityGroup(true) // MessageHeaderSummaryView: name and date read as one element
            }
            if (this.expansion[m.uid] === Expansion.EXPANDED) {
              Row({ space: Pad.micro }) {
                Text(m.to.concat(m.cc ?? []).concat(m.bcc ?? [])
                  .map((r) => Names.fullName(r, mailboxStore.mailbox?.email ?? '')).join(', '))
                  .attributeModifier(TS.bodySmallSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .wordBreak(WordBreak.BREAK_ALL)
                  .flexShrink(1)
                ChevronIcon({ up: this.headerOpen[m.uid] === true })
              }
              .onClick(() => this.headerOpen = this.setRec(this.headerOpen, m.uid, !(this.headerOpen[m.uid] === true)))
              .accessibilityGroup(true)
              .accessibilityRole(AccessibilityRoleType.BUTTON)
              .accessibilityDescription(Res.s('contentDescriptionButtonExpandRecipients'))
            } else {
              Text(Fmt.subject(m.subject))
                .attributeModifier(TS.bodySmallSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .wordBreak(WordBreak.BREAK_ALL)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .layoutWeight(1)
        if (m.is_draft && !m.scheduled) {
          Image($r('app.media.bin'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.bin'), $r('app.color.redColor')))
            .onClick(() => this.deleteDraft(m))
        }
        if (m.is_draft && m.scheduled) {
          Text(Res.s('messageIsSending'))
            .attributeModifier(TS.bodySmallSecondary)
            .fontStyle(FontStyle.Italic)
        }
        if (this.expansion[m.uid] === Expansion.EXPANDED && !m.is_scheduled_draft && !m.is_draft) {
          Row({ space: Pad.medium }) {
            Image($r('app.media.euria'))
              .width(24)
              .height(24)
              .onClick(() => this.openEuria(m))
              .accessibilityText(Res.s('askEuriaTitle'))
            Image($r('app.media.email_action_reply'))
              .width(24)
              .height(24)
              .attributeModifier(iconTint($r('app.media.email_action_reply'), settings.primary()))
              .opacity(mailboxStore.mailbox?.permissions?.can_send_emails === false ? 0.4 : 1)
              .onClick(() => this.replyTo(m))
              .accessibilityText(Res.s('contentDescriptionIconReply'))
            Image($r('app.media.plus_actions'))
              .width(24)
              .height(24)
              .attributeModifier(iconTint($r('app.media.plus_actions'), settings.primary()))
              .onClick(() => this.openPanel([m], true))
              .accessibilityText(Res.s('buttonMore'))
          }
          .margin({ left: Pad.mini })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium })
      .onClick(() => this.tapHeader(m))

      if (this.headerOpen[m.uid] === true && this.expansion[m.uid] === Expansion.EXPANDED) {
        Column({ space: Pad.mini }) {
          this.recipientRow(Res.s('fromTitle'), m.from)
          this.recipientRow(Res.s('toTitle'), m.to)
          if ((m.cc ?? []).length > 0) {
            this.recipientRow(Res.s('ccTitle'), m.cc)
          }
          if ((m.bcc ?? []).length > 0) {
            this.recipientRow(Res.s('bccTitle'), m.bcc)
          }
          Row({ space: Pad.mini }) {
            Row() {
              Image($r('app.media.calendar'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.calendar'), $r('app.color.textSecondaryColor')))
            }
            .width(48)
            Text(Fmt.full(Fmt.parse(m.date)))
              .attributeModifier(TS.bodySmallSecondary)
          }
        }
        .padding({ left: Pad.medium, right: Pad.medium })
        .width('100%')
      }
    }
    .padding({ bottom: Pad.medium })
    .width('100%')
  }

  replyTo(m: Message): void {
    if (canReplyAll(m)) {
      this.panelMessages = [m];
      this.panelSingle = true;
      const p = new PanelActions();
      p.list = [Act.reply, Act.replyAll];
      this.panel = p;
      this.panelOpen = true;
    } else {
      ActionRunner.replyOrForward([m], 'reply');
    }
  }

  tapHeader(m: Message): void {
    if (m.is_draft && !m.scheduled) {
      const c = ComposeIntent.of('edit', m);
      c.draftResource = m.draft_resource ?? '';
      ActionRunner.openCompose(c);
      return;
    }
    if (this.messages.length > 1 || m.scheduled) {
      this.headerOpen = this.setRec(this.headerOpen, m.uid, false);
      this.expansion = this.setRec(this.expansion, m.uid,
        this.expansion[m.uid] === Expansion.EXPANDED ? Expansion.COLLAPSED : Expansion.EXPANDED);
    }
  }

  async deleteDraft(m: Message): Promise<void> {
    try {
      await mailboxStore.api().del<Object>(`https://mail.infomaniak.com${m.draft_resource}`);
      if (this.t) {
        ActionsManager.removeLocal([this.t], [m], true);
      }
      if (this.messages.length <= 1) {
        this.close();
      }
    } catch (e) {
      appState.showSnack((e as MailError).localized ? (e as MailError).localized() : Res.s('errorUnknown'));
    }
  }

  uncollapse(uid: string): void {
    const exp: Record<string, string> = {};
    let on = false;
    this.messages.forEach((m) => {
      let v = this.expansion[m.uid];
      if (m.uid === uid) {
        on = true;
      }
      if (on && v === Expansion.SUPER) {
        v = Expansion.COLLAPSED;
      } else if (on && m.uid !== uid) {
        on = false;
      }
      exp[m.uid] = v;
    });
    this.expansion = exp;
    this.superCount = {};
  }

  @Builder
  messageView(m: Message, index: number) {
    if (this.superCount[m.uid] !== undefined) {
      Stack() {
        Column()
          .width('100%')
          .height(8)
          .backgroundColor($r('app.color.backgroundCardSelectedColor'))
          .border({ width: { top: 1, bottom: 1 }, color: $r('app.color.textFieldColor') })
        Text(Res.s('superCollapsedBlock', this.superCount[m.uid]))
          .fontSize(16)
          .fontColor(settings.primary())
          .padding({ left: Pad.large, right: Pad.large, top: Pad.mini, bottom: Pad.mini })
          .constraintSize({ minHeight: 40 })
          .borderRadius(16)
          .borderWidth(1)
          .borderColor($r('app.color.textFieldColor'))
          .backgroundColor($r('app.color.backgroundCardSelectedColor'))
          .onClick(() => this.uncollapse(m.uid))
      }
      .width('100%')
      .padding({ top: Pad.mini, bottom: Pad.mini })
    } else if (this.expansion[m.uid] !== Expansion.SUPER) {
      Column() {
        this.header(m)
        if (this.expansion[m.uid] === Expansion.EXPANDED) {
          this.subHeader(m)
          MessageEuriaBanners({ message: m, state: this.euria })
          if (calendarAttachment(m)) {
            CalendarView({ message: m })
              .padding({ left: Pad.medium, right: Pad.medium })
          }
          if (notInlineAttachments(m).length > 0 || (m.st_uuid ?? '').length > 0) {
            AttachmentsView({ message: m })
          }
          if (this.loadError[m.uid] && !m.fullyDownloaded) {
            // MessageBodyView: errorLoadingMessage, .bodySmallItalicSecondary.
            Text(Res.s('errorLoadingMessage'))
              .attributeModifier(TS.bodySmallSecondary)
              .fontStyle(FontStyle.Italic)
              .padding(Pad.medium)
              .width('100%')
          } else {
            // MessageBodyView: one ShimmerView from the download until the body is laid out.
            Column() {
              if (this.rendered[m.uid] !== true) {
                ShimmerView()
              }
              Stack({ alignContent: Alignment.TopStart }) {
                if (m.fullyDownloaded) {
                  MessageBody({
                    message: m,
                    showLoading: false,
                    onRendered: () => {
                      if (this.rendered[m.uid] !== true) {
                        this.rendered = this.setRec(this.rendered, m.uid, true);
                      }
                      setTimeout(() => this.applyPendingScroll(), 50);
                    },
                    showQuotes: this.showQuotes[m.uid] === true,
                    blockRemote: this.isRemoteBlocked(m),
                    bodyOverride: this.euria.bodyFor(m.uid),
                    forceLight: !settings.shouldAdaptMailToDarkMode ||
                      this.forcedLight.includes(m.uid), // MessageBodyView.messageTheme
                    onQuotesFound: (n: number) => {
                      if (this.quotes[m.uid] !== n && (n > 0 || this.showQuotes[m.uid] !== true)) {
                        this.quotes = this.setRec(this.quotes, m.uid, Math.max(n, this.quotes[m.uid] ?? 0));
                      }
                    },
                    onMention: (t: MentionTap) => {
                      this.mentionUid = m.uid;
                      this.mention = t;
                      this.mentionShown = true;
                    }
                  })
                  // WebViewController.presentMentionMenu: an anchor just under the mention.
                  if (this.mentionUid === m.uid) {
                    Column()
                      .width(Math.max(1, this.mention.width))
                      .height(1)
                      .position({ x: this.mention.x, y: this.mention.y + this.mention.height + 4 })
                      .bindMenu(this.mentionShown, this.contactMenu(
                        { email: this.mention.email, name: this.mention.name } as Recipient
                      ),
                        { onDisappear: () => this.mentionShown = false })
                  }
                }
              }
            }
            if (m.fullyDownloaded) {
              if ((this.quotes[m.uid] ?? 0) > 0) {
                Text(this.showQuotes[m.uid] ? Res.s('messageHideQuotedText') : Res.s('messageShowQuotedText'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(settings.primary())
                  .padding(Pad.medium)
                  .width('100%')
                  .onClick(() => this.showQuotes = this.setRec(
                    this.showQuotes,
                    m.uid,
                    !(this.showQuotes[m.uid] === true)
                  ))
              }
              // MessageReactionsView (displayReactions: reactions, or reacting allowed).
              if (mailboxStore.isAvailable('emojiReaction') &&
                (this.reactionsFor(m).length > 0 || !m.emoji_reaction_not_allowed_reason)) {
                ReactionsListView({
                  reactions: this.reactionsFor(m),
                  pickerDisabled: !!m.emoji_reaction_not_allowed_reason || this.userReactions(m).length >= 5,
                  onAdd: (e: string) => this.addReaction(m, e),
                  onDisabledPicker: () => this.disabledPicker(m)
                })
                  .padding({ bottom: Pad.small })
              }
            }
          }
        }
        if (index < this.messages.length - 1) {
          Divider()
            .color($r('app.color.elementsColor'))
        }
      }
      .width('100%')
      .id(`msg_${m.uid}`)
    }
  }

  isRemoteBlocked(m: Message): boolean {
    const spam = mailboxStore.folder(m.folder_id)?.role === 'SPAM';
    return (settings.externalContent === 'askMe' || spam) &&
      this.allowRemote[m.uid] !== true &&
      m.localSafeDisplay !== true;
  }

  @Builder
  subHeader(m: Message) {
    MessageBanners({
      message: m,
      showDisplayContent: this.isRemoteBlocked(m) && hasRemoteContent(m.body?.value ?? ''),
      onDisplayContent: () => this.allowRemote = this.setRec(this.allowRemote, m.uid, true),
      onLeave: () => {
        if (this.t) {
          mainState.advance(mainState.listThreads, this.t.uid, settings.autoAdvance);
        }
      },
      onChanged: () => {
        this.messages = this.messages.map((x) => x);
      }
    })
  }

  @Builder
  tags() {
    if (this.t && (externalState(this.t.from.map((r) => r.email)).length > 0 ||
      (this.t.search_folder_name ?? '').length > 0)) {
      // ThreadTagsListView: FlowLayout(alignment: .leading, horizontalSpacing: mini)
      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center, space: { main: LengthMetrics.vp(Pad.mini) } }) {
        if (externalState(this.t.from.map((r) => r.email)).length > 0) {
          Text(externalIsUnknown() ? Res.s('unknownTag') : Res.s('externalTag'))
            .fontSize(14)
            .fontColor($r('app.color.onTagExternalColor'))
            .padding({ left: Pad.micro, right: Pad.micro, top: 2, bottom: 2 })
            .borderRadius(2)
            .backgroundColor($r('app.color.yellowColor'))
            .onClick(() => this.showExternalAlert())
        }
        // MessageFolderTag(inThreadHeader: true): the folder of a one-message search result.
        if ((this.t.search_folder_name ?? '').length > 0) {
          Text(this.t.search_folder_name)
            .attributeModifier(TS.bodySmallSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .ellipsisMode(EllipsisMode.CENTER)
            .padding({ left: Pad.micro, right: Pad.micro, top: 1, bottom: 1 })
            .borderRadius(4)
            .backgroundColor($r('app.color.textFieldColor'))
        }
      }
      .width('100%')
    }
  }

  /** Thread.isSnoozed */
  isSnoozed(): boolean {
    const t = this.t;
    return !!t && t.snooze_state === 'snoozed' && !!t.snooze_end_date && !!t.snooze_uuid;
  }

  /** SnoozedThreadHeaderView: Modify opens the snooze panel with the current date, both actions close the thread. */
  @Builder
  snoozeActions() {
    headerActionButton(Res.s('buttonModify'), () => {
      const t = this.t;
      if (!t) {
        return;
      }
      const targets = snoozeTargets([t], t.messages, false);
      const r = new ScheduleRequest();
      r.type = 'snooze';
      r.initialDate = Fmt.parse(t.snooze_end_date);
      r.isUpdating = true;
      r.onDate = async (d: Date) => {
        await performSnooze([t], targets, d);
        this.close();
      };
      mainState.showSchedule(r);
    })
    headerActionDivider()
    headerActionButton(Res.s('buttonCancelReminder'), async () => {
      const t = this.t;
      if (!t) {
        return;
      }
      const listBefore = mainState.listThreads;
      if (await performCancelSnooze([t], snoozeTargets([t], t.messages, false))) {
        mainState.advance(listBefore, t.uid, settings.autoAdvance);
      }
    })
  }

  showExternalAlert(): void {
    if (!this.t) {
      return;
    }
    const ext = externalState(this.t.from.map((r) => r.email));
    const unknown = externalIsUnknown();
    appState.ui?.showAlertDialog({
      title: unknown ? Res.s('unknownDialogTitleExpeditor') : Res.s('externalDialogTitleExpeditor'),
      message: ext.length === 1 ? Res.s('externalDialogDescriptionExpeditor', ext[0]) :
        Res.s('externalDialogDescriptionExpeditor_plural'),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      confirm: {
        value: Res.s('externalDialogConfirmButton'), fontColor: settings.primary(), action: () => {
        }
      }
    });
  }

  @Builder
  bottomBar() {
    Row() {
      Row() {
        ForEach(toolbarActions(this.messages, this.folder?.role ?? ''), (a: MailAction) => {
          Column({ space: 2 }) {
            Image(a.icon)
              .width(24)
              .height(24)
              .attributeModifier(iconTint(a.icon, $r('app.color.textPrimaryColor')))
          }
          .width(52)
          .height(56)
          .justifyContent(FlexAlign.Center)
          .opacity(
            (a.id === 'reply' || a.id === 'forward') && mailboxStore.mailbox?.permissions?.can_send_emails === false ?
              0.4 : 1
          )
          .onClick(() => {
            if (this.t) {
              this.runAction(a, this.t.messages, false);
            }
          })
          .accessibilityText(a.title)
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
      .onClick(() => {
        if (this.t) {
          this.openPanel(this.t.messages, false);
        }
      })
      .accessibilityText(Res.s('buttonMore'))
    }
    .width('100%')
    .padding({ left: Pad.medium + 8, right: Pad.medium + 8, bottom: appState.bottomInset + Pad.mini, top: Pad.mini })
  }

  @Builder
  panelSheet() {
    Scroll() {
      ActionsPanelView({
        actions: this.panel,
        title: this.panelTitle,
        canSend: mailboxStore.mailbox?.permissions?.can_send_emails !== false,
        onAction: (a: MailAction) => {
          this.panelOpen = false;
          setTimeout(() => this.runAction(a, this.panelMessages, this.panelSingle), 250);
        }
      })
    }
    .width('100%')
    .height(this.panelTitle.length > 0 ? undefined : '100%')
    .padding({ bottom: this.panelTitle.length > 0 ? appState.bottomInset + Pad.medium : 0 })
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.topBar()
          Scroll(this.scroller) {
            Column({ space: Pad.mini }) {
              Column({ space: Pad.mini }) {
                Text(Fmt.subject(this.t?.messages.length ? this.t.messages[0].subject : this.t?.subject))
                  .attributeModifier(TS.header2)
                  .width('100%')
                this.tags()
              }
              .alignItems(HorizontalAlign.Start)
              .padding({ left: Pad.medium, right: Pad.medium })
              if (this.isSnoozed()) {
                HeaderActionView({
                  icon: $r('app.media.alarm_clock_filled'),
                  message: Res.s('snoozeAlertTitle', Fmt.messageHeader(Fmt.parse(this.t?.snooze_end_date))),
                  showBottomSeparator: true,
                  shouldDisplayActions: mailboxStore.isAvailable('snooze') &&
                    (this.folder?.role === 'INBOX' || this.folder?.role === 'SNOOZED')
                }) {
                    this.snoozeActions()
                  }
              }
              ForEach(this.messages, (m: Message, i: number) => {
                this.messageView(m, i)
              }, (m: Message) => `${m.uid}_${m.fullyDownloaded}_${m.seen}_${this.expansion[m.uid]}`)
              Column()
                .height(100 + appState.bottomInset)
            }
            .width('100%')
          }
          .id('threadScroll')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .onScrollFrameBegin((offset: number, state: ScrollState) => {
            if (state === ScrollState.Scroll) {
              this.pendingScrollUid = ''; // the user scrolls: stop following the first expanded message
            }
            return { offsetRemain: offset };
          })
          .onDidScroll(() => {
            this.titleInBar = this.scroller.currentOffset().yOffset > 40;
          })
        }
        .width('100%')
        .height('100%')
        this.bottomBar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
      .bindSheet($$this.panelOpen, this.panelSheet(), {
        // The Ask Euria panel is short: fit it like the iOS floating panel.
        detents: this.panelTitle.length > 0 ? [SheetSize.FIT_CONTENT, SheetSize.FIT_CONTENT] :
          [SheetSize.MEDIUM, SheetSize.LARGE],
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.backgroundSecondaryColor')
      })
    }
    .hideTitleBar(true)
    // BottomToolbarSnackbarAvoider: snackbars sit above the floating toolbar.
    .onShown(() => appState.snackAnchor = 64)
    .onHidden(() => appState.snackAnchor = 0)
    .onBackPressed(() => {
      if (this.panelOpen) {
        this.panelOpen = false;
        return true;
      }
      return false;
    })
  }
}
