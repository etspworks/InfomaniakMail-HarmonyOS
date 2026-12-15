import { WorkSchedulerExtensionAbility, workScheduler } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Api, MAIL_API } from '../api/Api';
import { Mailbox } from '../api/Models';
import { TokenStore } from '../api/TokenStore';

/**
 * RefreshAppBackgroundTask (BGAppRefreshTask): while the app is away the system wakes this deferred task now and then;
 * it reads the unseen count of every mailbox of every account and puts the total on the app icon
 * (NotificationsHelper.updateUnreadCountBadge).
 */
export default class RefreshWorkAbility extends WorkSchedulerExtensionAbility {
  onWorkStart(work: workScheduler.WorkInfo): void {
    RefreshWorkAbility.refreshBadge().catch(() => {
    });
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
  }

  static async refreshBadge(): Promise<void> {
    const tokens = TokenStore.all();
    if (tokens.length === 0) {
      return;
    }
    let total = 0;
    for (const t of tokens) {
      try {
        const mailboxes = await new Api(t).get<Mailbox[]>(`${MAIL_API}/mailbox?with=unseen`);
        mailboxes.forEach((m) => total += m.unseen_messages ?? 0);
      } catch (e) {
        hilog.warn(0x0000, 'RefreshWork', 'unseen %{public}s', JSON.stringify(e));
      }
    }
    if (await notificationManager.isNotificationEnabled()) {
      await notificationManager.setBadgeNumber(total);
    }
  }
}

/** RefreshAppBackgroundTask.scheduleForBackgroundLaunchIfNeeded: one repeating deferred task (system minimum cycle). */
export function scheduleBackgroundRefresh(bundleName: string): void {
  const info: workScheduler.WorkInfo = {
    workId: 1,
    bundleName: bundleName,
    abilityName: 'RefreshWorkAbility',
    networkType: workScheduler.NetworkType.NETWORK_TYPE_ANY,
    isRepeat: true,
    repeatCycleTime: 2 * 60 * 60 * 1000,
    isPersisted: true
  };
  try {
    workScheduler.stopWork(info, false);
  } catch (e) {
  }
  try {
    workScheduler.startWork(info);
  } catch (e) {
    hilog.warn(0x0000, 'RefreshWork', 'startWork %{public}s', JSON.stringify(e));
  }
}
