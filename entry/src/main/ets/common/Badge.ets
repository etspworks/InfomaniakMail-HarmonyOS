import { notificationManager } from '@kit.NotificationKit';
import { accountManager } from '../data/AccountManager';
import { mailboxStore } from '../data/MailboxStore';

/**
 * NotificationsHelper.updateUnreadCountBadge: the app icon shows the unread count of the inboxes (the shown mailbox's
 * inbox folder, the others' last known unseen count), when the app may post notifications.
 */
export class Badge {
  static unreadCount(): number {
    let total = 0;
    accountManager.allMailboxes().forEach((m) => {
      if (mailboxStore.mailbox &&
        m.mailbox_id === mailboxStore.mailbox.mailbox_id &&
        m.userId === mailboxStore.mailbox.userId) {
        total += mailboxStore.folderWithRole('INBOX')?.unread_count ?? 0;
      } else {
        total += m.unseen_messages ?? 0;
      }
    });
    return total;
  }

  static async update(): Promise<void> {
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      await notificationManager.setBadgeNumber(enabled ? Badge.unreadCount() : 0);
    } catch (e) {
    }
  }
}

/** NotificationsHelper.sendDisconnectedNotification: a notification in the background, a snackbar otherwise. */
export function sendDisconnectedNotification(inForeground: boolean, title: string, body: string,
  showSnack: (m: string) => void): void {
  if (inForeground) {
    showSnack(body);
    return;
  }
  const request: notificationManager.NotificationRequest = {
    id: 1,
    label: 'disconnected',
    notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
    content: {
      notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
      normal: { title: title, text: body }
    }
  };
  notificationManager.publish(request).catch(() => {
  });
}
