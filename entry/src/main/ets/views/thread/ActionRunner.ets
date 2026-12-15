import { Folder, Message, Recipient, Thread } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Act, ActionsManager, lastActionMessage, MailAction } from '../../data/Actions';
import { mailboxStore } from '../../data/MailboxStore';
import { repliesToNoReply } from '../../data/Reply';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { Dialogs } from '../components/Dialogs';
import { upgradePanelFor } from '../upsale/UpSalePanel';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { MAIL_HOST } from '../../api/Api';
import { ensureDir, safeName } from '../../data/AttachmentStore';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { messagePrinters } from './MessageBody';
import {
  performCancelSnooze, performSnooze, ScheduleRequest, snoozeEndDate,
  snoozeTargets
} from '../schedule/SchedulePanel';

interface ShareMailLinkResult {
  url: string;
}

/** What the compose screen is opened for (ComposeMessageIntent of the iOS app). */
export class ComposeIntent {
  mode: string = 'new'; // new | reply | replyAll | forward | edit | mailto
  message: Message | undefined = undefined;
  draftResource: string = '';
  url: string = '';
  attachments: string[] = [];
  /** Share extension (HTMLAttachable): html put before the body and a usable title for the subject. */
  sharedHtml: string = '';
  sharedTitle: string = '';
  /** ComposeMessageIntent.writeTo: the recipient with its name. */
  writeTo: Recipient | undefined = undefined;
  /** ComposeMessageIntent.replyingWithEuriaTo: the reply opens on the Euria prompt. */
  euria: boolean = false;

  static of(mode: string, message?: Message): ComposeIntent {
    const c = new ComposeIntent();
    c.mode = mode;
    c.message = message;
    return c;
  }
}

/** Parameter of the move screen. */
export class MoveRequest {
  threads: Thread[] = [];
  messages: Message[] = [];
  folder: Folder | undefined = undefined;
  single: boolean = false;
  done: () => void = () => {
  };
}

/** Shared action execution for the list, the panel and the thread toolbar (ActionsManager.performAction). */
export class ActionRunner {
  static openCompose(intent: ComposeIntent): void {
    mainState.push('compose', intent);
  }

