import { iconTint } from '../../common/Tint';
import { Message, Recipient, Thread } from '../../api/Models';
import { Fmt, Names } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { mailboxStore } from '../../data/MailboxStore';
import { AvatarInfo, AvatarView } from '../components/Avatar';

export const WRITTEN_BY_ME: string[] = ['SENT', 'DRAFT', 'SCHEDULED_DRAFTS'];

/** ThreadCellDataHolder of the iOS app. */
export class ThreadCellData {
  recipient: Recipient | undefined;
  subject: string;
  preview: string;
  writtenByMe: boolean;
  title: string;
  date: string;
  dateIcon: Resource | undefined = undefined;
  dateColor: ResourceColor = $r('app.color.textSecondaryColor');
  mentioned: boolean;
  messageCount: number;
  lastAction: string = '';
  email: string = '';

  constructor(t: Thread, role: string | undefined) {
    const notSent = t.messages.filter((
      m
    ) => m.folder_id === undefined || mailboxStore.folder(m.folder_id)?.role !== 'SENT');
    const lastNotSent: Message | undefined = notSent.length > 0 ? notSent[notSent.length - 1] :
      (t.messages.length > 0 ? t.messages[t.messages.length - 1] : undefined);
    this.subject = Fmt.subject(t.messages.length > 0 ? t.messages[0].subject : t.subject);
    this.writtenByMe = WRITTEN_BY_ME.includes(role ?? '');
    let previewMessage: Message | undefined;
    if (this.writtenByMe) {
      this.recipient = lastNotSent && lastNotSent.to.length > 0 ? lastNotSent.to[0] : undefined;
      const inFolder = t.messages.filter((m) => m.folder_id === t.folderId);
      previewMessage = inFolder.length > 0 ? inFolder[inFolder.length - 1] : t.messages[t.messages.length - 1];
    } else {
      this.recipient = lastNotSent && lastNotSent.from.length > 0 ? lastNotSent.from[0] : undefined;
      previewMessage = t.messages.length > 0 ? t.messages[t.messages.length - 1] : undefined;
    }
    this.preview = Fmt.preview(previewMessage);
    const me = mailboxStore.mailbox?.email ?? '';
    this.title = Names.threadRecipients(t, me, this.writtenByMe);
    const onlyScheduled = t.messages.length > 0 && t.messages.every((m) => m.is_scheduled_draft === true);
    if (onlyScheduled) {
      this.date = Fmt.listDate(Fmt.parse(t.messages[t.messages.length - 1].schedule_date ?? t.date));
      this.dateIcon = $r('app.media.clock_thick');
    } else if (t.snooze_state && t.snooze_end_date) {
      this.date = Fmt.listDate(Fmt.parse(t.snooze_end_date));
      this.dateIcon = $r('app.media.alarm_clock_thick');
    } else {
      this.date = Fmt.listDate(Fmt.parse(t.date));
    }
    const aliases = mailboxStore.mailbox?.aliases ?? [me];
    this.mentioned = t.messages.some((m) => !m.seen && (m.mentions ?? []).some((x) => aliases.includes(x)));
    this.messageCount = t.messages.filter((m) => !m.emoji_reaction).length;
    // Thread.recomputeOrFail: over the messages by date, the latest answered/forwarded flag wins.
    let action = t.messages.length > 0 ? '' : (t.answered ? 'reply' : (t.forwarded ? 'forward' : ''));
    t.messages.slice().sort((a, b) => Fmt.parse(a.date).getTime() - Fmt.parse(b.date).getTime()).forEach((m) => {
      if (m.answered) {
        action = 'reply';
      }
      if (m.forwarded) {
        action = 'forward';
      }
    });
    this.lastAction = action;
    if (role === 'SPAM' && this.recipient) {
      this.email = this.recipient.email;
    }
  }
}

@ComponentV2
export struct CheckboxView {
  @Param selected: boolean = false;
  @Param dim: number = 40;

