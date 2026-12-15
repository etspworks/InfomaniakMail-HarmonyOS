import { ComponentContent } from '@kit.ArkUI';
import { Message, Thread } from '../../api/Models';
import { MAIL_API, MailError } from '../../api/Api';
import { http } from '@kit.NetworkKit';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { Prefs } from '../../common/Prefs';
import { Fmt } from '../../common/Format';
import { tint } from '../../common/Tint';
import { mailboxStore } from '../../data/MailboxStore';
import { lastActionMessage, ActionsManager } from '../../data/Actions';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { localPack } from '../upsale/UpSalePanel';
import { ScheduleRequest } from '../../state/ScheduleRequest';

export { ScheduleRequest };

const MINUTE = 60000;
const DAY = 86400000;

function minimumInterval(): number {
  return 5 * MINUTE;
}

function maximumInterval(type: string): number {
  return type === 'snooze' ? 365 * DAY : 10 * 365 * DAY;
}

/** isDateInValidTimeframe (minute granularity). */
export function isDateInValidTimeframe(type: string, d: Date): boolean {
  const minute = (t: number) => Math.floor(t / MINUTE);
  const now = Date.now();
  return minute(d.getTime()) >= minute(now + minimumInterval()) && minute(d.getTime()) <= minute(now +
    maximumInterval(type));
}

function lastKey(type: string): string {
  return type === 'snooze' ? 'lastCustomSnoozeDate' : 'lastCustomScheduledDraftDate';
}

