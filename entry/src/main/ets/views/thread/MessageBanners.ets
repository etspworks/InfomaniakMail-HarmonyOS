import { Message, Recipient, UndoResponse } from '../../api/Models';
import { canAutoEncrypt } from '../encryption/Encryption';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { MAIL_API, MAIL_HOST, MailError } from '../../api/Api';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Fmt } from '../../common/Format';
import { Pad, TS } from '../../common/Styles';
import { mailboxStore } from '../../data/MailboxStore';
import { ActionsManager } from '../../data/Actions';
import { DraftApi } from '../../data/Draft';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { ScheduleRequest } from '../../state/ScheduleRequest';
import { isoLocal } from '../schedule/SchedulePanel';
import { ComposeIntent } from './ActionRunner';
import { HeaderActionView, headerActionButton, headerActionDivider } from './HeaderActionView';

/** MessageBanner of the iOS app. */
class Banner {
  kind: string; // schedule | spam | displayContent | encrypted | unsubscribeLink | acknowledge
  spamType: string = ''; // moveInSpam | enableSpamFilter | unblockRecipient
  sender: string = '';

  constructor(kind: string) {
    this.kind = kind;
  }
}

class HasMoveSpam {
  has_move_spam: boolean = true;
}

class RestrictionsBody {
  authorized_senders: string[] = [];
  blocked_senders: string[] = [];
}

function hostingUrl(): string {
  const m = mailboxStore.mailbox;
  return m ? `${MAIL_API}/securedProxy/1/mail_hostings/${m.hosting_id}/mailboxes/${m.mailbox}` : '';
}

/** MessageHeaderAsyncActionView button: disabled with a progress while the action runs. */
@ComponentV2
struct AsyncHeaderButton {
  @Param title: string = '';
  @Param action: () => Promise<void> = async () => {
  };
  @Local loading: boolean = false;

  build() {
    Row() {
      if (this.loading) {
        LoadingProgress()
          .width(20)
          .height(20)
          .color(settings.primary())
      } else {
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
      }
    }
    .padding({ top: Pad.micro, bottom: Pad.micro })
    .onClick(async () => {
      if (this.loading) {
        return;
      }
      this.loading = true;
      await this.action();
      this.loading = false;
    })
  }
}

/** MessageBannerHeaderView: the banners above a message body. */
@ComponentV2
export struct MessageBanners {
  @Param message: Message | undefined = undefined;
  @Param showDisplayContent: boolean = false;
  @Event onDisplayContent: () => void = () => {
  };
  /** The message left the folder (spam, schedule modified). */
  @Event onLeave: () => void = () => {
  };
  @Event onChanged: () => void = () => {
  };
  @Local unsubscribed: boolean = false;
  @Local acknowledged: boolean = false;
  @Local version: number = 0;
  @Local recipientsOpen: boolean = false;

  fromMe(m: Message): boolean {
    const me = (mailboxStore.mailbox?.email ?? '').toLowerCase();
    return m.from.some((f) => f.email.toLowerCase() === me);
  }

  isSpam(m: Message): boolean {
    const h = m.headers;
    return !!h && (h['x_infomaniak_spam'] === 'spam' || h['xInfomaniakSpam'] === 'spam');
  }

  spamType(m: Message): Banner | undefined {
    const mb = mailboxStore.mailbox;
    const role = mailboxStore.folder(m.folder_id)?.role;
    const sender = m.from.length > 0 ? m.from[0].email : '';
    const r = mb?.sendersRestrictions;
    if (role !== 'SPAM' && this.isSpam(m) && !(r?.authorized_senders ?? []).some((s) => s.email === sender)) {
      if (mb?.is_spam_filter) {
        const b = new Banner('spam');
        b.spamType = 'moveInSpam';
        return b;
      } else if (!mb?.use_external_mail_gateway) {
        const b = new Banner('spam');
        b.spamType = 'enableSpamFilter';
        return b;
      }
    }
    if (role === 'SPAM' && sender && !this.isSpam(m) && (r?.blocked_senders ?? []).some((s) => s.email === sender)) {
      const b = new Banner('spam');
      b.spamType = 'unblockRecipient';
      b.sender = sender;
      return b;
    }
    return undefined;
  }

