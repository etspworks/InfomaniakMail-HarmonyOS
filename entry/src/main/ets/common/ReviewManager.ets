import { common } from '@kit.AbilityKit';
import { commentManager } from '@kit.AppGalleryKit';
import { Prefs } from './Prefs';

const ACTION_BEFORE_FIRST_REVIEW = 50; // MailTargetAssembly: ReviewManager(actionBeforeFirstReview: 50)
const KEY_ACTIONS = 'actionUntilReview';
const KEY_STATE = 'appReview';

/** InfomaniakCore ReviewManager: counts the app openings and says when to ask for a review. */
export class ReviewManager {
  private static actions(): number {
    return Prefs.num(KEY_ACTIONS, ACTION_BEFORE_FIRST_REVIEW);
  }

  /** UserAccountScene.willEnterForeground (outside onboarding / preloading). */
  static decreaseActionUntilReview(): void {
    if (Prefs.str(KEY_STATE, 'none') === 'readyForReview') {
      return;
    }
    Prefs.set(KEY_ACTIONS, ReviewManager.actions() - 1);
  }

  static shouldRequestReview(): boolean {
    const state = Prefs.str(KEY_STATE, 'none');
    if (state === 'readyForReview') {
      return false;
    }
    if (ReviewManager.actions() <= 0) {
      Prefs.set(KEY_ACTIONS, ACTION_BEFORE_FIRST_REVIEW);
      return true;
    }
    return false;
  }

  /** requestReview: SKStoreReviewController -> the AppGallery in-app review dialog. */
  static requestReview(ctx: common.UIAbilityContext | undefined): void {
    Prefs.set(KEY_STATE, 'readyForReview');
    if (!ctx) {
      return;
    }
    try {
      commentManager.showCommentDialog(ctx).catch(() => {
      });
    } catch (e) {
      // not available (no AppGallery account signed in): nothing to show, like SKStoreReviewController
    }
  }

  static dislike(): void {
    Prefs.set(KEY_STATE, 'feedback');
  }
}
