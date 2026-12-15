import { i18n } from '@kit.LocalizationKit';
import { LengthMetrics } from '@kit.ArkUI';
import { Attachment, Message, Recipient } from '../../api/Models';
import { MAIL_API, MAIL_HOST } from '../../api/Api';
import { Fmt, Names } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { AvatarInfo, AvatarView } from '../components/Avatar';

/** Attendee (API: address, name, organizer, state ACCEPTED / TENTATIVE / DECLINED). */
export interface CalAttendee {
  address: string;
  name?: string;
  organizer: boolean;
  state?: string;
}

export interface CalResource {
  name: string;
}

/** CalendarEvent of the iOS app. */
export interface CalEvent {
  id: number;
  type: string;
  title: string;
  location?: string;
  fullday: boolean;
  start: string;
  end: string;
  rrule?: string;
  status?: string;
  attendees: CalAttendee[];
  bookable_resource?: CalResource;
}

/** CalendarEventResponse of the iOS app. */
export interface CalResponse {
  user_stored_event?: CalEvent;
  attachment_event?: CalEvent;
  user_stored_event_deleted?: boolean;
  attachment_event_method?: string;
}

interface CalUpdated {
  event: CalEvent;
}

class ReplyBody {
  reply: string;

  constructor(reply: string) {
    this.reply = reply;
  }
}

/** AttendeeState: the reply choices. */
export class AttendeeChoice {
  state: string;
  label: string;
  icon: Resource;
  color: ResourceColor;

  constructor(state: string, label: string, icon: Resource, color: ResourceColor) {
    this.state = state;
    this.label = label;
    this.icon = icon;
    this.color = color;
  }

  static all(): AttendeeChoice[] {
    return [
      new AttendeeChoice(
        'ACCEPTED',
        Res.s('buttonYes'),
        $r('app.media.checkmark_circle_fill'),
        $r('app.color.greenColor')
      ),
      new AttendeeChoice('TENTATIVE', Res.s('buttonMaybe'), $r('app.media.circle_questionmark_filled'),
        $r('app.color.textSecondaryColor')),
      new AttendeeChoice('DECLINED', Res.s('buttonNo'), $r('app.media.cross_circle_fill'), $r('app.color.redColor'))
    ];
  }

  static of(state: string | undefined): AttendeeChoice | undefined {
    return AttendeeChoice.all().find((c) => c.state === state);
  }
}

/** The calendar (text/calendar, .ics) attachment of a message (getFrozenCalendarAttachment). */
export function calendarAttachment(m: Message): Attachment | undefined {
  return (m.attachments ?? []).find((a) => {
    const t = (a.mime_type ?? '').toLowerCase();
    return t.startsWith('text/calendar') || t === 'application/ics' || (a.name ?? '').toLowerCase().endsWith('.ics');
  });
}

/** Constants.decodeDateCorrectly: "yyyy-MM-dd" for full days, ISO 8601 otherwise. */
function parseDate(s: string): Date {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (m) {
    return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  }
  const d = new Date(s);
  return isNaN(d.getTime()) ? new Date() : d;
}

function sameDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

function dateFull(d: Date): string {
  return new Intl.DateTimeFormat(Fmt.locale(), {
    weekday: 'long', day: 'numeric', month: 'long', year: 'numeric'
  } as Intl.DateTimeFormatOptions).format(d);
}

function dateShort(d: Date): string {
  return new Intl.DateTimeFormat(Fmt.locale(), {
    day: 'numeric', month: 'numeric', year: 'numeric'
  } as Intl.DateTimeFormatOptions).format(d);
}

function dateTime(d: Date): string {
  return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
    day: 'numeric', month: 'numeric', year: 'numeric'
  } as Intl.DateTimeFormatOptions)).format(d);
}

