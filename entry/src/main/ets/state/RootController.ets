import { hilog } from '@kit.PerformanceAnalysisKit';
import { appState } from './AppState';
import { accountManager } from '../data/AccountManager';
import { Prefs } from '../common/Prefs';
import { mailboxStore } from '../data/MailboxStore';

/** RootViewState.transitionToMainViewIfPossible of the iOS app. */
export class RootController {
  static async transitionToMainViewIfPossible(): Promise<void> {
    const account = accountManager.currentAccount();
    if (!account) {
      appState.root = 'onboarding';
      return;
    }
    if (!Prefs.bool('authorizationContactsAsked', false) || !Prefs.bool('authorizationNotificationsAsked', false)) {
      appState.root = 'authorization';
      return;
    }
    const mailbox = accountManager.currentMailbox();
    if (mailbox && mailboxStore.hasInbox(mailbox)) {
      await mailboxStore.open(mailbox);
      appState.mainGeneration++;
      appState.root = 'main';
      return;
    }
    const mailboxes = accountManager.mailboxes(account.user_id);
    if (mailboxes.length > 0 && mailboxes.every((m) => m.is_locked)) {
      appState.root = 'unavailableMailboxes';
      return;
    }
    appState.root = 'preloading';
    try {
      if (mailboxes.length === 0) {
        await accountManager.updateUser(account.user_id);
      }
      const mb = accountManager.currentMailbox();
      if (mb) {
        await mailboxStore.open(mb);
        await mailboxStore.refreshAllFolders();
        if (mailboxStore.hasInbox(mb)) {
          appState.mainGeneration++;
          appState.root = 'main';
          return;
        }
      }
      const list = accountManager.mailboxes(account.user_id);
      if (list.length > 0 && list.every((m) => m.is_locked)) {
        appState.root = 'unavailableMailboxes';
      }
    } catch (e) {
      hilog.error(0x0000, 'Root', 'preloading failed %{public}s', JSON.stringify(e));
      const code = (e as Error).message;
      if (code === 'noMailbox') {
        appState.root = 'noMailboxes';
      } else if (code === 'noToken') {
        appState.root = 'onboarding';
      }
    }
  }
}
