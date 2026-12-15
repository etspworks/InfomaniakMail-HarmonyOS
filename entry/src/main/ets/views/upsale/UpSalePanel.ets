import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { mailboxStore } from '../../data/MailboxStore';

/** LocalPack of the iOS app (Mailbox.pack). */
export function localPack(): string {
  const m = mailboxStore.mailbox;
  if (!m) {
    return '';
  }
  if (m.is_free) {
    return m.is_limited ? 'myKSuiteFree' : 'myKSuitePlus';
  }
  if (m.is_part_of_ksuite) {
    return m.is_ksuite_essential ? 'kSuiteFree' : 'kSuitePaid';
  }
  return m.is_part_of_starter_pack ? 'starterPack' : '';
}

/** Mailbox.canShareMailLink. */
export function canShareMailLink(): boolean {
  const p = localPack();
  return p !== 'kSuiteFree' && p !== 'myKSuiteFree' && p !== 'starterPack';
}

/** ActionsManager.displayUpgradeIfNeeded: returns the panel to show ('' when the pack allows the feature). */
export function upgradePanelFor(): string {
  const p = localPack();
  if (p === 'myKSuiteFree') {
    return 'myKSuite';
  }
  if (p === 'kSuiteFree' || p === 'starterPack') {
    return 'kSuitePro';
  }
  return '';
}

class UpSaleLabel {
  icon: Resource;
  text: string;

  constructor(icon: Resource, text: string) {
    this.icon = icon;
    this.text = text;
  }
}

class Part {
  text: string;
  bold: boolean;

  constructor(text: string, bold: boolean) {
    this.text = text;
    this.bold = bold;
  }
}

/** The markdown **bold** of the KSuiteLabel texts. */
function parts(s: string): Part[] {
  return s.split('**').map((t, i) => new Part(t, i % 2 === 1)).filter((p) => p.text.length > 0);
}

/** KSuiteConfiguration.bold: the part up to the colon in bold. */
function boldPrefix(s: string): string {
  const i = s.indexOf(':');
  return i < 0 ? s : `**${s.substring(0, i + 1)}**${s.substring(i + 1)}`;
}

/** UpSalePanelView of the Infomaniak features package (MyKSuiteView .mail / KSuiteView .standard). */
@ComponentV2
export struct UpSalePanel {
  @Param kind: string = 'myKSuite';
  @Event onClose: () => void = () => {
  };

  labels(): UpSaleLabel[] {
    if (this.kind === 'myKSuite') {
      return [new UpSaleLabel($r('app.media.mks_plane'), Res.s('mks_myKSuiteUpgradeUnlimitedMailLabel')),
      new UpSaleLabel($r('app.media.mks_envelope'), Res.s('mks_myKSuiteUpgradeRedirectLabel')),
      new UpSaleLabel($r('app.media.mks_gift'), Res.s('mks_myKSuiteUpgradeLabel'))];
    }
    return [new UpSaleLabel($r('app.media.ks_drive'), Res.s('ks_kSuiteStorageLabel', '**50 GB**')),
    new UpSaleLabel($r('app.media.ks_kchat'), boldPrefix(Res.s('ks_kSuiteStandardKChatLabel'))),
    new UpSaleLabel($r('app.media.ks_envelope'), boldPrefix(Res.s('ks_kSuiteStandardMailLabel'))),
    new UpSaleLabel($r('app.media.ks_euria'), boldPrefix(Res.s('ks_kSuiteStandardEuriaLabel'))),
    new UpSaleLabel($r('app.media.ks_plus_circle'), Res.s('ks_kSuiteMoreLabel'))];
  }

  build() {
    Column({ space: 24 }) {
      Image(this.kind === 'myKSuite' ? $r('app.media.mks_gradient') : $r('app.media.ks_header'))
        .width('100%')
        .objectFit(ImageFit.Contain)
      Column({ space: 24 }) {
        Column({ space: Pad.medium }) {
          Text(this.kind === 'myKSuite' ? Res.s('mks_myKSuiteUpgradeTitle') : Res.s('ks_kSuiteStandardOfferTitle'))
            .attributeModifier(TS.header2)
            .width('100%')
            .textAlign(TextAlign.Center)
          Text(this.kind === 'myKSuite' ? Res.s('mks_myKSuiteUpgradeDescription') :
            Res.s('ks_kSuiteStandardOfferDescription'))
            .attributeModifier(TS.bodySecondary)
            .width('100%')
        }
        Column({ space: Pad.medium }) {
          ForEach(this.labels(), (l: UpSaleLabel) => {
            Row({ space: Pad.medium }) {
              Image(l.icon)
                .width(24)
                .height(24)
                .objectFit(ImageFit.Contain)
              Text() {
                ForEach(parts(l.text), (p: Part) => {
                  Span(p.text)
                    .fontWeight(p.bold ? FontWeight.Bold : FontWeight.Normal)
                })
              }
              .attributeModifier(TS.bodySecondary)
              .layoutWeight(1)
            }
            .width('100%')
          }, (l: UpSaleLabel) => l.text)
        }
        Text(this.kind === 'myKSuite' ? Res.s('mks_myKSuiteUpgradeDetails') :
          (mailboxStore.mailbox?.owner_or_admin ? Res.s('ks_kSuiteUpgradeDetails') :
            Res.s('ks_kSuiteUpgradeDetailsContactAdmin')))
          .attributeModifier(TS.bodySecondary)
          .width('100%')
        Button(Res.s('core_buttonClose'))
          .width('100%')
          .height(56)
          .borderRadius(16)
          .backgroundColor(settings.primary())
          .fontColor($r('app.color.textPrimaryColor'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .onClick(() => this.onClose())
      }
      .padding({ left: Pad.large, right: Pad.large })
      .constraintSize({ maxWidth: 600 })
    }
    .width('100%')
    .padding({ bottom: Pad.large })
  }
}
