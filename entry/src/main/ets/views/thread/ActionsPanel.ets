import { localPack } from '../upsale/UpSalePanel';
import { Folder, Message, Thread } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { Act, MailAction } from '../../data/Actions';
import { mailboxStore } from '../../data/MailboxStore';

/** ActionsProvider.euriaActionsForMessage */
export function euriaActions(): MailAction[] {
  const out: MailAction[] = [];
  if (mailboxStore.isAvailable('summarize')) {
    out.push(Act.summarize);
  }
  if (mailboxStore.isAvailable('replyWithEuria')) {
    out.push(Act.replyWithEuria);
  }
  if (mailboxStore.isAvailable('translate')) {
    out.push(Act.translate);
  }
  return out;
}

/** Lists of the actions panel (ActionsProvider.floatingPanelQuickActions / floatingPanelListActions). */
export class PanelActions {
  quick: MailAction[] = [];
  list: MailAction[] = [];

  /**
   * ActionsProvider.floatingPanelQuickActions / floatingPanelListActions.
   * source: 'message' (the message header menu), 'thread' (thread toolbar) or 'threadList'.
   */
  static forMessages(messages: Message[], threads: Thread[], folder: Folder | undefined, source: string,
    darkMode: boolean, forcedLight: boolean): PanelActions {
    const p = new PanelActions();
    const role = folder?.role ?? '';
    const me = (mailboxStore.mailbox?.email ?? '').toLowerCase();
    const isDraft = messages.every((m) => m.is_draft) || role === 'DRAFT';
    const isScheduled = role === 'SCHEDULED_DRAFTS' || messages.every((m) => m.is_scheduled_draft === true);
    const threadCount = threads.length;
    if (!isDraft && !isScheduled) {
      p.quick = (source === 'message' || threadCount === 1) ? [Act.reply, Act.replyAll, Act.forward, Act.delete] :
        [Act.openMovePanel, messages.every((m) => m.seen) ? Act.markAsUnread : Act.markAsRead,
        role === 'ARCHIVE' ? Act.moveToInbox : Act.archive, Act.delete];
    }
    if (isDraft) {
      p.list = [Act.shareMailLink, Act.saveThreadInkDrive];
      return p;
    }
    let snooze: MailAction[] = [];
    if (mailboxStore.isAvailable('snooze') && (role === 'INBOX' || role === 'SNOOZED')) {
      const inFolder = messages.filter((m) => m.folder_id === folder?.id);
      if (inFolder.length > 0) {
        snooze = inFolder.every((m) => m.snooze_state === 'snoozed') ?
          [Act.modifySnooze, Act.cancelSnooze] :
          [Act.snooze];
      }
    }
    const selfThread = messages.flatMap((m) => m.from).every((f) => f.email.toLowerCase() === me);
    const spam = role === 'SPAM';
    let list: (MailAction | undefined)[] = [];
    if (messages.length === 1) {
      const m = messages[0];
      const fromMe = m.from.some((f) => f.email.toLowerCase() === me);
      const inSpam = mailboxStore.folder(m.folder_id)?.role === 'SPAM';
      const euria = mailboxStore.isAvailable('summarize') || mailboxStore.isAvailable('replyWithEuria') ||
        mailboxStore.isAvailable('translate');
      const archive = mailboxStore.folder(m.folder_id)?.role !== 'ARCHIVE';
      list = [
        isScheduled ? Act.delete : undefined,
        euria && source !== 'threadList' ? Act.showEuriaActions : undefined,
        isScheduled ? undefined : Act.openMovePanel,
        m.seen ? Act.markAsUnread : Act.markAsRead,
        fromMe ? undefined : (inSpam ? Act.nonSpam : Act.spam),
        fromMe ? undefined : Act.phishing,
        fromMe || inSpam ? undefined : Act.blockList,
        Act.shareMailLink,
        m.is_scheduled_draft ? undefined : (archive ? Act.archive : Act.moveToInbox),
        m.flagged ? Act.unstar : Act.star,
        source === 'message' ? Act.print : undefined,
        darkMode ? (forcedLight ? Act.forceDarkMode : Act.forceLightMode) : undefined,
        Act.saveThreadInkDrive
      ];
    } else if (threadCount > 1) {
      list = [
        selfThread ? undefined : (spam ? Act.nonSpam : Act.spam),
        selfThread ? undefined : Act.phishing,
        selfThread || spam ? undefined : Act.blockList,
        messages.some((m) => m.is_scheduled_draft === true) ? undefined :
          (messages.every((m) => m.flagged) ? Act.unstar : Act.star),
        Act.saveThreadInkDrive
      ];
    } else {
      list = [
        Act.openMovePanel,
        messages.every((m) => m.seen) ? Act.markAsUnread : Act.markAsRead,
        selfThread ? undefined : (spam ? Act.nonSpam : Act.spam),
        selfThread ? undefined : Act.phishing,
        selfThread || spam ? undefined : Act.blockList,
        role !== 'ARCHIVE' ? Act.archive : Act.moveToInbox,
        messages.some((m) => m.flagged) ? Act.unstar : Act.star,
        Act.saveThreadInkDrive
      ];
    }
    p.list = snooze.concat(list.filter((a) => a !== undefined) as MailAction[]);
    return p;
  }
}

