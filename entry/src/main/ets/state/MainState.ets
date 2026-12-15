import { Thread } from '../api/Models';
import { ScheduleRequest } from './ScheduleRequest';

/** MainViewState of the iOS app: navigation stack, selected folder, side menu. */
@ObservedV2
export class MainState {
  stack: NavPathStack = new NavPathStack();
  @Trace folderId: string = '';
  @Trace drawerOpen: boolean = false;
  @Trace selectedThreadUid: string = '';
  /** Bumped to ask the list to refetch (after actions). */
  @Trace refreshToken: number = 0;
  /** Upgrade panel shown over the app ('' | 'myKSuite' | 'kSuitePro'): isShowingMyKSuiteUpgrade / isShowingKSuiteProUpgrade. */
  @Trace upgradePanel: string = '';
  @Trace upgradeOpen: boolean = false;
  /** AccountButton: the "My account" panel and the add-account onboarding. */
  @Trace accountOpen: boolean = false;
  /** MainViewState.isShowingContactCard */
  @Trace contactCardOpen: boolean = false;
  /** MainViewState.easterEgg: the Lottie file shown over the app, '' for none. */
  @Trace easterEgg: string = '';
  /** MainViewState.isShowingUpdateAvailable */
  @Trace updateAvailableOpen: boolean = false;
  @Trace addAccountOpen: boolean = false;
  /** RestoreEmailsView panel. */
  @Trace restoreOpen: boolean = false;
  /** ScheduleFloatingPanel (snooze / schedule send). */
  @Trace scheduleOpen: boolean = false;
  scheduleRequest: ScheduleRequest = new ScheduleRequest();
  /** Keyboard shortcuts on the open conversation (MessageCommands / ShortcutModifier): reply, replyAll, forward,
   * delete, print. Set by the thread screen while it is shown. */
  threadShortcut: ((id: string) => void) | undefined = undefined;
  /** Back handler of the list (leaves multi-selection); returns true when it consumed the back press. */
  onBack: (() => boolean) | undefined = undefined;

  /** The threads shown by the list, in order (auto advance). */
  listThreads: Thread[] = [];
  /** ThreadListViewModel.movingUp: the last opened thread is above the previous one. */
  movingUp: boolean = false;

  openThread(t: Thread): void {
    const oldIndex = this.listThreads.findIndex((x) => x.uid === this.selectedThreadUid);
    const newIndex = this.listThreads.findIndex((x) => x.uid === t.uid);
    if (oldIndex >= 0 && newIndex >= 0) {
      this.movingUp = newIndex < oldIndex;
    }
    this.selectedThreadUid = t.uid;
    this.stack.pushPathByName('thread', t);
  }

  showUpgrade(kind: string): void {
    this.upgradePanel = kind;
    this.upgradeOpen = true;
  }

  /**
   * ThreadListViewModel.nextThreadIfNeeded: after the open thread left the list, opens the thread chosen by the
   * auto advance setting in its place, or goes back to the list.
   */
  advance(oldThreads: Thread[], removedUid: string, mode: string): void {
    const oldIndex = oldThreads.findIndex((x) => x.uid === removedUid);
    const newThreads = oldThreads.filter((x) => x.uid !== removedUid);
    if (oldIndex < 0 || newThreads.length === 0 || mode === 'listOfThread' || this.stack.size() === 0) {
      this.selectedThreadUid = '';
      this.stack.pop();
      return;
    }
    const up = mode === 'previousThread' || (mode === 'naturalThread' && this.movingUp);
    const next = up ? newThreads[Math.max(oldIndex - 1, 0)] : newThreads[Math.min(oldIndex, newThreads.length - 1)];
    this.selectedThreadUid = next.uid;
    this.stack.replacePath({ name: 'thread', param: next }, false);
  }

  showSchedule(r: ScheduleRequest): void {
    this.scheduleRequest = r;
    this.scheduleOpen = true;
  }

  push(name: string, param?: Object): void {
    this.stack.pushPathByName(name, param ?? null);
  }
}

export const mainState: MainState = new MainState();