  banners(v: number): Banner[] {
    const m = this.message;
    const out: Banner[] = [];
    if (!m) {
      return out;
    }
    if (m.is_scheduled_draft && m.schedule_date && m.draft_resource) {
      out.push(new Banner('schedule'));
    }
    const spam = this.spamType(m);
    if (spam) {
      out.push(spam);
    }
    if (m.has_unsubscribe_link === true) {
      out.push(new Banner('unsubscribeLink'));
    }
    if (this.showDisplayContent) {
      out.push(new Banner('displayContent'));
    }
    if (m.encrypted === true) {
      out.push(new Banner('encrypted'));
    }
    if (m.acknowledge === 'pending' || m.acknowledge === 'acknowledged') {
      out.push(new Banner('acknowledge'));
    }
    return out;
  }

  /** [MessageBanner].shouldShowBottomSeparator */
  bottomSeparator(list: Banner[], b: Banner): boolean {
    const has = (k: string) => list.some((x) => x.kind === k);
    switch (b.kind) {
      case 'schedule':
        return list.length === 1;
      case 'spam':
        return !(has('displayContent') || has('encrypted'));
      case 'displayContent':
        return !has('encrypted');
      case 'unsubscribeLink':
      case 'acknowledge':
        return true;
      default:
        return false;
    }
  }

  spamMessage(b: Banner): string {
    if (b.spamType === 'moveInSpam') {
      return Res.s('messageIsSpamShouldMoveToSpam');
    }
    if (b.spamType === 'enableSpamFilter') {
      return Res.s('messageIsSpamShouldActivateFilter');
    }
    return Res.s('messageIsSpamBecauseSenderIsBlocked', b.sender);
  }

  spamButton(b: Banner): string {
    if (b.spamType === 'moveInSpam') {
      return Res.s('moveInSpamButton');
    }
    return b.spamType === 'enableSpamFilter' ? Res.s('enableFilterButton') : Res.s('unblockButton');
  }

  async spamAction(b: Banner): Promise<void> {
    const m = this.message;
    const mb = mailboxStore.mailbox;
    if (!m || !mb) {
      return;
    }
    try {
      if (b.spamType === 'moveInSpam') {
        const spam = mailboxStore.folderWithRole('SPAM');
        if (spam) {
          await mailboxStore.api().post<UndoResponse>(`${MAIL_API}/mail/${mailboxStore.uuid}/message/move`,
            { 'uids': [m.uid], 'to': spam.id } as Record<string, Object>);
          mainState.refreshToken++;
          mailboxStore.refreshAllFolders().catch(() => {
          });
          this.onLeave();
        }
      } else if (b.spamType === 'enableSpamFilter') {
        await mailboxStore.api().patch<boolean>(hostingUrl(), new HasMoveSpam());
        mb.is_spam_filter = true;
        this.version++;
      } else {
        const r = mb.sendersRestrictions;
        const body = new RestrictionsBody();
        body.authorized_senders = (r?.authorized_senders ?? []).map((s) => s.email);
        body.blocked_senders = (r?.blocked_senders ?? []).map((s) => s.email).filter((e) => e !== b.sender);
        await mailboxStore.api().patch<boolean>(hostingUrl(), body);
        if (r) {
          r.blocked_senders = (r.blocked_senders ?? []).filter((s) => s.email !== b.sender);
        }
        this.version++;
      }
    } catch (e) {
      // try? in the iOS app: errors are ignored
    }
  }

  async unsubscribe(): Promise<void> {
    const m = this.message;
    if (!m) {
      return;
    }
    try {
      await mailboxStore.api().post<Object>(`${MAIL_HOST}${m.resource}/unsubscribeFromList`);
      appState.showSnack(Res.s('snackbarUnsubscribeSuccess'));
      this.getUIContext().animateTo({ duration: 250 }, () => this.unsubscribed = true);
    } catch (e) {
      appState.showSnack(Res.s('snackbarUnsubscribeFailure'));
    }
  }

  async acknowledge(): Promise<void> {
    const m = this.message;
    if (!m) {
      return;
    }
    try {
      await mailboxStore.api().get<Object>(`${MAIL_HOST}${m.resource}/acknowledge`);
      m.acknowledge = 'acknowledged';
      appState.showSnack(Res.s('snackbarAcknowledgementSuccess'));
      this.getUIContext().animateTo({ duration: 250 }, () => this.acknowledged = true);
    } catch (e) {
      appState.showSnack(Res.s('snackbarAcknowledgementFailure'));
    }
  }

