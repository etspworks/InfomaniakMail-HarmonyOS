import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { Res } from '../../common/Res';
import { Prefs } from '../../common/Prefs';
import { appState } from '../../state/AppState';
import { SlideInfo, WaveView, BigButton } from './OnboardingView';
import { RootController } from '../../state/RootController';
import { mailboxStore } from '../../data/MailboxStore';
import { accountManager } from '../../data/AccountManager';

/** AuthorizationView: the contacts then notifications permission slides shown after login. */
@ComponentV2
export struct AuthorizationView {
  @Local selected: number = 0;
  private slides: SlideInfo[] = [
    new SlideInfo($r('app.media.onboarding_background_1'), $r('app.media.authorization_contact'), '', 0, 0,
      Res.s('onBoardingContactsTitle'), Res.s('onBoardingContactsDescription')),
    new SlideInfo($r('app.media.onboarding_background_2'), $r('app.media.authorization_notification'), '', 0, 0,
      Res.s('onBoardingNotificationsTitle'), Res.s('onBoardingNotificationsDescription'))
  ];

  aboutToAppear(): void {
    this.fetchFirstMessagesInBackground();
  }

  private async fetchFirstMessagesInBackground(): Promise<void> {
    const mb = accountManager.currentMailbox();
    if (!mb) {
      return;
    }
    try {
      await mailboxStore.open(mb);
      await mailboxStore.refreshAllFolders();
      const inbox = mailboxStore.folderWithRole('INBOX');
      if (inbox && mailboxStore.cachedThreads(inbox.id).length === 0) {
        const r = await mailboxStore.fetchThreads(inbox, 0, 'all');
        mailboxStore.storeThreads(inbox.id, r.threads ?? [], true);
      }
    } catch (e) {
      // like iOS: try? and ignore
    }
  }

  private async next(): Promise<void> {
    const ctx = appState.ctx as common.UIAbilityContext;
    if (this.selected === 0) {
      try {
        const perms: Permissions[] = ['ohos.permission.READ_CONTACTS'];
        await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(ctx, perms);
      } catch (e) {
        // permission not available
      }
      Prefs.set('authorizationContactsAsked', true);
      this.selected = 1;
    } else {
      try {
        await notificationManager.requestEnableNotification(ctx);
      } catch (e) {
        // refused
      }
      Prefs.set('authorizationNotificationsAsked', true);
      await RootController.transitionToMainViewIfPossible();
    }
  }

  @Builder
  bottomButtons() {
    Column() {
      BigButton({
        title: Res.s('contentDescriptionButtonNext'), action: () => {
          this.next();
        }
      })
    }
    .padding({ left: 24, right: 24, top: 12 })
  }

  build() {
    WaveView({
      slides: this.slides,
      selected: this.selected,
      scrollEnabled: false,
      pageIndicatorHidden: true,
      bottom: () => {
        this.bottomButtons()
      }
    })
  }
}
