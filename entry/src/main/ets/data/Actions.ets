import { settings } from '../common/Settings';
import { Folder, Message, Thread, UndoResponse } from '../api/Models';
import { MAIL_API, MAIL_HOST, MailError } from '../api/Api';
import { Res } from '../common/Res';
import { appState } from '../state/AppState';
import { mailboxStore } from './MailboxStore';
import { folderName } from '../views/main/ThreadListView';

/** Action of the iOS app (Action+List.swift): id, title, icon, swipe tint. */
export class MailAction {
  id: string;
  titleKey: string;
  shortTitleKey: string;
  icon: Resource;
  tint: Resource | undefined;

  constructor(id: string, titleKey: string, icon: Resource, tint?: Resource, shortTitleKey?: string) {
    this.id = id;
    this.titleKey = titleKey;
    this.icon = icon;
    this.tint = tint;
    this.shortTitleKey = shortTitleKey ?? titleKey;
  }

  get title(): string {
    return Res.s(this.titleKey);
  }

  get shortTitle(): string {
    return Res.s(this.shortTitleKey);
  }
}

export class Act {
  static delete = new MailAction('delete', 'actionDelete', $r('app.media.bin'), $r('app.color.swipeDeleteColor'));
  static reply = new MailAction('reply', 'actionReply', $r('app.media.email_action_reply'));
  static replyAll = new MailAction('replyAll', 'actionReplyAll', $r('app.media.email_action_reply_to_all'));
  static archive = new MailAction(
    'archive',
    'actionArchive',
    $r('app.media.archives'),
    $r('app.color.swipeArchiveColor')
  );
  static forward = new MailAction('forward', 'actionForward', $r('app.media.email_action_forward'));
  static markAsRead = new MailAction('markAsRead', 'actionMarkAsRead', $r('app.media.envelope_open'),
    $r('app.color.swipeReadColor'), 'actionShortMarkAsRead');
  static markAsUnread = new MailAction('markAsUnread', 'actionMarkAsUnread', $r('app.media.envelope'),
    $r('app.color.swipeReadColor'), 'actionShortMarkAsUnread');
  static openMovePanel = new MailAction('openMovePanel', 'actionMove', $r('app.media.email_action_send'),
    $r('app.color.swipeMoveColor'));
  static star = new MailAction(
    'star',
    'actionStar',
    $r('app.media.star'),
    $r('app.color.swipeFavoriteColor'),
    'actionShortStar'
  );
  static unstar = new MailAction('unstar', 'actionUnstar', $r('app.media.unstar'), $r('app.color.swipeFavoriteColor'),
    'actionShortStar');
  static print = new MailAction('print', 'actionPrint', $r('app.media.print_text'));
  static spam = new MailAction(
    'spam',
    'actionSpam',
    $r('app.media.spam'),
    $r('app.color.swipeSpamColor'),
    'actionShortSpam'
  );
  static nonSpam = new MailAction('nonSpam', 'actionNonSpam', $r('app.media.spam'), $r('app.color.swipeSpamColor'));
  static blockList = new MailAction('blockList', 'actionBlockSender', $r('app.media.block_user'));
  static phishing = new MailAction('phishing', 'actionPhishing', $r('app.media.phishing'));
  static moveToInbox = new MailAction('moveToInbox', 'actionMoveToInbox', $r('app.media.drawer_download'));
  static noAction = new MailAction('noAction', 'settingsSwipeActionNone', $r('app.media.duplicate'));
  static quickActionPanel = new MailAction('quickActionPanel', 'settingsSwipeActionQuickActionsMenu',
    $r('app.media.navigation_menu'), $r('app.color.swipeQuickActionColor'));
  static snooze = new MailAction(
    'snooze',
    'actionSnooze',
    $r('app.media.alarm_clock'),
    $r('app.color.swipeSnoozeColor')
  );
  static modifySnooze = new MailAction('modifySnooze', 'actionModifySnooze', $r('app.media.alarm_clock'));
  static cancelSnooze = new MailAction('cancelSnooze', 'actionCancelSnooze', $r('app.media.circle_cross'));
  static summarize = new MailAction('summarize', 'actionSummarize', $r('app.media.paragraph_shorten'));
  static translate = new MailAction('translateMessage', 'buttonTranslate', $r('app.media.translate'));
  static showEuriaActions = new MailAction('showEuriaActions', 'askEuriaTitle', $r('app.media.euria'));
  static replyWithEuria = new MailAction('replyWithEuria', 'actionReply', $r('app.media.magic_bubble'));
  static shareMailLink = new MailAction('shareMailLink', 'shareEmail', $r('app.media.email_action_share'));
  static saveThreadInkDrive = new MailAction('saveThreadInkDrive', 'saveMailInkDrive', $r('app.media.kdrive_logo'));
  static forceLightMode = new MailAction('forceLightMode', 'actionViewInLight', $r('app.media.view_in_light'));
  static forceDarkMode = new MailAction('forceDarkMode', 'actionViewInDark', $r('app.media.view_in_light'));
  static reportDisplayProblem = new MailAction(
    'reportDisplayProblem',
    'actionReportDisplayProblem',
    $r('app.media.feedbacks')
  );