  build() {
    Stack() {
      Circle()
        .width(this.dim)
        .height(this.dim)
        .fill(this.selected ? settings.primary() : Color.Transparent)
        .stroke(settings.primary())
        .strokeWidth(this.selected ? 0 : 2)
      if (this.selected) {
        Image($r('app.media.check'))
          .height(16)
          .width(16)
          .attributeModifier(iconTint($r('app.media.check'), settings.onAccent()))
      }
    }
    .width(this.dim)
    .height(this.dim)
  }
}

@ComponentV2
export struct ThreadCountIndicator {
  @Param count: number = 0;
  @Param prominent: boolean = false;

  build() {
    Text(`${this.count}`)
      .attributeModifier(this.prominent ? TS.labelMedium : TS.labelSecondary)
      .padding({ left: Pad.micro, right: Pad.micro, top: 1, bottom: 1 })
      .borderRadius(3)
      .borderWidth(1)
      .borderColor(this.prominent ? $r('app.color.textPrimaryColor') : $r('app.color.textFieldBorder'))
      .maxLines(1)
  }
}

/** ThreadCell of the iOS app. */
@ComponentV2
export struct ThreadCell {
  @Param thread: Thread | undefined = undefined;
  @Param role: string = '';
  @Param density: string = 'large';
  @Param selectionEnabled: boolean = false;
  @Param selected: boolean = false;
  @Param folderName: string = '';
  @Event onAvatar: () => void = () => {
  };