  static replyOrForward(messages: Message[], mode: string): void {
    if (mailboxStore.mailbox?.permissions?.can_send_emails === false) {
      appState.showSnack(Res.s('snackbarAdminDisabledMessageSending'));
      return;
    }
    const m = lastActionMessage(messages);
    if (!m) {
      return;
    }
    if (mode !== 'forward' && repliesToNoReply(m, mode === 'replyAll')) {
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
              ActionRunner.openCompose(ComposeIntent.of(mode, m));
            }
          }
        ]
      });
      return;
    }
    ActionRunner.openCompose(ComposeIntent.of(mode, m));
  }

  /**
   * Runs an action. `single` = the target is one message of a conversation (message header / message panel).
   * Calls `onLeave` when the threads left the current folder (the caller closes the thread view).
   */
  static async run(a: MailAction, threads: Thread[], messages: Message[], folder: Folder | undefined,
    single: boolean, onLeave?: () => void, snoozeConfirmed: boolean = false): Promise<void> {
    // showWarningDeleteSnoozeAlert / showWarningArchiveSnoozeAlert / showWarningMoveSnoozeAlert
    if (!snoozeConfirmed && (a.id === 'delete' || a.id === 'archive' || a.id === 'openMovePanel')) {
      const pool = a.id === 'openMovePanel' ? ActionRunner.fromFolder(messages, folder) : messages;
      if (pool.some((m) => m.snooze_state === 'snoozed' && !!m.snooze_end_date && !!m.snooze_uuid)) {
        const n = single ? 1 : Math.max(threads.length, 1);
        const title = a.id === 'delete' ? 'actionDelete' : (a.id === 'archive' ? 'actionArchive' : 'actionMove');
        const desc = a.id === 'delete' ? 'snoozeDeleteConfirmAlertDescription' :
          (a.id === 'archive' ? 'snoozeArchiveConfirmAlertDescription' : 'snoozeMoveConfirmAlertDescription');
        Dialogs.confirm(Res.s(title), Res.p(desc, n, n), Res.s('buttonConfirm'), () => {
          ActionRunner.run(a, threads, messages, folder, single, onLeave, true);
        }, false);
        return;
      }
    }
    const leave = (ok: boolean) => {
      if (ok) {
        onLeave?.();
      }
    };
    switch (a.id) {
      case 'reply':
      case 'replyAll':
      case 'forward':
        ActionRunner.replyOrForward(messages, a.id);
        return;
      case 'delete':
        leave(await ActionsManager.delete(threads, single ? messages : ActionRunner.fromFolder(messages, folder),
          folder, single));
        return;
      case 'archive':
        leave(await ActionsManager.moveToRole(threads, ActionRunner.fromFolder(messages, folder), 'ARCHIVE', single));
        return;
      case 'moveToInbox':
      case 'nonSpam':
        leave(await ActionsManager.moveToRole(threads, ActionRunner.fromFolder(messages, folder), 'INBOX', single));
        return;
      case 'spam':
        leave(await ActionsManager.moveToRole(threads, ActionRunner.fromFolder(messages, folder), 'SPAM', single));
        return;
      case 'markAsRead':
        await ActionsManager.markAsSeen(threads, messages, true);
        return;
      case 'markAsUnread':
        {
          const target = single ? messages : threads.map((t) => lastActionMessage(t.messages.filter((m) =>
            m.folder_id === t.folderId || !t.folderId)) ?? t.messages[t.messages.length - 1]);
          await ActionsManager.markAsSeen(threads, target, false);
          leave(!single);
          return;
        }
      case 'star':
        {
          const target = single ? messages : threads.map((t) => lastActionMessage(t.messages) ?? t.messages[0]);
          await ActionsManager.star(threads, target, true);
          return;
        }
      case 'unstar':
        await ActionsManager.star(threads, messages, false);
        return;
      case 'openMovePanel':
        {
          const r = new MoveRequest();
          r.threads = threads;
          r.messages = ActionRunner.fromFolder(messages, folder);
          r.folder = folder;
          r.single = single;
          r.done = () => onLeave?.();
          mainState.push('move', r);
          return;
        }
      case 'snooze':
      case 'modifySnooze':
        {
          // SnoozedFloatingPanel
          const targets = snoozeTargets(threads, ActionRunner.fromFolder(messages, folder), single);
          const r = new ScheduleRequest();
          r.type = 'snooze';
          r.initialDate = a.id === 'modifySnooze' ? snoozeEndDate(threads, targets) : undefined;
          r.isUpdating = targets.length > 0 && targets.every((m) => m.snooze_state === 'snoozed');
          r.onDate = async (d: Date) => {
            const left = await performSnooze(threads, targets, d);
            if (left && folder?.role === 'INBOX') {
              onLeave?.();
            }
          };
          mainState.showSchedule(r);
          return;
        }
      case 'cancelSnooze':
        {
          const targets = snoozeTargets(threads, ActionRunner.fromFolder(messages, folder), single);
          leave(await performCancelSnooze(threads, targets));
          return;
        }
      case 'phishing':
        appState.ui?.showAlertDialog({
          title: Res.s('reportPhishingTitle'),
          message: Res.p('reportPhishingDescription', messages.length),
          autoCancel: true,
          alignment: DialogAlignment.Center,
          buttons: [
            {
              value: Res.s('buttonCancel'), fontColor: $r('app.color.textSecondaryColor'), action: () => {
              }
            },
            {
              value: Res.s('buttonConfirm'), fontColor: settings.primary(), action: async () => {
                await ActionsManager.reportPhishing(threads, ActionRunner.fromFolder(messages, folder));
                onLeave?.();
              }
            }
          ]
        });
        return;
      case 'blockList':
        {
          // getUniqueRecipients of iOS: one message per sender who isn't me, keeping a named recipient.
          const me = (mailboxStore.mailbox?.email ?? '').toLowerCase();
          const bySender: Map<string, Message> = new Map();
          messages.forEach((m) => {
            const r = m.from.length > 0 ? m.from[0] : undefined;
            const key = r?.email.toLowerCase() ?? '';
            if (!r || key === me) {
              return;
            }
            const had = bySender.get(key);
            if (!had || (!had.from[0].name && r.name)) {
              bySender.set(key, m);
            }
          });
          const targets = Array.from(bySender.values());
          if (targets.length === 0) {
            return;
          }
          const confirm = (list: Message[]) => {
            const r = list[0].from[0];
            Dialogs.confirm(list.length === 1 ? Res.s('blockExpeditorTitle', r.name ? r.name : r.email) :
              Res.s('blockMultipleExpeditorsTitle', list.length),
              list.length === 1 ? Res.s('confirmationToBlockAnExpeditorText', r.email) :
              Res.s('confirmationToBlockMultipleExpeditorsText'),
              Res.s('buttonBlockAnExpeditor'), () => ActionsManager.blockSenders(list), false);
          };
          if (targets.length > 1 && threads.length <= 1) {
            // BlockSenderView: several senders in one thread, pick the one to block.
            appState.ui?.showActionSheet({
              title: Res.s('blockAnExpeditorTitle'),
              message: '',
              autoCancel: true,
              sheets: targets.map((m) => {
                const r = m.from[0];
                const item: SheetInfo = { title: r.name ? `${r.name} (${r.email})` : r.email, action: () => confirm([m]) };
                return item;
              })
            });
          } else {
            confirm(targets);
          }
          return;
        }
      case 'shareMailLink':
        {
          // displayUpgradeIfNeeded
          const panel = upgradePanelFor();
          if (panel) {
            mainState.showUpgrade(panel);
            return;
          }
          const m = messages[0];
          if (!m) {
            return;
          }
          try {
            const r = await mailboxStore.api().post<ShareMailLinkResult>(`${MAIL_HOST}${m.resource}/share`);
            ActionRunner.shareUrl(r.url, m.subject ?? '');
          } catch (e) {
            appState.showSnack(Res.s('errorUnknown'));
          }
          return;
        }
      case 'saveThreadInkDrive':
        // ConfirmationSaveThreadInKdrive: there is no kDrive app on HarmonyOS, so the .eml files go to the system
        // share sheet (save to Files or any cloud app).
        appState.ui?.showAlertDialog({
          title: Res.s('saveMailInkDrive'),
          message: Res.s('downloadAlertDescription'),
          autoCancel: true,
          alignment: DialogAlignment.Center,
          buttons: [
            {
              value: Res.s('buttonCancel'), fontColor: settings.primary(), action: () => {
              }
            },
            {
              value: Res.s('buttonConfirm'), fontColor: settings.primary(), action: () => {
                ActionRunner.saveEml(messages);
              }
            }
          ]
        });
        return;
      case 'print':
        {
          const m = messages[0];
          if (m) {
            // Needed to be sure that the panel is dismissed before the print dialog shows.
            setTimeout(() => messagePrinters.get(m.uid)?.(), 350);
          }
          return;
        }
      default:
        mainState.push(a.id, messages);
        return;
    }
  }

  /** apiFetcher.download(messages) + shareFilesToKdrive */
  static async saveEml(messages: Message[]): Promise<void> {
    const ctx = appState.ctx;
    if (!ctx || messages.length === 0) {
      return;
    }
    try {
      const paths: string[] = [];
      for (const m of messages) {
        const dir = `${ctx.cacheDir}/eml/${m.uid.replace(/[^A-Za-z0-9@._-]/g, '_')}`;
        ensureDir(dir);
        const tmp = `${dir}/download.eml`;
        const name = await mailboxStore.api().downloadStream(`${MAIL_HOST}${m.download_resource}`, tmp);
        const path = `${dir}/${safeName(name || `${m.subject ? m.subject : 'message'}.eml`)}`;
        if (path !== tmp) {
          fs.renameSync(tmp, path);
        }
        paths.push(path);
      }
      const data = new systemShare.SharedData({ utd: utd.UniformDataType.FILE, uri: fileUri.getUriFromPath(paths[0]) });
      paths.slice(1).forEach((p) => data.addRecord({ utd: utd.UniformDataType.FILE, uri: fileUri.getUriFromPath(p) }));
      await new systemShare.ShareController(data).show(ctx, {
        previewMode: systemShare.SharePreviewMode.DETAIL,
        selectionMode: systemShare.SelectionMode.BATCH
      });
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    }
  }

  /** ShareMailLinkPanel: the system share sheet with the link. */
  static shareUrl(url: string, title: string): void {
    if (!appState.ctx) {
      return;
    }
    const data = new systemShare.SharedData({ utd: utd.UniformDataType.HYPERLINK, content: url, title: title });
    new systemShare.ShareController(data).show(appState.ctx, {
      previewMode: systemShare.SharePreviewMode.DETAIL,
      selectionMode: systemShare.SelectionMode.SINGLE
    }).catch(() => {
    });
  }

  static fromFolder(messages: Message[], folder: Folder | undefined): Message[] {
    if (!folder) {
      return messages;
    }
    const own = messages.filter((m) => m.folder_id === folder.id);
    return own.length > 0 ? own : messages;
  }
}

export { Act };