  static byId(id: string): MailAction {
    const all: MailAction[] = [Act.delete, Act.reply, Act.replyAll, Act.archive, Act.forward, Act.markAsRead,
    Act.markAsUnread, Act.openMovePanel, Act.star, Act.unstar, Act.spam, Act.nonSpam, Act.blockList, Act.phishing,
    Act.moveToInbox, Act.noAction, Act.quickActionPanel, Act.snooze, Act.modifySnooze, Act.cancelSnooze];
    return all.find((a) => a.id === id) ?? Act.noAction;
  }

  /** Swipe settings use the iOS raw values (`readUnreadAction`, `deleteAction`, ...). */
  static fromSwipeSetting(v: string): MailAction {
    const map: Record<string, MailAction> = {
      'deleteAction': Act.delete, 'delete': Act.delete,
      'archiveAction': Act.archive, 'archive': Act.archive,
      'readUnreadAction': Act.markAsRead, 'markAsRead': Act.markAsRead,
      'moveAction': Act.openMovePanel, 'openMovePanel': Act.openMovePanel,
      'favoriteAction': Act.star, 'star': Act.star,
      'postPoneAction': Act.snooze, 'snooze': Act.snooze,
      'spamAction': Act.spam, 'spam': Act.spam,
      'quickActionPanel': Act.quickActionPanel, 'swipeQuickAction': Act.quickActionPanel,
      'noAction': Act.noAction, 'none': Act.noAction
    };
    return map[v] ?? Act.noAction;
  }
}

export const PERMANENT_DELETE_ROLES: string[] = ['TRASH', 'SPAM', 'DRAFT', 'SCHEDULED_DRAFTS'];

/** Messages of a thread belonging to its folder (fromFolderOrSearch). */
export function messagesInFolder(t: Thread): Message[] {
  const own = t.messages.filter((m) => m.folder_id === t.folderId);
  return own.length > 0 ? own : t.messages;
}

/** lastMessageToExecuteAction: last non-draft message, preferably not from me. */
export function lastActionMessage(messages: Message[]): Message | undefined {
  const me = (mailboxStore.mailbox?.email ?? '').toLowerCase();
  let any: Message | undefined;
  let notMe: Message | undefined;
  messages.forEach((m) => {
    if (!m.is_draft) {
      any = m;
      if (!m.from.some((f) => f.email.toLowerCase() === me)) {
        notMe = m;
      }
    }
  });
  return notMe ?? any ?? (messages.length > 0 ? messages[messages.length - 1] : undefined);
}

function err(e: Object): void {
  const m = e as MailError;
  appState.showSnack(m.localized ? m.localized() : Res.s('errorUnknown'));
}

/** ActionsManager of the iOS app (server calls + local cache update + snackbars). */
export class ActionsManager {
  static uids(messages: Message[]): string[] {
    return Array.from(new Set(messages.map((m) => m.uid)));
  }

  static api(): string {
    return `${MAIL_API}/mail/${mailboxStore.uuid}`;
  }

  /** Updates the cached threads containing these messages. */
  static updateLocal(threads: Thread[], change: (m: Message) => void): void {
    threads.forEach((t) => {
      t.messages.forEach((m) => change(m));
      t.unseen_messages = t.messages.filter((m) => !m.seen).length;
      t.flagged = t.messages.some((m) => m.flagged);
      mailboxStore.updateThread(t);
    });
  }