/** ISO 8601 with the local time zone offset (MailApiFetcher date encoding). */
export function isoLocal(d: Date): string {
  const p = (n: number) => n < 10 ? `0${n}` : `${n}`;
  const off = -d.getTimezoneOffset();
  const sign = off >= 0 ? '+' : '-';
  const a = Math.abs(off);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}:` +
    `${p(d.getSeconds())}${sign}${p(Math.floor(a / 60))}:${p(a % 60)}`;
}

class ScheduleOption {
  key: string;
  titleKey: string;
  icon: Resource;
  date: Date;

  constructor(key: string, titleKey: string, icon: Resource, date: Date) {
    this.key = key;
    this.titleKey = titleKey;
    this.icon = icon;
    this.date = date;
  }
}

function at(base: Date, hour: number): Date {
  return new Date(base.getFullYear(), base.getMonth(), base.getDate(), hour, 0, 0);
}

function nextMonday(hour: number): Date {
  const now = new Date();
  const start = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  let add = (8 - start.getDay()) % 7;
  if (add === 0) {
    add = 7;
  }
  return at(new Date(start.getTime() + add * DAY + 2 * 3600000), hour);
}

/** ScheduleFloatingPanelView.scheduleOptions. */
function scheduleOptions(type: string, initial: Date | undefined): ScheduleOption[] {
  const now = new Date();
  const weekend = now.getDay() === 0 || now.getDay() === 6;
  const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
  const all: ScheduleOption[] = [];
  if (!weekend) {
    all.push(new ScheduleOption('laterThisMorning', 'laterThisMorning', $r('app.media.sun_horizon'), at(now, 8)));
    all.push(new ScheduleOption('thisAfternoon', 'thisAfternoon', $r('app.media.sun_filled_righthalf'), at(now, 14)));
    all.push(new ScheduleOption('thisEvening', 'thisEvening', $r('app.media.moon'), at(now, 18)));
    all.push(new ScheduleOption('tomorrowMorning', 'tomorrowMorning', $r('app.media.sun'), at(tomorrow, 8)));
    all.push(new ScheduleOption('nextMonday', 'nextMonday', $r('app.media.arrow_backward'), nextMonday(8)));
  } else {
    all.push(new ScheduleOption('nextMondayMorning', 'mondayMorning', $r('app.media.sun'), nextMonday(8)));
    all.push(new ScheduleOption('nextMondayAfternoon', 'mondayAfternoon', $r('app.media.sun_filled_righthalf'),
      nextMonday(14)));
  }
  const minDate = Date.now() + minimumInterval();
  const seen = new Set<number>();
  if (initial) {
    seen.add(initial.getTime());
  }
  const out: ScheduleOption[] = [];
  all.forEach((o) => {
    if (o.date.getTime() >= minDate && !seen.has(o.date.getTime())) {
      seen.add(o.date.getTime());
      out.push(o);
    }
  });
  const last = Prefs.num(lastKey(type), 0);
  if (last >= minDate && !seen.has(last)) {
    out.unshift(new ScheduleOption('lastSchedule', 'lastSelectedSchedule', $r('app.media.clock_counterclockwise'),
      new Date(last)));
  }
  return out;
}

/** ScheduleFloatingPanel content: the preset dates and the custom schedule button. */
@ComponentV2
export struct SchedulePanel {
  @Param request: ScheduleRequest = new ScheduleRequest();
  @Event onClose: (custom: boolean) => void = () => {
  };
  @Local options: ScheduleOption[] = [];

  aboutToAppear(): void {
    this.options = scheduleOptions(this.request.type, this.request.initialDate);
  }

  @Builder
  row(icon: Resource, title: string) {
    Image(icon)
      .width(24)
      .height(24)
      .colorFilter(tint(settings.primary()))
      .objectFit(ImageFit.Contain)
    Text(title)
      .attributeModifier(TS.body)
      .layoutWeight(1)
      .maxLines(2)
  }

  build() {
    Column() {
      Text(this.request.type === 'snooze' ? Res.s('actionSnooze') : Res.s('scheduleSendingTitle'))
        .attributeModifier(TS.header3)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: Pad.mini, bottom: Pad.mini })
      ForEach(this.options, (o: ScheduleOption) => {
        Row({ space: Pad.medium }) {
          this.row(o.icon, Res.s(o.titleKey))
          Text(Fmt.scheduleOption(o.date))
            .attributeModifier(TS.bodySmallSecondary)
        }
        .width('100%')
        .padding(Pad.medium)
        .onClick(() => {
          this.onClose(false);
          this.request.onDate(o.date);
        })
        Divider()
          .color($r('app.color.elementsColor'))
          .margin({ left: Pad.medium, right: Pad.medium })
      }, (o: ScheduleOption) => o.key)
      // CustomScheduleButton
      Row({ space: Pad.medium }) {
        this.row($r('app.media.pencil'), Res.s('buttonCustomSchedule'))
        if (localPack() === 'myKSuiteFree') {
          Row() {
            Image($r('app.media.mks_plus_logo'))
              .height(16)
              .objectFit(ImageFit.Contain)
          }
          .padding({ left: Pad.mini, right: Pad.mini, top: 4, bottom: 4 })
          .borderRadius(20)
          .backgroundColor($r('app.color.myKSuiteBackgroundColor'))
        } else if (localPack() === 'kSuiteFree' || localPack() === 'starterPack') {
          Text(Res.s('ks_kSuiteUpgradeButton'))
            .fontSize(10)
            .fontColor(settings.primary())
            .padding({ left: Pad.mini, right: Pad.mini, top: 6, bottom: 6 })
            .borderRadius(20)
            .backgroundColor($r('app.color.myKSuiteBackgroundColor'))
        }
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(16)
          .fontColor([$r('app.color.textSecondaryColor')])
      }
      .width('100%')
      .padding(Pad.medium)
      .onClick(() => {
        const p = localPack();
        if (p === 'myKSuiteFree') {
          this.onClose(false);
          setTimeout(() => mainState.showUpgrade('myKSuite'), 300);
        } else if (p === 'kSuiteFree' || p === 'starterPack') {
          this.onClose(false);
          setTimeout(() => mainState.showUpgrade('kSuitePro'), 300);
        } else {
          this.onClose(true);
          setTimeout(() => showCustomScheduleDialog(this.request), 300);
        }
      })
    }
    .width('100%')
    .padding({ bottom: Pad.medium + appState.bottomInset })
  }
}

class CustomScheduleParams {
  request: ScheduleRequest = new ScheduleRequest();
  close: (confirmed: boolean) => void = () => {
  };
}

/** CustomScheduleAlertView: date and time pickers (compact DatePicker of iOS -> the stock picker dialogs). */
@ComponentV2
struct CustomScheduleDialog {
  @Param p: CustomScheduleParams = new CustomScheduleParams();
  @Local date: Date = new Date();
  @Local showError: boolean = false;

  aboutToAppear(): void {
    this.date = this.p.request.initialDate ?? new Date(Date.now() + minimumInterval());
  }

  setDate(d: Date): void {
    this.date = d;
    this.showError = !isDateInValidTimeframe(this.p.request.type, d);
  }

  @Builder
  chip(text: string, action: () => void) {
    Text(text)
      .attributeModifier(TS.body)
      .padding({ left: Pad.small, right: Pad.small, top: 6, bottom: 6 })
      .borderRadius(8)
      .backgroundColor($r('app.color.elementsColor'))
      .onClick(action)
  }

  build() {
    Column() {
      Text(Res.s('datePickerTitle'))
        .attributeModifier(TS.bodyMedium)
        .width('100%')
        .margin({ bottom: Pad.medium })
      Row({ space: Pad.mini }) {
        this.chip(new Intl.DateTimeFormat(Fmt.locale(), { day: 'numeric', month: 'short', year: 'numeric' } as
          Intl.DateTimeFormatOptions).format(this.date), () => {
            const max = new Date(Date.now() + maximumInterval(this.p.request.type));
            this.getUIContext().showDatePickerDialog({
              start: new Date(),
              end: max,
              selected: this.date,
              onDateAccept: (v: Date) => {
                this.setDate(new Date(v.getFullYear(), v.getMonth(), v.getDate(), this.date.getHours(),
                  this.date.getMinutes()));
              }
            });
          })
        this.chip(Fmt.time(this.date), () => {
          this.getUIContext().showTimePickerDialog({
            selected: this.date,
            useMilitaryTime: Fmt.is24h(),
            onAccept: (v: TimePickerResult) => {
              const d = new Date(this.date.getFullYear(), this.date.getMonth(), this.date.getDate(), v.hour ?? 0,
                v.minute ?? 0);
              this.setDate(d);
            }
          });
        })
      }
      .width('100%')
      Text(this.p.request.type === 'snooze' ? Res.s('errorScheduledSnoozeDelayTooShort', 5) :
        Res.s('errorScheduleDelayTooShort', 5))
        .attributeModifier(TS.labelError)
        .width('100%')
        .margin({ top: Pad.micro, bottom: Pad.mini })
        .opacity(this.showError ? 1 : 0)
      // ModalButtonsView
      Row({ space: Pad.large }) {
        Text(Res.s('buttonCancel'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .onClick(() => this.p.close(false))
        Text(this.p.request.isUpdating ? Res.s('buttonModify') : Res.s('buttonConfirm'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.showError ? $r('app.color.textTertiaryColor') : settings.primary())
          .onClick(() => {
            if (!isDateInValidTimeframe(this.p.request.type, this.date)) {
              this.showError = true;
              return;
            }
            Prefs.set(lastKey(this.p.request.type), this.date.getTime());
            this.p.close(true);
            this.p.request.onDate(this.date);
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
    }
    .padding(Pad.large)
    .width('90%')
    .constraintSize({ maxWidth: 440 })
    .borderRadius(16)
    .backgroundColor($r('app.color.backgroundTertiaryColor'))
  }
}

@Builder
  function customScheduleBuilder(p: CustomScheduleParams) {
  CustomScheduleDialog({ p: p })
}

/** The custom alert; Cancel shows the floating panel again (panelShouldBeShown). */
export function showCustomScheduleDialog(r: ScheduleRequest): void {
  const ui = appState.ui;
  if (!ui) {
    return;
  }
  const p = new CustomScheduleParams();
  p.request = r;
  const content = new ComponentContent(ui, wrapBuilder(customScheduleBuilder), p);
  let closed = false;
  p.close = (confirmed: boolean) => {
    if (closed) {
      return;
    }
    closed = true;
    ui.getPromptAction().closeCustomDialog(content);
    if (!confirmed) {
      setTimeout(() => mainState.showSchedule(r), 300);
    }
  };
  ui.getPromptAction().openCustomDialog(content, {
    alignment: DialogAlignment.Center,
    autoCancel: true,
    onWillDismiss: () => {
      if (!closed) {
        closed = true;
        ui.getPromptAction().closeCustomDialog(content);
        r.onDismiss();
      }
    }
  });
}

class SnoozeBody {
  end_date: string;
  uids: string[];

  constructor(end: string, uids: string[]) {
    this.end_date = end;
    this.uids = uids;
  }
}

class SnoozeUpdateBody {
  end_date: string;
  uuids: string[];

  constructor(end: string, uuids: string[]) {
    this.end_date = end;
    this.uuids = uuids;
  }
}

class EndDateBody {
  end_date: string;

  constructor(end: string) {
    this.end_date = end;
  }
}

class UuidsBody {
  uuids: string[];

  constructor(uuids: string[]) {
    this.uuids = uuids;
  }
}

interface SnoozeActionsResponse {
  snooze_actions?: Record<string, Object>;
}

interface UpdatedResponse {
  updated?: string[];
}

interface CancelledResponse {
  cancelled?: string[];
}

function isSnoozed(m: Message): boolean {
  return m.snooze_state === 'snoozed' && !!m.snooze_end_date && !!m.snooze_uuid;
}

/** lastMessagesToExecuteAction for the snooze actions. */
export function snoozeTargets(threads: Thread[], messages: Message[], single: boolean): Message[] {
  if (single || threads.length === 0) {
    return messages;
  }
  const out: Message[] = [];
  threads.forEach((t) => {
    const m = lastActionMessage(t.messages);
    if (m) {
      out.push(m);
    }
  });
  return out;
}

/** Snooze end date shown as the initial date when modifying. */
export function snoozeEndDate(threads: Thread[], messages: Message[]): Date | undefined {
  const t = threads.find((x) => !!x.snooze_end_date);
  if (t?.snooze_end_date) {
    return Fmt.parse(t.snooze_end_date);
  }
  const m = messages.find((x) => !!x.snooze_end_date);
  return m?.snooze_end_date ? Fmt.parse(m.snooze_end_date) : undefined;
}

function chunks<T>(a: T[], n: number): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < a.length; i += n) {
    out.push(a.slice(i, i + n));
  }
  return out;
}

function showSnoozed(count: number, d: Date): void {
  appState.showSnack(count === 0 ? Res.s('errorUnknown') : Res.s('snackbarSnoozeSuccess', Fmt.snoozeSnackbar(d)));
}

function afterSnoozeChange(threads: Thread[], leftFolder: boolean): void {
  if (leftFolder) {
    threads.forEach((t) => {
      if (t.folderId) {
        mailboxStore.removeThreads(t.folderId, [t.uid]);
      }
    });
  }
  mainState.refreshToken++;
  mailboxStore.refreshAllFolders().then(() => mailboxStore.refreshCountedFolders()).catch(() => {
  });
}

/** ActionsManager.performSnooze. Returns true when the threads were newly snoozed (they leave the inbox). */
export async function performSnooze(threads: Thread[], messages: Message[], d: Date): Promise<boolean> {
  const base = `${MAIL_API}/mail/${mailboxStore.uuid}/snoozes`;
  const end = isoLocal(d);
  try {
    if (messages.length > 0 && messages.every((m) => isSnoozed(m))) {
      if (messages.length === 1) {
        await mailboxStore.api().put<Object>(`${base}/${messages[0].snooze_uuid}`, new EndDateBody(end));
        showSnoozed(1, d);
      } else {
        let n = 0;
        for (const c of chunks(messages.map((m) => m.snooze_uuid ?? ''), 100)) {
          const r = await mailboxStore.api().put<UpdatedResponse>(base, new SnoozeUpdateBody(end, c));
          n += r?.updated?.length ?? 0;
        }
        showSnoozed(n, d);
      }
      afterSnoozeChange(threads, false);
      return false;
    }
    let n = 0;
    for (const c of chunks(ActionsManager.uids(messages), 100)) {
      const r = await mailboxStore.api().post<SnoozeActionsResponse>(base, new SnoozeBody(end, c));
      n += r?.snooze_actions ? Object.keys(r.snooze_actions).length : 0;
    }
    showSnoozed(n, d);
    afterSnoozeChange(threads, n > 0);
    return n > 0;
  } catch (e) {
    showError(e as Object);
    return false;
  }
}

function showError(e: Object): void {
  appState.showSnack(e instanceof MailError ? e.localized() : Res.s('errorUnknown'));
}

/** performDeleteSnooze (cancel snooze): the threads go back to the inbox. */
export async function performCancelSnooze(threads: Thread[], messages: Message[]): Promise<boolean> {
  const base = `${MAIL_API}/mail/${mailboxStore.uuid}/snoozes`;
  try {
    let n = 0;
    if (messages.length === 1) {
      await mailboxStore.api().del<Object>(`${base}/${messages[0].snooze_uuid ?? ''}`);
      n = 1;
    } else {
      for (const c of chunks(messages.map((m) => m.snooze_uuid ?? '').filter((u) => u.length > 0), 100)) {
        const r = await mailboxStore.api().full<CancelledResponse>(base, http.RequestMethod.DELETE, new UuidsBody(c));
        n += r.data?.cancelled?.length ?? 0;
      }
    }
    appState.showSnack(n === 0 ? Res.s('errorUnknown') : Res.p('snackbarUnsnoozeSuccess', n, n));
    const inSnoozed = threads.some((t) => t.folderId === mailboxStore.folderWithRole('SNOOZED')?.id);
    afterSnoozeChange(threads, inSnoozed && n > 0);
    return inSnoozed && n > 0;
  } catch (e) {
    showError(e as Object);
    return false;
  }
}
