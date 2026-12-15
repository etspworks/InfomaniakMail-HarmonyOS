import { RootController } from '../state/RootController';
import { appState } from '../state/AppState';
import { accountManager } from '../data/AccountManager';
import { mailboxStore } from '../data/MailboxStore';
import { Prefs } from '../common/Prefs';
import { TokenStore } from '../api/TokenStore';

/** PreloadingView: splash shown while the app loads its account. */
@ComponentV2
export struct PreloadingView {
  aboutToAppear(): void {
    this.preload();
  }

  private async preload(): Promise<void> {
    if (Prefs.num('appLaunchCounter', 0) === 0) {
      // First launch: tokens left in the keystore by a previous install are removed.
      TokenStore.all().forEach((t) => TokenStore.remove(t.user_id));
      Prefs.set('appLaunchCounter', 1);
      appState.root = 'onboarding';
      return;
    }
    Prefs.set('appLaunchCounter', Prefs.num('appLaunchCounter', 0) + 1);
    const account = accountManager.currentAccount();
    if (!account) {
      appState.root = 'onboarding';
      return;
    }
    try {
      const mb = accountManager.currentMailbox();
      if (mb) {
        if (!accountManager.user(account.user_id)) {
          await accountManager.updateUser(account.user_id);
        }
        await mailboxStore.open(mb);
        if (!mailboxStore.folderWithRole('INBOX')) {
          await mailboxStore.refreshAllFolders();
        }
        await RootController.transitionToMainViewIfPossible();
        return;
      }
      await accountManager.updateUser(account.user_id);
      const m2 = accountManager.currentMailbox();
      if (m2) {
        await mailboxStore.open(m2);
        await mailboxStore.refreshAllFolders();
      }
      await RootController.transitionToMainViewIfPossible();
    } catch (e) {
      if ((e as Error).message === 'noMailbox') {
        appState.root = 'noMailboxes';
      } else if (accountManager.currentMailbox() && mailboxStore.folderWithRole('INBOX')) {
        await RootController.transitionToMainViewIfPossible();
      } else {
        appState.root = 'onboarding';
      }
    }
  }

  build() {
    Stack() {
      Column({ space: 24 }) {
        Image($r('app.media.splashscreen_mail'))
          .width(204)
          .height(204)
          .objectFit(ImageFit.Contain)
        LoadingProgress()
          .width(32)
          .height(32)
          .color($r('app.color.textSecondaryColor'))
      }
      .margin({ bottom: 54 })

      Image($r('app.media.splashscreen_infomaniak'))
        .width(178)
        .objectFit(ImageFit.Contain)
        .position({ x: '50%', bottom: appState.bottomInset + 16 })
        .translate({ x: -89 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundBlueNavBarColor'))
  }
}
