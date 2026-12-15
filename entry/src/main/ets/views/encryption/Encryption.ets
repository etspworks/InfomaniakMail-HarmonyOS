import { systemShare } from '@kit.ShareKit';
import { LengthMetrics } from '@kit.ArkUI';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { Recipient } from '../../api/Models';
import { Res } from '../../common/Res';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { Prefs } from '../../common/Prefs';
import { settings } from '../../common/Settings';
import { Draft } from '../../data/Draft';
import { mailboxStore } from '../../data/MailboxStore';
import { MAIL_API } from '../../api/Api';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { SheetCard, SheetHeader } from '../components/Sheet';

/** URLConstants.encryptionFAQ */
export const ENCRYPTION_FAQ = 'https://faq.infomaniak.com/1582';

interface MailHosted {
  email: string;
  is_infomaniak_hosted: boolean;
}

/** Recipient.canAutoEncrypt */
export function canAutoEncrypt(r: Recipient): boolean {
  return (r.is_infomaniak_hosted ?? false) || !(r.has_external_provider ?? true);
}

/** Draft.autoEncryptDisabledRecipients */
export function autoEncryptDisabledRecipients(d: Draft): Recipient[] {
  return [...d.to, ...d.cc, ...d.bcc].filter((r) => !canAutoEncrypt(r));
}

/** MailboxManager.updateRecipientsAutoEncrypt: asks which recipients are hosted at Infomaniak. */
export async function updateRecipientsAutoEncrypt(d: Draft): Promise<number> {
  const all = [...d.to, ...d.cc, ...d.bcc];
  if (all.length === 0) {
    return 0;
  }
  const query = all.map((r) => `mailboxes[]=${encodeURIComponent(r.email)}`).join('&');
  const result = await mailboxStore.api().get<MailHosted[]>(
    `${MAIL_API}/securedProxy/1/mail_hostings/mailboxes/exist?${query}`);
  const update = (list: Recipient[]): Recipient[] => list.map((r) => {
    const copy: Recipient = {
      email: r.email,
      name: r.name,
      has_external_provider: r.has_external_provider,
      is_infomaniak_hosted: result.find((h) => h.email === r.email)?.is_infomaniak_hosted,
      is_added_by_me: r.is_added_by_me
    };
    return copy;
  });
  d.to = update(d.to);
  d.cc = update(d.cc);
  d.bcc = update(d.bcc);
  return result.filter((h) => !h.is_infomaniak_hosted).length;
}

/** SimplePasswordGenerator(passwordLength: 16) */
export function generatePassword(length: number = 16): string {
  const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*()-_=+[]{}|;:,.<>?';
  const rand = cryptoFramework.createRandom();
  const bytes = rand.generateRandomSync(length * 2).data;
  let out = '';
  for (let i = 0; i < length; i++) {
    const v = (bytes[2 * i] << 8) | bytes[2 * i + 1];
    out += chars.charAt(v % chars.length);
  }
  return out;
}

export function openFAQ(): void {
  appState.openLink(ENCRYPTION_FAQ);
}

/** Shared between the compose button and the encryption sheets. */
export class EncryptionRequest {
  draft: Draft;
  onActivate: () => void;

  constructor(draft: Draft, onActivate: () => void) {
    this.draft = draft;
    this.onActivate = onActivate;
  }
}

/** UserDefaults.shouldPresentEncryptAd */
export function shouldPresentEncryptAd(): boolean {
  return Prefs.bool('shouldPresentEncryptAd', true);
}

/** EncryptionAdView: page sheet "Encrypt your confidential messages". */
@ComponentV2
export struct EncryptionAdView {
  @Param request: EncryptionRequest | undefined = undefined;

  aboutToAppear(): void {
    Prefs.set('shouldPresentEncryptAd', false);
  }

  @Builder
  bullet(text: string) {
    Row({ space: Pad.mini }) {
      Text('•')
        .attributeModifier(TS.body)
      Text(text)
        .attributeModifier(TS.body)
        .layoutWeight(1)
    }
    .alignItems(VerticalAlign.Top)
    .width('100%')
  }