/** CalendarEvent.formattedDateTime */
export function formattedDateTime(e: CalEvent): string {
  const start = parseDate(e.start);
  const end = parseDate(e.end);
  if (e.fullday) {
    let computedEnd = end;
    if (!sameDay(start, end)) {
      computedEnd = new Date(end.getFullYear(), end.getMonth(), end.getDate() - 1);
    }
    const date = sameDay(start, computedEnd) ? dateFull(start) : `${dateShort(start)} - ${dateShort(computedEnd)}`;
    return `${date}\n${Res.s('calendarAllDayLong')}`;
  }
  if (sameDay(start, end)) {
    return `${dateFull(start)}\n${Fmt.time(start)} - ${Fmt.time(end)}`;
  }
  return `${dateTime(start)} -\n${dateTime(end)}`;
}

function attendeeRecipient(a: CalAttendee): Recipient {
  return { email: a.address, name: a.name ?? '' } as Recipient;
}

function isMe(a: CalAttendee): boolean {
  return a.address.toLowerCase() === (mailboxStore.mailbox?.email ?? '').toLowerCase();
}

/** Name shown for an attendee (CommonContact.fullName): contact or given name, else the address. */
export function attendeeName(a: CalAttendee): string {
  const n = Names.fullName(attendeeRecipient(a), mailboxStore.mailbox?.email ?? '');
  return n.length > 0 ? n : a.address;
}

/** AttendeeAvatarView: avatar with a border and the reply state badge. */
@ComponentV2
export struct AttendeeAvatar {
  @Param attendee: CalAttendee | undefined = undefined;

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        AvatarView({
          info: AvatarInfo.forRecipient(this.attendee ? attendeeRecipient(this.attendee) : undefined),
          dim: 32
        })
      }
      .width(33)
      .height(33)
      .borderRadius(16.5)
      .border({ width: 1, color: $r('app.color.backgroundColor') })
      .justifyContent(FlexAlign.Center)
      .margin({ right: Pad.micro, bottom: Pad.micro })
      if (AttendeeChoice.of(this.attendee?.state)) {
        Stack() {
          Image(AttendeeChoice.of(this.attendee?.state)!.icon)
            .width(15)
            .height(15)
            .attributeModifier(iconTint(AttendeeChoice.of(this.attendee?.state)!.icon,
              AttendeeChoice.of(this.attendee?.state)!.color))
        }
        .width(17)
        .height(17)
        .borderRadius(8.5)
        .backgroundColor($r('app.color.backgroundColor'))
      }
    }
  }
}

/** CalendarAllAttendeesView in its floating panel. */
@ComponentV2
export struct CalendarAllAttendees {
  @Param attendees: CalAttendee[] = [];

