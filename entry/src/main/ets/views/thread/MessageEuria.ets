import { i18n } from '@kit.LocalizationKit';
import { Message } from '../../api/Models';
import { MAIL_API, MailError } from '../../api/Api';
import { Res } from '../../common/Res';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { mailboxStore } from '../../data/MailboxStore';
import { EuriaOrb } from '../components/EuriaOrb';

interface EuriaRequestBody {
  msg_uid: string;
  mailbox_uuid: string;
  destination_language: string;
}

/** locale.language.languageCode of the app (the system language). */
function languageCode(): string {
  const lang = i18n.System.getSystemLanguage();
  return lang.split('-')[0];
}

/**
 * ThreadViewState.summaries / translatedMessages plus the Message.summary / translatedBody / isShowingTranslated
 * fields iOS keeps in Realm (here for the life of the thread screen).
 */
@ObservedV2
export class EuriaThreadState {
  /** uid -> 'content' | 'error' (MessageSummaryState) */
  @Trace summaries: Record<string, string> = {};
  @Trace summaryText: Record<string, string> = {};
  /** uid -> 'content' | 'error' (MessageTranslatedState) */
  @Trace translations: Record<string, string> = {};
  /** uid -> api error code of a failed translation */
  @Trace translationError: Record<string, string> = {};
  @Trace translatedBody: Record<string, string> = {};
  @Trace showingTranslated: Record<string, boolean> = {};

  private set(rec: Record<string, string>, k: string, v: string | undefined): Record<string, string> {
    const out: Record<string, string> = {};
    Object.keys(rec).forEach((key) => {
      if (key !== k) {
        out[key] = rec[key];
      }
    });
    if (v !== undefined) {
      out[k] = v;
    }
    return out;
  }

  private setBool(rec: Record<string, boolean>, k: string, v: boolean): Record<string, boolean> {
    const out: Record<string, boolean> = {};
    Object.keys(rec).forEach((key) => out[key] = rec[key]);
    out[k] = v;
    return out;
  }

  private body(m: Message): EuriaRequestBody {
    return { msg_uid: m.uid, mailbox_uuid: mailboxStore.mailbox?.uuid ?? '', destination_language: languageCode() };
  }

  /** MailboxManager.summarize */
  async summarize(m: Message): Promise<void> {
    this.summaries = this.set(this.summaries, m.uid, 'content');
    if (this.summaryText[m.uid] !== undefined) {
      return;
    }
    try {
      const s = await mailboxStore.api().post<string>(`${MAIL_API}/summarize`, this.body(m));
      this.summaryText = this.set(this.summaryText, m.uid, s);
    } catch (e) {
      this.summaries = this.set(this.summaries, m.uid, 'error');
    }
  }

  dismissSummary(uid: string): void {
    this.summaries = this.set(this.summaries, uid, undefined);
  }

  /** MailboxManager.translate */
  async translate(m: Message): Promise<void> {
    this.translations = this.set(this.translations, m.uid, 'content');
    this.translationError = this.set(this.translationError, m.uid, undefined);
    if (this.translatedBody[m.uid] !== undefined) {
      this.showingTranslated = this.setBool(this.showingTranslated, m.uid, true);
      return;
    }
    try {
      const t = await mailboxStore.api().post<string>(`${MAIL_API}/translate`, this.body(m));
      this.translatedBody = this.set(this.translatedBody, m.uid, t);
      this.showingTranslated = this.setBool(this.showingTranslated, m.uid, true);
    } catch (e) {
      this.translations = this.set(this.translations, m.uid, 'error');
      this.translationError = this.set(this.translationError, m.uid, e instanceof MailError ? e.code : '');
    }
  }

  showOriginal(uid: string): void {
    this.showingTranslated = this.setBool(this.showingTranslated, uid, false);
    this.translations = this.set(this.translations, uid, undefined);
  }

  dismissTranslation(uid: string): void {
    this.translations = this.set(this.translations, uid, undefined);
  }

  /** The body shown for the message ('' = the original). */
  bodyFor(uid: string): string {
    return this.showingTranslated[uid] === true ? (this.translatedBody[uid] ?? '') : '';
  }
}