  @Builder
  content() {
    Column() {
      Text(Res.s('encryptedProtectionAdTitle'))
        .attributeModifier(TS.bodyMedium)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .width('100%')
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.large, bottom: Pad.mini })
      Column({ space: Pad.huge }) {
        Image($r('app.media.encrypt_envelop'))
          .height(140)
          .objectFit(ImageFit.Contain)
          .accessibilityLevel('no')
        Column({ space: Pad.huge }) {
          Text(Res.s('encryptedProtectionAdDescription'))
            .attributeModifier(TS.body)
            .width('100%')
          Column({ space: Pad.medium }) {
            this.bullet(Res.s('encryptedProtectionAdDescription1'))
            this.bullet(Res.s('encryptedProtectionAdDescription2'))
            Text(Res.s('moreInfo'))
              .attributeModifier(TS.body)
              .fontColor(settings.primary())
              .onClick(() => openFAQ())
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .width('100%')
        Blank()
        Column({ space: Pad.large }) {
          Button(Res.s('buttonActivate'))
            .width('100%')
            .height(56)
            .borderRadius(16)
            .backgroundColor(settings.primary())
            .fontColor(settings.onAccent())
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .onClick(() => {
              this.request?.onActivate();
              mainState.stack.pop();
            })
          Text(Res.s('buttonLater'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(settings.primary())
            .height(40)
            .onClick(() => mainState.stack.pop())
        }
        .width('100%')
      }
      .layoutWeight(1)
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.large, bottom: Pad.large + appState.bottomInset })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.content()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
  }
}

/** EncryptionStateView: floating panel of the encryption button when encryption is on. */
@ComponentV2
export struct EncryptionStateView {
  @Param password: string = '';
  @Param autoEncryptDisableCount: number = 0;
  @Event onPassword: () => void = () => {
  };
  @Event onDisable: () => void = () => {
  };

  isEnabled(): boolean {
    return this.autoEncryptDisableCount === 0 || this.password.length > 0;
  }

  @Builder
  actionRow(icon: Resource, text: string, action: () => void) {
    Row({ space: Pad.mini }) {
      Image(icon)
        .width(24)
        .height(24)
        .attributeModifier(iconTint(icon, $r('app.color.sovereignBlueColor')))
      Text(text)
        .attributeModifier(TS.body)
        .layoutWeight(1)
    }
    .width('100%')
    .onClick(action)
  }