  static async markAsSeen(threads: Thread[], messages: Message[], seen: boolean): Promise<void> {
    try {
      await mailboxStore.api().post<Object>(`${ActionsManager.api()}/message/${seen ? 'seen' : 'unseen'}`,
        { 'uids': ActionsManager.uids(messages) } as Record<string, string[]>);
      const set = new Set(ActionsManager.uids(messages));
      ActionsManager.updateLocal(threads, (m) => {
        if (set.has(m.uid)) {
          m.seen = seen;
        }
      });
      ActionsManager.refreshUnread(threads);
    } catch (e) {
      err(e as Object);
    }
  }

  static refreshUnread(threads: Thread[]): void {
    const ids = new Set(threads.map((t) => t.folderId ?? ''));
    ids.forEach((id) => {
      if (id) {
        const count = mailboxStore.cachedThreads(id).filter((t) => t.unseen_messages > 0).length;
        mailboxStore.setUnread(id, count);
      }
    });
  }

  static async star(threads: Thread[], messages: Message[], starred: boolean): Promise<void> {
    try {
      await mailboxStore.api().post<Object>(`${ActionsManager.api()}/message/${starred ? 'star' : 'unstar'}`,
        { 'uids': ActionsManager.uids(messages) } as Record<string, string[]>);
      const set = new Set(ActionsManager.uids(messages));
      ActionsManager.updateLocal(threads, (m) => {
        if (set.has(m.uid)) {
          m.flagged = starred;
        }
      });
    } catch (e) {
      err(e as Object);
    }
  }

  private static moveSnack(threads: Thread[], messages: Message[], dest: Folder, single: boolean): string {
    const spam = dest.role === 'SPAM';
    if (single) {
      return spam ? Res.s('snackbarMessageMovedToSpam') : Res.s('snackbarMessageMoved', folderName(dest));
    }
    if (threads.length <= 1) {
      return spam ? Res.s('snackbarThreadMovedToSpam') : Res.s('snackbarThreadMoved', folderName(dest));
    }
    return spam ? Res.s('snackbarThreadMovedToSpam_plural') : Res.s('snackbarThreadMoved_plural', folderName(dest));
  }

  /** Moves with the cancellable snackbar (performCancelableMove). */
  static async move(threads: Thread[], messages: Message[], dest: Folder, single: boolean = false,
    spamReport: boolean = false): Promise<boolean> {
    try {
      const body: Record<string, Object> = { 'uids': ActionsManager.uids(messages) };
      let res: UndoResponse;
      if (spamReport) {
        res = await mailboxStore.api().post<UndoResponse>(`${ActionsManager.api()}/message/spam`, body);
      } else {
        body['to'] = dest.id;
        res = await mailboxStore.api().post<UndoResponse>(`${ActionsManager.api()}/message/move`, body);
      }
      ActionsManager.removeLocal(threads, messages, single);
      appState.showSnack(ActionsManager.moveSnack(threads, messages, dest, single), Res.s('buttonCancel'), () => {
        ActionsManager.undo(res.undo_resource, threads);
      });
      mailboxStore.refreshAllFolders().catch(() => {
      });
      return true;
    } catch (e) {
      err(e as Object);
      return false;
    }
  }

  static removeLocal(threads: Thread[], messages: Message[], single: boolean): void {
    const set = new Set(ActionsManager.uids(messages));
    threads.forEach((t) => {
      if (!t.folderId) {
        return;
      }
      const left = t.messages.filter((m) => !set.has(m.uid));
      if (!single || left.length === 0 || left.every((m) => m.folder_id !== t.folderId)) {
        mailboxStore.removeThreads(t.folderId, [t.uid]);
      } else {
        t.messages = left;
        t.unseen_messages = left.filter((m) => !m.seen).length;
        mailboxStore.updateThread(t);
      }
    });
    ActionsManager.refreshUnread(threads);
  }