/** MessageEuriaContentView */
@ComponentV2
struct EuriaContentView {
  @Param title: string = '';
  @Param isError: boolean = false;
  @Param isTranslation: boolean = false;
  @Param text: string = '';
  @Param buttonTitle: string = '';
  @Event onButton: () => void = () => {
  };
  @Event onDismiss: () => void = () => {
  };

  build() {
    Column({ space: Pad.small }) {
      Row({ space: Pad.mini }) {
        if (this.isError) {
          Image($r('app.media.warning_fill'))
            .width(16)
            .height(16)
            .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
            .accessibilityText(Res.s('contentDescriptionButtonWarning'))
        } else {
          EuriaOrb({ dim: 16 })
        }
        Text(this.title)
          .attributeModifier(TS.bodySmallMedium)
          .layoutWeight(1)
        if (!this.isTranslation || this.isError) {
          Image($r('app.media.close'))
            .width(16)
            .height(16)
            .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textTertiaryColor')))
            .onClick(() => this.onDismiss())
            .accessibilityText(Res.s('buttonClose'))
        }
      }
      .width('100%')
      if (this.text.length > 0) {
        Text(this.text)
          .attributeModifier(TS.bodySmall)
          .width('100%')
      }
      if (this.buttonTitle.length > 0) {
        Text(this.buttonTitle)
          .fontSize(16)
          .fontColor($r('app.color.primaryBlueColor'))
          .padding({ left: Pad.large })
          .onClick(() => this.onButton())
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(Pad.small)
    .margin({ top: Pad.small })
    .borderRadius(8)
    .backgroundColor($r('app.color.backgroundBlueNavBarColor'))
  }
}

/** MessageEuriaBannersView */
@ComponentV2
export struct MessageEuriaBanners {
  @Param message: Message | undefined = undefined;
  @Param state: EuriaThreadState = new EuriaThreadState();

  summaryTitle(uid: string): string {
    if (this.state.summaryText[uid] !== undefined) {
      return Res.s('messageSummary');
    }
    return this.state.summaries[uid] === 'error' ? Res.s('messageSummaryErrorRetry') : Res.s('messageSummaryLoading');
  }

  translationTitle(uid: string): string {
    if (this.state.translatedBody[uid] !== undefined) {
      const lang = languageCode();
      const name = i18n.System.getDisplayLanguage(lang, i18n.System.getSystemLanguage(), true);
      return name ? Res.s('messageTranslatedTitle', name) : Res.s('genericMessageTranslated');
    }
    if (this.state.translations[uid] === 'error') {
      const code = this.state.translationError[uid] ?? '';
      return code ? new MailError(code).localized() : Res.s('messageTranslateErrorRetry');
    }
    return Res.s('euriaTranslateMessage');
  }

  translationIsError(uid: string): boolean {
    return this.state.translations[uid] === 'error' &&
      this.state.translationError[uid] !== 'translation__target_same_as_source';
  }

  build() {
    Column({ space: Pad.mini }) {
      if (this.message && this.state.summaries[this.message.uid] !== undefined) {
        EuriaContentView({
          title: this.summaryTitle(this.message.uid),
          isError: this.state.summaries[this.message.uid] === 'error',
          text: this.state.summaryText[this.message.uid] ?? '',
          buttonTitle: this.state.summaryText[this.message.uid] === undefined &&
            this.state.summaries[this.message.uid] === 'error' ? Res.s('aiButtonRetry') : '',
          onButton: () => this.state.summarize(this.message!),
          onDismiss: () => this.state.dismissSummary(this.message!.uid)
        })
      }
      if (this.message && this.state.translations[this.message.uid] !== undefined) {
        EuriaContentView({
          title: this.translationTitle(this.message.uid),
          isError: this.translationIsError(this.message.uid),
          isTranslation: true,
          buttonTitle: this.state.translatedBody[this.message.uid] !== undefined ? Res.s('buttonShowOriginal') :
            (this.translationIsError(this.message.uid) ? Res.s('aiButtonRetry') : ''),
          onButton: () => {
            if (this.state.translatedBody[this.message!.uid] !== undefined) {
              this.state.showOriginal(this.message!.uid);
            } else {
              this.state.translate(this.message!);
            }
          },
          onDismiss: () => this.state.dismissTranslation(this.message!.uid)
        })
      }
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium })
  }
}