  /** MessageScheduleHeaderView: Reschedule opens the schedule panel. */
  reschedule(): void {
    const m = this.message;
    if (!m || !m.draft_resource) {
      return;
    }
    const resource = m.draft_resource;
    const r = new ScheduleRequest();
    r.type = 'scheduledDraft';
    r.isUpdating = true;
    r.initialDate = Fmt.parse(m.schedule_date);
    r.onDate = async (d: Date) => {
      try {
        await DraftApi.changeSchedule(resource, isoLocal(d));
        // The scheduled draft is replaced: the thread view closes (it left the refreshed folder).
        mainState.refreshToken++;
        this.onLeave();
        mailboxStore.refreshCountedFolders();
      } catch (e) {
        appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
      }
    };
    mainState.showSchedule(r);
  }

  /** ModifyMessageScheduleAlertView: the scheduled message goes back to the drafts and opens in the composer. */
  modifySchedule(): void {
    const m = this.message;
    if (!m || !m.draft_resource) {
      return;
    }
    const resource = m.draft_resource;
    appState.ui?.showAlertDialog({
      title: Res.s('editSendTitle'),
      message: Res.s('editSendDescription'),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      buttons: [
        {
          value: Res.s('buttonCancel'), fontColor: settings.primary(), action: () => {
          }
        },
        {
          value: Res.s('buttonModify'), fontColor: settings.primary(), action: async () => {
            try {
              await DraftApi.deleteSchedule(`${resource}/schedule`);
              mailboxStore.refreshCountedFolders();
              mainState.refreshToken++;
              this.onLeave();
              const c = ComposeIntent.of('edit', m);
              c.draftResource = resource;
              setTimeout(() => mainState.push('compose', c), 300);
            } catch (e) {
              appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
            }
          }
        }
      ]
    });
  }