  static async undo(resource: string, threads: Thread[]): Promise<void> {
    if (!resource) {
      return;
    }
    try {
      await mailboxStore.api().post<Object>(`${MAIL_HOST}${resource}`);
      appState.showSnack(Res.s('snackbarMoveCancelled'));
      threads.forEach((t) => {
        if (t.folderId) {
          mailboxStore.storeThreads(t.folderId, [t], false);
        }
      });
      mailboxStore.refreshAllFolders().catch(() => {
      });
      // The restored messages come back with new uids; acting on the cached ones again fails.
      for (const id of new Set(threads.map((t) => t.folderId ?? ''))) {
        const f = mailboxStore.folder(id);
        if (f) {
          mailboxStore.fetchThreads(f, 0, 'all').then((r) => mailboxStore.storeThreads(f.id, r.threads ?? [], true))
            .catch(() => {
            });
        }
      }
    } catch (e) {
      err(e as Object);
    }
  }

  static async moveToRole(
    threads: Thread[],
    messages: Message[],
    role: string,
    single: boolean = false
  ): Promise<boolean> {
    const f = mailboxStore.folderWithRole(role);
    if (!f) {
      appState.showSnack(Res.s('errorUnknown'));
      return false;
    }
    return ActionsManager.move(threads, messages, f, single, role === 'SPAM');
  }

  /**
   * performDelete: permanent deletion in Trash, Spam and the draft folders (Trash and Spam warn first),
   * otherwise move to Trash.
   */
  static async delete(threads: Thread[], messages: Message[], folder: Folder | undefined, single: boolean = false,
    confirmed: boolean = false): Promise<boolean> {
    if (folder && PERMANENT_DELETE_ROLES.includes(folder.role ?? '')) {
      const warn = folder.role !== 'DRAFT' && folder.role !== 'SCHEDULED_DRAFTS';
      if (warn && !confirmed) {
        return new Promise<boolean>((resolve) => {
          const n = threads.length;
          appState.ui?.showAlertDialog({
            title: single ? Res.p('messageDeletionConfirmationAlertTitle', 1, 1) :
              Res.p('threadListDeletionConfirmationAlertTitle', n, n),
            message: Res.p('threadListDeletionConfirmationAlertDescription', n),
            autoCancel: true,
            alignment: DialogAlignment.Center,
            buttons: [
              { value: Res.s('buttonCancel'), fontColor: settings.primary(), action: () => resolve(false) },
              {
                value: Res.s('buttonConfirm'), fontColor: settings.primary(), action: async () => {
                  resolve(await ActionsManager.delete(threads, messages, folder, single, true));
                }
              }
            ],
            cancel: () => resolve(false)
          });
        });
      }
      try {
        await mailboxStore.api().post<Object>(`${ActionsManager.api()}/message/delete`,
          { 'uids': ActionsManager.uids(messages) } as Record<string, string[]>);
        ActionsManager.removeLocal(threads, messages, single);
        appState.showSnack(single ? Res.s('snackbarMessageDeletedPermanently') :
          Res.p('snackbarThreadDeletedPermanently', threads.length));
        mailboxStore.refreshAllFolders().catch(() => {
        });
        return true;
      } catch (e) {
        err(e as Object);
        return false;
      }
    }
    return ActionsManager.moveToRole(threads, messages, 'TRASH', single);
  }

  /** The .block action of iOS: blacklists the sender of each message. */
  static async blockSenders(messages: Message[]): Promise<void> {
    try {
      for (const m of messages) {
        await mailboxStore.api().post<Object>(`${MAIL_HOST}${m.resource}/blacklist`);
      }
      appState.showSnack(Res.p('snackbarSenderBlacklisted', messages.length));
    } catch (e) {
      err(e as Object);
    }
  }

  static async reportPhishing(threads: Thread[], messages: Message[]): Promise<void> {
    try {
      let reported = true;
      for (const m of messages) {
        reported = await mailboxStore.api()
          .post<boolean>(`${MAIL_HOST}${m.resource}/report`, { 'type': 'phishing' } as Record<string, string>) &&
          reported;
      }
      if (!reported) {
        appState.showSnack(Res.s('snackbarReportPhishingError'));
        return;
      }
      appState.showSnack(Res.s('snackbarReportPhishingConfirmation'));
      const spam = mailboxStore.folderWithRole('SPAM');
      if (spam && threads.every((t) => t.folderId !== spam.id)) {
        await mailboxStore.api().post<UndoResponse>(`${ActionsManager.api()}/message/move`,
          { 'uids': ActionsManager.uids(messages), 'to': spam.id } as Record<string, Object>);
        ActionsManager.removeLocal(threads, messages, false);
      }
    } catch (e) {
      err(e as Object);
    }
  }
}
