import { pushCommon, RemoteNotificationExtensionAbility } from '@kit.PushKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { Api, MAIL_API, MAIL_HOST } from '../api/Api';
import { Mailbox, Message, Recipient } from '../api/Models';
import { TokenStore } from '../api/TokenStore';
import { Prefs } from '../common/Prefs';

interface NotificationPayload {
  userId?: number;
  mailboxId?: number;
  messageUid?: string;
}

interface FolderRef {
  id: string;
  role?: string;
}

/**
 * MailNotificationServiceExtension (NotificationService.didReceive): the pushed new-mail notification is completed
 * here before it shows. Base: "New email"; with the mailbox known: its address as title; with the message fetched:
 * the senders as title, the subject and the preview as text. A tap opens the conversation (wantAgent parameters, read
 * by EntryAbility like NotificationCenterDelegate.handleMailAction).
 */
export default class RemoteNotificationExtAbility extends RemoteNotificationExtensionAbility {
  private ctx(): common.Context {
    return this.context as Object as common.Context;
  }

  private str(name: string, def: string): string {
    try {
      return this.ctx().resourceManager.getStringByNameSync(name);
    } catch (e) {
      return def;
    }
  }

  async onReceiveMessage(info: pushCommon.RemoteNotificationInfo): Promise<pushCommon.RemoteNotificationContent> {
    Prefs.init(this.ctx());
    // prepareBaseEmptyMessageNotification
    const content: pushCommon.RemoteNotificationContent = { text: this.str('notificationNewEmail', 'New email') };
    let payload: NotificationPayload = {};
    try {
      const raw = JSON.parse(info.data) as Record<string, Object>;
      const extra = raw['extraData'];
      payload = (typeof extra === 'string' ? JSON.parse(extra) : (extra ?? raw)) as NotificationPayload;
    } catch (e) {
      hilog.warn(0x0000, 'Push', 'payload %{public}s', JSON.stringify(e));
    }
    const token = payload.userId !== undefined ? TokenStore.tokenFor(Number(payload.userId)) : undefined;
    if (!token || payload.mailboxId === undefined) {
      return content; // mailboxNotFound
    }
    const api = new Api(token);
    try {
      const mailboxes = await api.get<Mailbox[]>(`${MAIL_API}/mailbox`);
      const mailbox = mailboxes.find((m) => m.mailbox_id === Number(payload.mailboxId));
      if (!mailbox) {
        return content;
      }
      // prepareEmptyMessageNotification
      content.title = mailbox.email_idn ?? mailbox.email;
      const params: Record<string, Object> = {};
      params['userId'] = Number(payload.userId);
      params['mailboxId'] = Number(payload.mailboxId);
      content.wantAgent = { abilityName: 'EntryAbility', parameters: params };
      const uid = payload.messageUid ?? '';
      if (uid.length === 0) {
        return content; // messageNotFound
      }
      const folders = await api.get<FolderRef[]>(`${MAIL_API}/mail/${mailbox.uuid}/folder`);
      const inbox = folders.find((f) => f.role === 'INBOX');
      const shortUid = uid.split('@')[0];
      const folderId = uid.includes('@') ? uid.split('@')[1] : (inbox?.id ?? '');
      const m = await api.get<Message>(
        `${MAIL_HOST}/api/mail/${mailbox.uuid}/folder/${folderId}/message/${shortUid}?prefered_format=html`);
      // generateNotificationFor
      content.title = m.from && m.from.length > 0 ? m.from.map((r: Recipient) => r.name || r.email).join(',') :
        this.str('unknownRecipientTitle', '');
      const subject = m.subject && m.subject.length > 0 ? m.subject : this.str('noSubjectTitle', '');
      content.text = `${subject}\n${m.preview ?? ''}`.trim();
      params['messageUid'] = uid;
      content.wantAgent = { abilityName: 'EntryAbility', parameters: params };
    } catch (e) {
      hilog.warn(0x0000, 'Push', 'fetch failed %{public}s', JSON.stringify(e));
    }
    return content;
  }

  onDestroy(): void {
  }
}