  build() {
    Column({ space: Pad.mini }) {
      Text(Res.s('attendeesListTitle', this.attendees.length))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.textPrimaryColor'))
        .width('100%')
        .textAlign(TextAlign.Center)
      List() {
        ForEach(this.attendees, (a: CalAttendee, i: number) => {
          ListItem() {
            // CalendarAttendeeCell
            Row({ space: Pad.mini }) {
              AttendeeAvatar({ attendee: a })
              Column() {
                if (attendeeName(a) !== a.address) {
                  Text(attendeeName(a))
                    .attributeModifier(TS.bodyMedium)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                Text(a.address)
                  .attributeModifier(TS.bodySecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
            .accessibilityGroup(true)
          }
        }, (a: CalAttendee, i: number) => `${i}_${a.address}`)
      }
      .divider({ strokeWidth: 1, color: $r('app.color.elementsColor'), startMargin: Pad.medium, endMargin: Pad.medium })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
      .constraintSize({ maxHeight: 520 })
    }
    .width('100%')
    .padding({ top: Pad.medium, bottom: Pad.medium })
  }
}

/** CalendarView (header, details, attendees, "Open my calendar") under the message header. */
@ComponentV2
export struct CalendarView {
  @Param message: Message | undefined = undefined;
  @Local response: CalResponse | undefined = undefined;
  @Local selected: string = '';
  @Local showAttendees: boolean = false;
  @Local allAttendees: boolean = false;
  @Local loadingButton: boolean = false;
  private loadedUid: string = '';

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('message')
  onMessage(): void {
    this.load();
  }

  private attachment(): Attachment | undefined {
    return this.message ? calendarAttachment(this.message) : undefined;
  }

  /** MailboxManager.calendarEvent(from:): the attachment rendered by the server (?format=render). */
  async load(): Promise<void> {
    const m = this.message;
    const a = this.attachment();
    if (!m || !a || !a.resource || this.loadedUid === m.uid) {
      return;
    }
    this.loadedUid = m.uid;
    await this.fetch();
  }

  private async fetch(): Promise<void> {
    const a = this.attachment();
    if (!a || !a.resource) {
      return;
    }
    try {
      const r = await mailboxStore.api().get<CalResponse>(`${MAIL_HOST}${a.resource}?format=render`);
      this.response = r;
      this.selected = this.me()?.state ?? '';
    } catch (e) {
      // try? await: nothing is shown
    }
  }

  /** CalendarEventResponse.frozenEvent */
  event(): CalEvent | undefined {
    return this.response?.user_stored_event ?? this.response?.attachment_event;
  }

  me(): CalAttendee | undefined {
    return (this.event()?.attendees ?? []).find((a) => isMe(a));
  }

  organizer(): CalAttendee | undefined {
    return (this.event()?.attendees ?? []).find((a) => a.organizer);
  }

  isInvitation(): boolean {
    const m = this.response?.attachment_event_method;
    return m === 'REQUEST' || m === undefined || m === null;
  }

  canReply(): boolean {
    const e = this.event();
    return !!e && this.isInvitation() && e.status !== 'CANCELLED' && this.me() !== undefined;
  }

  /** CalendarEvent.warning */
  warning(): string {
    const e = this.event();
    if (!e) {
      return '';
    }
    if (e.status === 'CANCELLED') {
      return 'cancelled';
    }
    return parseDate(e.end).getTime() < Date.now() ? 'passed' : '';
  }

  /** CalendarChoiceButton.sendReply */
  async reply(choice: AttendeeChoice): Promise<void> {
    const a = this.attachment();
    const old = this.selected;
    this.selected = choice.state;
    try {
      const stored = this.response?.user_stored_event;
      if (stored) {
        await mailboxStore.api().post<boolean>(`${MAIL_API}/pim/event/${stored.id}/reply`, new ReplyBody(choice.state));
      } else if (a && a.resource) {
        await mailboxStore.api().post<CalUpdated>(`${MAIL_HOST}${a.resource}/reply`, new ReplyBody(choice.state));
      } else {
        throw new Error('noCalendarAttachmentFound');
      }
      await this.fetch();
      this.selected = choice.state;
      appState.showSnack(Res.s('snackbarCalendarChoiceSent'));
    } catch (e) {
      this.selected = old;
      appState.showSnack(Res.s('errorCalendarChoiceCouldNotBeSent'));
    }
  }

  /** CalendarBodyView.addEventToCalendar: import the .ics if needed, then open Infomaniak Calendar. */
  async openInCalendar(): Promise<void> {
    let e = this.event();
    if (!e) {
      return;
    }
    if (!this.response?.user_stored_event || this.response?.user_stored_event_deleted === true) {
      const a = this.attachment();
      this.loadingButton = true;
      try {
        const r = await mailboxStore.api().post<CalUpdated>(`${MAIL_HOST}${a?.resource ?? ''}/import-ics`);
        e = r.event;
        await this.fetch();
      } catch (err) {
        this.loadingButton = false;
        appState.showSnack(Res.s('errorEventCouldNotBeOpenedInMyCalendar'));
        return;
      }
      this.loadingButton = false;
    }
    appState.openLink(CalendarView.eventUrl(e));
  }

  /** URLConstants.calendarEvent: the week of the event in Infomaniak Calendar. */
  static eventUrl(e: CalEvent): string {
    const start = parseDate(e.start);
    let first = 1;
    try {
      first = i18n.getCalendar(Fmt.locale() ?? i18n.System.getSystemLocale()).getFirstDayOfWeek();
    } catch (err) {
      first = 1;
    }
    const diff = (start.getDay() + 1 - first + 7) % 7;
    const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() - diff);
    const p = (n: number) => n < 10 ? `0${n}` : `${n}`;
    return `https://calendar.infomaniak.com/?event=${e.id}&view=week&from=${d.getFullYear()}-${p(
      d.getMonth() + 1
    )}-${p(d.getDate())}`;
  }

  @Builder
  label(icon: Resource, text: string, warning?: ResourceColor) {
    // CalendarLabelStyle: secondary icon and body text, or both in the warning colour.
    Row({ space: Pad.medium }) {
      Image(icon)
        .width(24)
        .height(24)
        .attributeModifier(iconTint(icon, warning ?? $r('app.color.textSecondaryColor')))
      Text(text)
        .fontSize(16)
        .fontColor(warning ?? $r('app.color.textPrimaryColor'))
        .layoutWeight(1)
    }
    .width('100%')
    .accessibilityGroup(true)
  }

  @Builder
  choiceButton(c: AttendeeChoice) {
    Row({ space: Pad.mini }) {
      Image(c.icon)
        .width(16)
        .height(16)
        .attributeModifier(iconTint(c.icon, c.color))
      Text(c.label)
        .attributeModifier(TS.bodyMediumSecondary)
    }
    .padding({ left: Pad.small, right: Pad.small, top: Pad.mini, bottom: Pad.mini })
    .borderRadius(16)
    .border({ width: 1, color: this.selected === c.state ? c.color : $r('app.color.textFieldBorder') })
    .hitTestBehavior(this.selected === c.state ? HitTestMode.None : HitTestMode.Default)
    .onClick(() => this.reply(c))
    .accessibilityGroup(true)
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .accessibilityText(c.label)
    .accessibilitySelected(this.selected === c.state)
  }

  @Builder
  allAttendeesSheet() {
    CalendarAllAttendees({ attendees: this.event()?.attendees ?? [] })
  }

  build() {
    if (this.event() && this.event()!.type === 'event') {
      Column() {
        // CalendarHeaderView
        Row({ space: Pad.mini }) {
          Image($r('app.media.logo_calendar'))
            .width(24)
            .height(24)
          Text(this.event()!.title)
            .attributeModifier(TS.bodyMedium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
        .backgroundColor($r('app.color.textFieldColor'))

        // CalendarBodyView
        Column({ space: Pad.medium }) {
          Column({ space: Pad.medium }) {
            if (this.warning() === 'cancelled') {
              this.label($r('app.media.warning_fill'), Res.s('warningEventIsCancelled'), $r('app.color.redColor'))
            } else if (this.warning() === 'passed') {
              this.label($r('app.media.warning_fill'), Res.s('warningEventHasPassed'), $r('app.color.orangeColor'))
            }
            this.label($r('app.media.calendar_badge_clock'), formattedDateTime(this.event()!))
            if (this.event()!.bookable_resource) {
              this.label($r('app.media.door'), this.event()!.bookable_resource!.name)
            } else if ((this.event()!.location ?? '').length > 0) {
              this.label($r('app.media.pin'), this.event()!.location!)
            }
            if (!this.me() && this.event()!.attendees.length > 0) {
              this.label($r('app.media.social_media'), Res.s('calendarNotInvited'))
            }
            if (this.canReply()) {
              Flex({
                wrap: FlexWrap.Wrap,
                space: { main: LengthMetrics.vp(Pad.mini), cross: LengthMetrics.vp(Pad.mini) }
              }) {
                  ForEach(AttendeeChoice.all(), (c: AttendeeChoice) => {
                    this.choiceButton(c)
                  }, (c: AttendeeChoice) => `${c.state}_${this.selected}`)
                }
                .width('100%')
            }
          }
          .padding({ left: Pad.medium, right: Pad.medium })

          if (this.event()!.attendees.length > 0) {
            // CalendarAttendeesView
            Column({ space: Pad.medium }) {
              Row({ space: Pad.mini }) {
                Text(Res.s('buttonAttendees'))
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(settings.primary())
                Image($r('app.media.chevron_up'))
                  .width(16)
                  .height(16)
                  .attributeModifier(iconTint($r('app.media.chevron_up'), settings.primary()))
                  .rotate({ angle: this.showAttendees ? 0 : 180 })
              }
              .padding({ left: Pad.medium, right: Pad.medium })
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 250 }, () => this.showAttendees = !this.showAttendees);
              })
              .accessibilityGroup(true)
              .accessibilityRole(AccessibilityRoleType.BUTTON)

              if (this.showAttendees) {
                if (this.organizer()) {
                  Row({ space: Pad.mini }) {
                    AvatarView({ info: AvatarInfo.forRecipient(attendeeRecipient(this.organizer()!)), dim: 32 })
                    Text(Res.s('calendarOrganizerName', attendeeName(this.organizer()!)))
                      .attributeModifier(TS.body)
                      .layoutWeight(1)
                  }
                  .padding({ left: Pad.medium, right: Pad.medium })
                  .accessibilityGroup(true)
                }
                Row({ space: Pad.mini }) {
                  // CalendarAttendeesStack: 3 avatars overlapping by 8, then "+n"
                  Row() {
                    ForEach(this.event()!.attendees.slice(0, 3), (a: CalAttendee, i: number) => {
                      AttendeeAvatar({ attendee: a })
                        .margin({ left: i > 0 ? -8 : 0 })
                    }, (a: CalAttendee) => `${a.address}_${a.state ?? ''}`)
                    if (this.event()!.attendees.length > 3) {
                      Text(`+${this.event()!.attendees.length - 3}`)
                        .fontSize(16)
                        .fontColor($r('app.color.backgroundSecondaryColor'))
                        .width(33)
                        .height(33)
                        .borderRadius(16.5)
                        .textAlign(TextAlign.Center)
                        .backgroundColor($r('app.color.textSecondaryColor'))
                        .border({ width: 1, color: $r('app.color.backgroundColor') })
                        .margin({ left: -8 })
                    }
                  }
                  .alignItems(VerticalAlign.Top)
                  Text(Res.s('buttonSee'))
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(settings.primary())
                }
                .padding({ left: Pad.medium - 0.5, right: Pad.medium })
                .onClick(() => this.allAttendees = true)
                .accessibilityGroup(true)
                .accessibilityRole(AccessibilityRoleType.BUTTON)
                .accessibilityText(Res.s('buttonSee'))
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .bindSheet(this.allAttendees, this.allAttendeesSheet(), {
              detents: [SheetSize.FIT_CONTENT],
              showClose: false,
              dragBar: true,
              backgroundColor: $r('app.color.backgroundSecondaryColor'),
              onDisappear: () => this.allAttendees = false
            })
          }

          // "Open my calendar" (ikBorderedProminent, regular)
          Button({ type: ButtonType.Normal }) {
            if (this.loadingButton) {
              LoadingProgress()
                .width(24)
                .height(24)
                .color(settings.onAccent())
            } else {
              Text(Res.s('buttonOpenMyCalendar'))
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(settings.onAccent())
            }
          }
          .width('100%')
          .height(40)
          .borderRadius(16)
          .backgroundColor(settings.primary())
          .enabled(!this.loadingButton)
          .onClick(() => this.openInCalendar())
          .accessibilityText(Res.s('buttonOpenMyCalendar'))
          .margin({ left: Pad.medium, right: Pad.medium })
          .width('calc(100% - 32vp)')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ top: Pad.medium, bottom: Pad.medium })
      }
      .width('100%')
      .clip(true)
      .borderRadius(16)
      .border({ width: 1, color: $r('app.color.elementsColor') })
      .margin({ bottom: Pad.medium })
    }
  }
}