  @Builder
  details(d: ThreadCellData, t: Thread) {
    if (d.mentioned) {
      Image($r('app.media.mention_tag'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.mention_tag'), settings.primary()))
    }
    if (t.has_attachments) {
      Image($r('app.media.attachment'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.attachment'), $r('app.color.textPrimaryColor')))
    }
    if (t.flagged) {
      Image($r('app.media.star_full'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.star_full'), $r('app.color.yellowColor')))
    }
  }

  @Builder
  folderTag() {
    if (this.folderName.length > 0) {
      // MessageFolderTag (TagModifier)
      Text(this.folderName)
        .attributeModifier(TS.bodySmallSecondary)
        .maxLines(1)
        .padding({ left: Pad.micro, right: Pad.micro, top: 1, bottom: 1 })
        .borderRadius(4)
        .backgroundColor($r('app.color.textFieldColor'))
        .constraintSize({ maxWidth: 120 })
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .wordBreak(WordBreak.BREAK_ALL)
    }
  }

  @Builder
  actionIcon(d: ThreadCellData) {
    if (d.lastAction.length > 0) {
      Image(d.lastAction === 'reply' ? $r('app.media.email_reply_filled') : $r('app.media.email_forward_filled'))
        .width(16)
        .height(16)
        .attributeModifier(
          iconTint(
            d.lastAction === 'reply' ? $r('app.media.email_reply_filled') : $r('app.media.email_forward_filled'),
            $r('app.color.textSecondaryColor')
          )
        )
        .margin({ right: Pad.micro })
    }
  }

  build() {
    if (this.thread) {
      this.cell(this.thread, new ThreadCellData(this.thread, this.role))
    }
  }

  /**
   * accessibilityElement(children: .combine) of the iOS cell: selected/unread prefix (additionalAccessibilityLabel),
   * draft prefix, recipients, date, last action, subject, mention chip, preview, folder tag. The count is hidden.
   */
  label(t: Thread, d: ThreadCellData): string {
    const parts: string[] = [];
    let prefix = '';
    if (this.selected) {
      prefix += `${Res.s('contentDescriptionSelectedItem')}. `;
    }
    if (t.unseen_messages > 0) {
      prefix += Res.s('actionShortMarkAsUnread');
    }
    if (prefix.length > 0) {
      parts.push(prefix);
    }
    if (t.has_drafts) {
      parts.push(Res.s('draftPrefix'));
    }
    parts.push(d.title, d.date);
    if (d.email.length > 0) {
      parts.push(`<${d.email}>`);
    }
    if (d.lastAction === 'reply') {
      parts.push(Res.s('contentDescriptionIconReply'));
    } else if (d.lastAction === 'forward') {
      parts.push(Res.s('contentDescriptionIconForward'));
    }
    parts.push(d.subject);
    if (d.mentioned) {
      parts.push(Res.s('contentDescriptionIconMention'));
    }
    if (this.density !== 'compact') {
      parts.push(d.preview.replace(/\s+/g, ' '));
    }
    if (this.folderName.length > 0) {
      parts.push(this.folderName);
    }
    return parts.filter((p) => p.length > 0).join(', ');
  }

  @Builder
  cell(t: Thread, d: ThreadCellData) {
    Row({ space: Pad.mini }) {
      Circle()
        .width(8)
        .height(8)
        .fill(t.unseen_messages > 0 ? settings.primary() : Color.Transparent)
      if (this.density === 'large') {
        Stack() {
          if (this.selected) {
            CheckboxView({ selected: true, dim: 40 })
          } else {
            AvatarView({ info: AvatarInfo.forRecipient(d.recipient, t.bimi), dim: 40 })
          }
        }
        .margin({ right: Pad.micro })
        .onClick(() => this.onAvatar())
      } else if (this.selectionEnabled) {
        CheckboxView({ selected: this.selected, dim: 32 })
          .margin({ right: Pad.micro })
      }
      Column({ space: Pad.micro }) {
        Row({ space: Pad.mini }) {
          Row({ space: Pad.mini }) {
            if (t.has_drafts) {
              Text(Res.s('draftPrefix'))
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.redColor'))
                .maxLines(1)
                .flexShrink(0)
            }
            Text(d.title)
              .attributeModifier(TS.bodyMedium)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .wordBreak(WordBreak.BREAK_ALL)
              .flexShrink(1)
            if (d.messageCount > 1) {
              ThreadCountIndicator({ count: d.messageCount, prominent: t.unseen_messages > 0 })
                .flexShrink(0)
            }
          }
          .layoutWeight(1)
          Row({ space: Pad.micro }) {
            if (d.dateIcon) {
              Image(d.dateIcon)
                .width(16)
                .height(16)
                .attributeModifier(iconTint(d.dateIcon, $r('app.color.coralColor')))
            }
            Text(d.date)
              .fontSize(12)
              .fontColor(d.dateColor)
              .maxLines(1)
          }
          .flexShrink(0)
        }
        .width('100%')

        if (d.email.length > 0) {
          Text(`<${d.email}>`)
            .attributeModifier(TS.bodySmallSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .wordBreak(WordBreak.BREAK_ALL)
        }
        if (this.density === 'compact') {
          Row({ space: Pad.micro }) {
            this.actionIcon(d)
            Text(d.subject)
              .attributeModifier(TS.bodySmallSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .wordBreak(WordBreak.BREAK_ALL)
              .layoutWeight(1)
            this.folderTag()
            this.details(d, t)
          }
          .width('100%')
        } else {
          Row({ space: Pad.micro }) {
            this.actionIcon(d)
            Text(d.subject)
              .attributeModifier(TS.body)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .wordBreak(WordBreak.BREAK_ALL)
              .layoutWeight(1)
            this.details(d, t)
          }
          .width('100%')
          Row({ space: Pad.micro }) {
            Text(d.preview.replace(/\s+/g, ' '))
              .attributeModifier(TS.bodySmallSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .wordBreak(WordBreak.BREAK_ALL)
              .layoutWeight(1)
            this.folderTag()
          }
          .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('calc(100% - 4vp)')
    .padding({
      left: Pad.mini - 4, right: Pad.medium, top: this.density === 'compact' ? 8 : 10,
      bottom: this.density === 'compact' ? 8 : 10
    })
    .alignItems(VerticalAlign.Center)
    // SelectionBackground (.multiple): accent secondary, inset 4 on the leading side, rounded there.
    .backgroundColor(this.selected ? settings.secondary() : Color.Transparent)
    .borderRadius({ topLeft: 8, bottomLeft: 8 })
    .margin({ left: 4, top: 2, bottom: 2 })
    .accessibilityGroup(true)
    .accessibilityText(this.label(t, d))
  }
}
