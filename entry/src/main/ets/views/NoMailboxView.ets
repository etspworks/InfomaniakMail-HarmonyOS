import { iconTint } from '../common/Tint';
import { Res } from '../common/Res';
import { settings } from '../common/Settings';
import { TS, Pad } from '../common/Styles';
import { appState } from '../state/AppState';
import { SlideInfo, WaveView } from './onboarding/OnboardingView';
import { LoginHandler, loginSheet } from './onboarding/Onboarding';
import { accountManager } from '../data/AccountManager';
import { common, Want } from '@kit.AbilityKit';
import { Mailbox } from '../api/Models';

/** NoMailboxView: the account has no mailbox. */
@ComponentV2
export struct NoMailboxView {
  @Local handler: LoginHandler = new LoginHandler();
  private slides: SlideInfo[] = [
    new SlideInfo($r('app.media.onboarding_background_3'), $r('app.media.no_mailbox'), '', 0, 0,
      Res.s('noMailboxTitle'), Res.s('noMailboxDescription'))
  ];

  @Builder
  bottomButtons() {
    Column() {
      Text(Res.s('buttonLogInDifferentAccount'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.primary())
        .height(56)
        .width('100%')
        .textAlign(TextAlign.Center)
        .onClick(() => this.handler.login())
    }
    .padding({ left: 24, right: 24, top: 12 })
  }

  build() {
    WaveView({
      slides: this.slides, selected: 0, pageIndicatorHidden: true, bottom: () => {
        this.bottomButtons()
      }
    })
      .bindContentCover(this.handler.showWeb, loginSheet(this.handler))
  }
}

/** UnavailableMailboxesView: every mailbox of the account is locked. */
@ComponentV2
export struct UnavailableMailboxesView {
  build() {
    Column({ space: Pad.medium }) {
      Scroll() {
        Column({ space: Pad.medium }) {
          Image($r('app.media.logo_text'))
            .height(50)
            .objectFit(ImageFit.Contain)
            .margin({ top: appState.topInset + 24, bottom: 24 })
          Column({ space: Pad.mini }) {
            Row({ space: Pad.mini }) {
              Image($r('app.media.warning_fill'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
              Text(Res.s('lockedMailboxViewTitle'))
                .attributeModifier(TS.bodyMedium)
                .layoutWeight(1)
            }
            Text(Res.s('lockedMailboxViewDescription'))
              .attributeModifier(TS.bodySmall)
            Text(Res.s('readFAQ'))
              .attributeModifier(TS.bodySmallMedium)
              .fontColor(settings.primary())
              .onClick(() => {
                const want: Want = { action: 'ohos.want.action.viewData', uri: Res.s('faqUrl') };
                (appState.ctx as common.UIAbilityContext).startAbility(want);
              })
          }
          .alignItems(HorizontalAlign.Start)
          .padding(Pad.medium)
          .borderRadius(8)
          .backgroundColor($r('app.color.backgroundSecondaryColor'))
          ForEach(accountManager.mailboxes(accountManager.currentUserId), (m: Mailbox) => {
            Row() {
              Text(m.email)
                .attributeModifier(TS.body)
                .layoutWeight(1)
              Image($r('app.media.warning_fill'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
            }
            .padding({ top: 12, bottom: 12 })
          })
        }
      }
      .layoutWeight(1)
      Text(Res.s('buttonAccountLogOut'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.primary())
        .height(56)
        .width('100%')
        .textAlign(TextAlign.Center)
        .onClick(() => {
          accountManager.removeAccountFor(accountManager.currentUserId);
          appState.root = 'onboarding';
        })
        .margin({ bottom: appState.bottomInset })
    }
    .padding({ left: 16, right: 16 })
    .width('100%')
    .height('100%')
  }
}