  scheduleText(m: Message): string {
    const d = Fmt.parse(m.schedule_date);
    return Res.s('scheduledEmailHeader', new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
      weekday: 'long', day: 'numeric', month: 'long', year: 'numeric'
    } as Intl.DateTimeFormatOptions)).format(d));
  }

  /** Message.autoEncryptDisabledRecipients: iOS decodes only has_external_provider for a message
   * (isInfomaniakHosted is local to the composer), so it is ignored here. */
  disabledRecipients(m: Message): Recipient[] {
    return (m.to ?? []).concat(m.cc ?? []).concat(m.bcc ?? [])
      .filter((
        r
      ) => !canAutoEncrypt(
        { email: r.email, name: r.name, has_external_provider: r.has_external_provider } as Recipient
      ));
  }

  /** MessageEncryptionHeaderView.encryptionTitle */
  encryptionTitle(m: Message): string {
    if (!this.fromMe(m)) {
      return Res.s('encryptedMessageHeader');
    }
    if (this.disabledRecipients(m).length > 0 && m.crypt_password_validity) {
      const date = new Intl.DateTimeFormat(
        Fmt.locale(),
        { year: 'numeric', month: '2-digit', day: '2-digit' } as Intl.DateTimeFormatOptions
      )
        .format(Fmt.parse(m.crypt_password_validity));
      return Res.s('encryptedMessageHeaderPasswordExpiryDate', date);
    }
    return Res.s('encryptedMessageHeader');
  }

  @Builder
  encryptionActions() {
    Text(Res.s('encryptedButtonSeeConcernedRecipients'))
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.iconSovereignBlueColor'))
      .padding({ top: Pad.micro, bottom: Pad.micro })
      .onClick(() => this.recipientsOpen = true)
  }

  /** EncryptionConcernedRecipientsView in a floating panel titled encryptedRecipientRequiringPasswordTitle. */
  @Builder
  recipientsSheet() {
    Column() {
      Text(
        Res.s(
          'encryptedRecipientRequiringPasswordTitle',
          this.message ? this.disabledRecipients(this.message).length : 0
        )
      )
        .attributeModifier(TS.header3)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: Pad.mini, bottom: Pad.mini })
      ForEach(this.message ? this.disabledRecipients(this.message) : [], (r: Recipient, i: number) => {
        if (i > 0) {
          Divider()
            .color($r('app.color.elementsColor'))
            .margin({ left: Pad.medium, right: Pad.medium })
        }
        Row({ space: Pad.mini }) {
          AvatarView({ info: AvatarInfo.forRecipient(r), dim: 40 })
          Column() {
            if (r.name && r.name !== r.email) {
              Text(r.name)
                .attributeModifier(TS.bodyMedium)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            Text(r.email)
              .attributeModifier(r.name && r.name !== r.email ? TS.bodySecondary : TS.bodyMedium)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
      }, (r: Recipient) => r.email)
    }
    .width('100%')
    .padding({ bottom: Pad.medium })
  }

  @Builder
  scheduleActions() {
    headerActionButton(Res.s('buttonReschedule'), () => this.reschedule())
    headerActionDivider()
    headerActionButton(Res.s('buttonModify'), () => this.modifySchedule())
  }

  @Builder
  displayContentAction() {
    headerActionButton(Res.s('alertBlockedImagesDisplayContent'), () => this.onDisplayContent())
  }

  @Builder
  spamActions(b: Banner) {
    AsyncHeaderButton({ title: this.spamButton(b), action: () => this.spamAction(b) })
  }

  @Builder
  unsubscribeAction() {
    AsyncHeaderButton({ title: Res.s('unsubscribeButtonTitle'), action: () => this.unsubscribe() })
  }

  @Builder
  acknowledgeAction() {
    AsyncHeaderButton({ title: Res.s('sendConfirmationAction'), action: () => this.acknowledge() })
  }

  build() {
    Column() {
      if (this.message) {
        ForEach(this.banners(this.version), (b: Banner, i: number) => {
          if (b.kind === 'schedule') {
            HeaderActionView({
              icon: $r('app.media.clock_paperplane'),
              message: this.scheduleText(this.message!),
              showBottomSeparator: this.bottomSeparator(this.banners(this.version), b),
              shouldDisplayActions: mailboxStore.mailbox?.permissions?.can_send_emails !== false
            }) {
                this.scheduleActions()
              }
          } else if (b.kind === 'spam') {
            HeaderActionView({
              icon: b.spamType === 'unblockRecipient' ? $r('app.media.info_fill') : $r('app.media.warning_fill'),
              message: this.spamMessage(b),
              showBottomSeparator: this.bottomSeparator(this.banners(this.version), b)
            }) {
                this.spamActions(b)
              }
          } else if (b.kind === 'unsubscribeLink') {
            if (!this.unsubscribed) {
              HeaderActionView({
                icon: $r('app.media.social_media_filled'),
                message: Res.s('messageComesFromDiscussionList'),
                showBottomSeparator: true
              }) {
                  this.unsubscribeAction()
                }
            }
          } else if (b.kind === 'displayContent') {
            HeaderActionView({
              icon: $r('app.media.email_action_warning'),
              message: Res.s('alertBlockedImagesDescription'),
              showBottomSeparator: this.bottomSeparator(this.banners(this.version), b)
            }) {
                this.displayContentAction()
              }
          } else if (b.kind === 'encrypted') {
            Column() {
              HeaderActionView({
                icon: $r('app.media.lock_square_fill'),
                message: this.encryptionTitle(this.message!),
                showTopSeparator: false,
                showBottomSeparator: false,
                iconColor: $r('app.color.iconSovereignBlueColor'),
                textColor: $r('app.color.textHeaderSovereignBlueColor'),
                shouldDisplayActions: this.disabledRecipients(this.message!).length > 0
              }) {
                  this.encryptionActions()
                }
            }
            .width('100%')
            .backgroundColor($r('app.color.backgroundSovereignBlueColor'))
          } else if (b.kind === 'acknowledge') {
            if (!this.fromMe(this.message!)) {
              if (!this.acknowledged && this.message!.acknowledge === 'pending') {
                HeaderActionView({
                  icon: $r('app.media.envelope'),
                  message: Res.s('acknowledgementMessage'),
                  showBottomSeparator: true
                }) {
                    this.acknowledgeAction()
                  }
              } else {
                HeaderActionView({
                  icon: $r('app.media.check'),
                  message: Res.s('acknowledgementMessageSent'),
                  showBottomSeparator: true,
                  shouldDisplayActions: false
                })
              }
            }
          }
        }, (b: Banner, i: number) => `${b.kind}_${b.spamType}_${i}_${this.version}_${this.message?.schedule_date}`)
      }
    }
    .width('100%')
    .bindSheet(this.recipientsOpen, this.recipientsSheet(), {
      detents: [SheetSize.FIT_CONTENT],
      dragBar: true,
      showClose: false,
      backgroundColor: $r('app.color.backgroundSecondaryColor'),
      onDisappear: () => this.recipientsOpen = false
    })
  }
}