/** ActionsView of the iOS app (content of the floating panel). */
@ComponentV2
export struct ActionsPanelView {
  @Param actions: PanelActions = new PanelActions();
  @Param canSend: boolean = true;
  @Event onAction: (a: MailAction) => void = () => {
  };

  /** mailFloatingPanel title ('' = none). */
  @Param title: string = '';

  badge(a: MailAction): string {
    if (a.id !== 'shareMailLink' && a.id !== 'replyWithEuria') {
      return '';
    }
    const p = localPack();
    if (p === 'kSuiteFree' || p === 'starterPack') {
      return 'kSuitePro';
    }
    return p === 'myKSuiteFree' ? 'myKSuite' : '';
  }

  build() {
    Column() {
      if (this.title.length > 0) {
        Text(this.title)
          .attributeModifier(TS.header3)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: Pad.mini, bottom: Pad.mini })
      }
      if (this.actions.quick.length > 0) {
        Row() {
          ForEach(this.actions.quick, (a: MailAction) => {
            Column({ space: Pad.mini }) {
              Stack() {
                Image(a.icon)
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint(a.icon, settings.primary()))
              }
              .width(56)
              .height(56)
              .borderRadius(16)
              .backgroundColor(settings.secondary())
              Text(a.shortTitle)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(settings.primary())
                .maxLines(2)
                .textAlign(TextAlign.Center)
            }
            .layoutWeight(1)
            .opacity((a.id === 'reply' || a.id === 'replyAll' || a.id === 'forward') && !this.canSend ? 0.4 : 1)
            .onClick(() => this.onAction(a))
            .accessibilityText(a.title)
          }, (a: MailAction) => a.id)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .padding({ left: Pad.medium, right: Pad.medium, bottom: Pad.mini })
      }
      ForEach(this.actions.list, (a: MailAction, i: number) => {
        Column() {
          if (i > 0) {
            Divider()
              .color($r('app.color.elementsColor'))
          }
          Row({ space: Pad.medium }) {
            Image(a.icon)
              .width(24)
              .height(24)
              .attributeModifier(iconTint(a.icon, settings.primary()))
            Text(a.title)
              .attributeModifier(TS.body)
              .layoutWeight(1)
            // ActionButtonLabel.badgeType
            if (this.badge(a) === 'myKSuite') {
              Row() {
                Image($r('app.media.mks_plus_logo'))
                  .height(16)
                  .objectFit(ImageFit.Contain)
              }
              .padding({ left: Pad.mini, right: Pad.mini, top: 4, bottom: 4 })
              .borderRadius(20)
              .backgroundColor($r('app.color.myKSuiteBackgroundColor'))
            } else if (this.badge(a) === 'kSuitePro') {
              Text(Res.s('ks_kSuiteUpgradeButton'))
                .fontSize(10)
                .fontColor(settings.primary())
                .padding({ left: Pad.mini, right: Pad.mini, top: 6, bottom: 6 })
                .borderRadius(20)
                .backgroundColor($r('app.color.myKSuiteBackgroundColor'))
            }
          }
          .width('100%')
          .padding({ top: Pad.medium, bottom: Pad.medium })
        }
        .padding({ left: Pad.medium + 4, right: Pad.medium + 4 })
        .onClick(() => this.onAction(a))
        .accessibilityText(a.title)
      }, (a: MailAction) => a.id)
    }
    .width('100%')
    .padding({ top: Pad.mini, bottom: Pad.large })
  }
}
