import { appState } from '../state/AppState';
import { mainState } from '../state/MainState';
import { OnboardingScreen } from '../views/onboarding/Onboarding';
import { AuthorizationView } from '../views/onboarding/AuthorizationView';
import { PreloadingView } from '../views/PreloadingView';
import { MainView } from '../views/main/MainView';
import { SnackbarView } from '../views/components/Snackbar';
import { appLock } from '../common/AppLock';
import { LockedAppView } from '../views/LockedAppView';
import { UpdateRequiredView } from '../views/UpdateRequiredView';
import { NoMailboxView, UnavailableMailboxesView } from '../views/NoMailboxView';

@Entry
@ComponentV2
struct Index {
  onBackPress(): boolean {
    if (appLock.locked) {
      return false;
    }
    if (appState.root === 'main' && mainState.stack.size() === 0) {
      if (mainState.drawerOpen) {
        mainState.drawerOpen = false;
        return true;
      }
      if (mainState.onBack && mainState.onBack()) {
        return true;
      }
    }
    return false;
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (appState.root === 'onboarding') {
        OnboardingScreen()
      } else if (appState.root === 'authorization') {
        AuthorizationView()
      } else if (appState.root === 'main') {
        MainView({ generation: appState.mainGeneration })
      } else if (appState.root === 'noMailboxes') {
        NoMailboxView()
      } else if (appState.root === 'updateRequired') {
        UpdateRequiredView()
      } else if (appState.root === 'unavailableMailboxes') {
        UnavailableMailboxesView()
      } else {
        PreloadingView()
      }
      SnackbarView()
      if (appLock.locked) {
        LockedAppView()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }
}