  build() {
    Column({ space: Pad.medium }) {
      Column({ space: Pad.mini }) {
        Row({ space: Pad.mini }) {
          Image($r('app.media.shield_lock'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.shield_lock'), $r('app.color.sovereignBlueColor')))
          Text(Res.s('encryptedStatePanelTitle'))
            .attributeModifier(TS.body)
          Text(this.isEnabled() ? Res.s('settingsEnabled') : Res.s('encryptedStatePanelStatePartialLabel'))
            .fontSize(16)
            .fontColor($r('app.color.onTagExternalColor'))
            .padding(Pad.micro)
            .backgroundColor(this.isEnabled() ? $r('app.color.greenColor') : $r('app.color.yellowColor'))
            .borderRadius(4)
        }
        Text(
          this.isEnabled() ? Res.s('encryptedStatePanelEnable') :
            `${Res.p(
              'encryptedMessageIncompleteUser',
              this.autoEncryptDisableCount,
              this.autoEncryptDisableCount
            )} ${Res.s('encryptedStatePanelIncomplete')}`
        )
          .attributeModifier(TS.bodySecondary)
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      if (this.autoEncryptDisableCount > 0) {
        Divider()
          .color($r('app.color.elementsColor'))
        this.actionRow($r('app.media.password_lock'), this.password.length === 0 ?
          Res.s('encryptedMessageAddPasswordButton') :
          Res.s('encryptedMessageUpdatePasswordButton'), () => this.onPassword())
      }
      Divider()
        .color($r('app.color.elementsColor'))
      this.actionRow($r(
        'app.media.unlock_square'
      ), Res.s('encryptedMessageDisableEncryptionButton'), () => this.onDisable())
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.medium + appState.bottomInset })
  }
}

/** EncryptionPasswordView: "Password protection" sheet. */
@ComponentV2
export struct EncryptionPasswordView {
  @Param request: EncryptionRequest | undefined = undefined;
  @Local password: string = '';

  aboutToAppear(): void {
    const d = this.request?.draft;
    if (d && d.encryptionPassword.length === 0) {
      d.encryptionPassword = generatePassword();
    }
    this.password = d?.encryptionPassword ?? '';
  }

  private setPassword(p: string): void {
    this.password = p;
    if (this.request) {
      this.request.draft.encryptionPassword = p;
    }
  }

  private share(): void {
    if (!appState.ctx || this.password.length === 0) {
      return;
    }
    const data = new systemShare.SharedData({ utd: utd.UniformDataType.PLAIN_TEXT, content: this.password });
    const controller = new systemShare.ShareController(data);
    controller.show(appState.ctx, { previewMode: systemShare.SharePreviewMode.DEFAULT }).catch(() => {
    });
  }

  @Builder
  chip(r: Recipient) {
    Row({ space: 4 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Image($r('app.media.unlock_square_fill'))
          .width(16)
          .height(16)
          .attributeModifier(iconTint($r('app.media.unlock_square_fill'), $r('app.color.textSecondaryColor')))
        Circle()
          .width(8)
          .height(8)
          .fill($r('app.color.orangeColor'))
          .offset({ x: 2 })
      }
      .width(16)
      .height(16)
      Text(r.name ? r.name : r.email)
        .fontSize(16)
        .fontColor($r('app.color.textSovereignBlueColor'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 240 })
    }
    .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
    .backgroundColor($r('app.color.backgroundSovereignBlueColor'))
    .borderRadius(16)
  }

  @Builder
  content() {
    Column() {
      SheetHeader({
        title: Res.s('encryptedPasswordProtectionTitle'),
        tint: $r('app.color.sovereignBlueColor'),
        onClose: () => mainState.stack.pop()
      })
      Scroll() {
        Column({ space: Pad.huge }) {
          Column({ space: Pad.small }) {
            Text(Res.s('encryptedMessageAddPasswordInformation'))
              .attributeModifier(TS.bodySecondary)
            Text(Res.s('moreInfo'))
              .attributeModifier(TS.bodyMedium)
              .fontColor($r('app.color.sovereignBlueColor'))
              .onClick(() => openFAQ())
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          Column({ space: Pad.small }) {
            Text(Res.s('encryptedMessagePasswordConcernedUserTitle'))
              .attributeModifier(TS.bodyMedium)
            Flex({
              wrap: FlexWrap.Wrap,
              space: { main: LengthMetrics.vp(Pad.mini), cross: LengthMetrics.vp(Pad.mini) }
            }) {
                ForEach(this.request ? autoEncryptDisabledRecipients(this.request.draft) : [], (r: Recipient) => {
                  this.chip(r)
                }, (r: Recipient) => r.email)
              }
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .padding(Pad.medium)
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .edgeEffect(EdgeEffect.Spring)

      Column({ space: Pad.small }) {
        Text(Res.s('encryptedMessagePasswordLabel'))
          .attributeModifier(TS.bodySmall)
        Row() {
          TextInput({ text: this.password, placeholder: Res.s('enterPasswordTitle') })
            .layoutWeight(1)
            .fontSize(16)
            .backgroundColor(Color.Transparent)
            .padding(0)
            .borderRadius(0)
            .caretColor($r('app.color.sovereignBlueColor'))
            .onChange((v: string) => this.setPassword(v))
          Image($r('app.media.password_generate'))
            .width(32)
            .height(32)
            .padding(8)
            .attributeModifier(iconTint($r('app.media.password_generate'), $r('app.color.textPrimaryColor')))
            .accessibilityText(Res.s('encryptedPasswordProtectionTitle'))
            .onClick(() => this.setPassword(generatePassword()))
        }
        .padding({ left: Pad.small, right: Pad.mini, top: Pad.small, bottom: Pad.small })
        .backgroundColor($r('app.color.backgroundColor'))
        .border({ width: 1, color: $r('app.color.textFieldBorder'), radius: 4 })
        Button() {
          Row({ space: Pad.mini }) {
            Image($r('app.media.square_arrow_up'))
              .width(16)
              .height(16)
              .attributeModifier(iconTint($r('app.media.square_arrow_up'), Color.White))
            Text(Res.s('buttonShare'))
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
          }
        }
        .width('100%')
        .height(56)
        .borderRadius(16)
        .margin({ top: Pad.small })
        .backgroundColor($r('app.color.sovereignBlueColor'))
        .opacity(this.password.length === 0 ? 0.4 : 1)
        .enabled(this.password.length > 0)
        .onClick(() => this.share())
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.small })
      .backgroundColor($r('app.color.textFieldColor'))
      .borderRadius(16)
      .margin({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.medium + appState.bottomInset })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.content()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
  }
}
