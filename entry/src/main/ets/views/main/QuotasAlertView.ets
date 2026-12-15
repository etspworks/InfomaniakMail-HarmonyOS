import { Res } from '../../common/Res';
import { Prefs } from '../../common/Prefs';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { mailboxStore } from '../../data/MailboxStore';
import { localPack } from '../upsale/UpSalePanel';

/** Constants.minimumQuotasProgressionToDisplay */
const MIN_PROGRESSION: number = 0.03;
const NEXT_SHOW_COUNTER: number = 10;

/** Quotas.progression of the current mailbox (-1 without quotas). */
export function quotasProgression(): number {
  const m = mailboxStore.mailbox;
  if (!m || !m.quotas) {
    return -1;
  }
  if (!m.max_storage) {
    return MIN_PROGRESSION;
  }
  return Math.max(MIN_PROGRESSION, m.quotas.size / m.max_storage);
}

/** ComposeMessageView.isMailboxOverQuota */
export function isMailboxOverQuota(): boolean {
  const p = localPack();
  return quotasProgression() >= 1 && (p === 'myKSuiteFree' || p === 'kSuiteFree' || p === 'starterPack');
}

/** QuotasAlertView of the iOS app: storage warning under the thread list header. */
@ComponentV2
export struct QuotasAlertView {
  @Local nextShow: number = Prefs.num('nextShowQuotasAlert', 0);

  /** 'full', 'almostFull' or ''. */
  type(): string {
    const pack = localPack();
    if (pack !== 'myKSuiteFree' && pack !== 'kSuiteFree' && pack !== 'starterPack') {
      return '';
    }
    const p = quotasProgression();
    if (p < 0) {
      return '';
    }
    if (p >= 1) {
      return 'full';
    }
    if (p > 0.85 && this.nextShow < Prefs.num('appLaunchCounter', 0)) {
      return 'almostFull';
    }
    return '';
  }

  build() {
    if (this.type() !== '') {
      Row({ space: Pad.small }) {
        Image($r('app.media.warning_fill'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.warning_fill'),
            this.type() === 'full' ? $r('app.color.redColor') : $r('app.color.orangeColor')))
          .accessibilityLevel('no')
        Column({ space: Pad.micro }) {
          Text(this.type() === 'full' ? Res.s('myKSuiteQuotasAlertFullTitle') : Res.s('myKSuiteQuotasAlertTitle'))
            .attributeModifier(TS.bodySmallMedium)
            .width('100%')
          Text(
            this.type() === 'full' ?
              Res.s('myKSuiteQuotasAlertFullDescription') :
              Res.s('myKSuiteQuotasAlertDescription')
          )
            .attributeModifier(TS.label)
            .width('100%')
        }
        .layoutWeight(1)
        if (this.type() === 'almostFull') {
          Image($r('app.media.close'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textSecondaryColor')))
            .accessibilityText(Res.s('buttonClose'))
            .onClick(() => {
              this.nextShow = Prefs.num('appLaunchCounter', 0) + NEXT_SHOW_COUNTER;
              Prefs.set('nextShowQuotasAlert', this.nextShow);
            })
        }
      }
      .alignItems(VerticalAlign.Top)
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
      .backgroundColor($r('app.color.hoverMenuBackground'))
    }
  }
}
