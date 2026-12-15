import { iconTint } from '../../common/Tint';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { appState } from '../../state/AppState';
import { SlideInfo, WaveView, BigButton } from './OnboardingView';
import { LoginWebView } from './LoginWebView';
import { CreateAccountView } from './CreateAccountView';
import { accountManager } from '../../data/AccountManager';
import { MailError } from '../../api/Api';
import { RootController } from '../../state/RootController';

export function onboardingSlides(): SlideInfo[] {
  return [
    new SlideInfo($r('app.media.onboarding_background_1'), undefined, 'illu_onboarding_1', 54, 138,
      Res.s('onBoardingTitle1'), ''),
    new SlideInfo($r('app.media.onboarding_background_2'), undefined, 'illu_onboarding_2', 108, 253,
      Res.s('onBoardingTitle2'), Res.s('onBoardingDescription2')),
    new SlideInfo($r('app.media.onboarding_background_3'), undefined, 'illu_onboarding_3', 111, 187,
      Res.s('onBoardingTitle3'), Res.s('onBoardingDescription3')),
    new SlideInfo($r('app.media.onboarding_background_4'), undefined, 'illu_onboarding_4', 127, 236,
      Res.s('onBoardingTitle4'), Res.s('onBoardingDescription4'))
  ];
}

/** LoginHandler of the iOS app. */
@ObservedV2
export class LoginHandler {
  @Trace isLoading: boolean = false;
  @Trace showWeb: boolean = false;
  /** loginAfterAccountCreation: the login page keeps the sign-up session (clearCookie: false). */
  @Trace keepSession: boolean = false;

  login(): void {
    this.keepSession = false;
    this.isLoading = true;
    this.showWeb = true;
  }

  loginAfterAccountCreation(): void {
    this.keepSession = true;
    this.isLoading = true;
    this.showWeb = true;
  }

  cancelled(): void {
    this.showWeb = false;
    this.isLoading = false;
  }

  failed(): void {
    this.showWeb = false;
    this.isLoading = false;
    appState.showSnack(Res.s('errorLoginDescription'));
  }

  async success(code: string): Promise<void> {
    this.showWeb = false;
    const previous = accountManager.currentAccount();
    try {
      await accountManager.createAndSetCurrentAccount(code);
      await RootController.transitionToMainViewIfPossible();
    } catch (e) {
      const err = e as MailError;
      if (err.code === 'noMailbox') {
        appState.root = 'noMailboxes';
      } else {
        if (previous) {
          accountManager.switchAccount(previous.user_id);
        }
        appState.showSnack(err instanceof MailError ? err.localized() : Res.s('errorUnknown'));
      }
    }
    this.isLoading = false;
  }
}

@Builder
  export function loginSheet(handler: LoginHandler) {
  LoginWebView({
    keepSession: handler.keepSession,
    onCode: (c: string) => {
      handler.success(c);
    },
    onCancel: () => handler.cancelled(),
    onError: () => handler.failed()
  })
}

@ComponentV2
export struct OnboardingScreen {
  /** SingleOnboardingView: only the last slide, with a close button (add an account). */
  @Param single: boolean = false;
  @Event onDismiss: () => void = () => {};
  @Local selected: number = 0;
  @Local handler: LoginHandler = new LoginHandler();
  @Local showCreate: boolean = false;
  private slides: SlideInfo[] = onboardingSlides();

  aboutToAppear(): void {
    if (this.single) {
      this.slides = [this.slides[this.slides.length - 1]];
    }
  }

  @Builder
  bottomButtons() {
    Stack() {
      Column({ space: 8 }) {
        BigButton({
          title: Res.s('ial_buttonLogin'),
          loading: this.handler.isLoading,
          action: () => this.handler.login()
        })
        Text(Res.s('ial_buttonCreateAccount'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .height(56)
          .width('100%')
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.showCreate = true;
          })
          .accessibilityRole(AccessibilityRoleType.BUTTON)
      }
      .opacity(this.selected === this.slides.length - 1 ? 1 : 0)
      .enabled(this.selected === this.slides.length - 1)

      if (this.selected < this.slides.length - 1) {
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.full_arrow_right'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.full_arrow_right'), settings.onAccent()))
        }
        .width(64)
        .height(64)
        .borderRadius(16)
        .backgroundColor(settings.primary())
        .accessibilityText(Res.s('contentDescriptionButtonNext'))
        .onClick(() => {
          this.selected = Math.min(this.slides.length - 1, this.selected + 1);
        })
      }
    }
    .width('100%')
    .alignContent(Alignment.Top)
    .padding({ left: 24, right: 24, top: 12 })
  }

  @Builder
  createSheet() {
    CreateAccountView({
      loading: this.handler.isLoading,
      onClose: () => {
        this.showCreate = false;
      },
      onAccountCreated: () => {
        this.showCreate = false;
        setTimeout(() => this.handler.loginAfterAccountCreation(), 400);
      }
    })
  }

  build() {
    Stack() {
      WaveView({
        slides: this.slides,
        selected: this.selected,
        themePickerOnFirst: !this.single,
        pageIndicatorHidden: this.single,
        dismissible: this.single,
        onDismiss: () => this.onDismiss(),
        onSelected: (i: number) => {
          this.selected = i;
        },
        bottom: () => {
          this.bottomButtons()
        }
      })
        .bindContentCover(this.handler.showWeb, loginSheet(this.handler), { modalTransition: ModalTransition.DEFAULT })
    }
    .width('100%')
    .height('100%')
    .bindSheet(this.showCreate, this.createSheet(), {
      height: SheetSize.LARGE,
      dragBar: false,
      showClose: false,
      onDisappear: () => {
        this.showCreate = false;
      }
    })
  }
}
