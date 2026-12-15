import { PushNotifications } from '../../common/PushNotifications';
import { ColorMetrics, SegmentButtonV2Items, TabSegmentButtonV2 } from '@kit.ArkUI';
import { API_HOST } from '../../api/Api';
import { Mailbox, Signature, SignatureResponse } from '../../api/Models';
import { notificationManager } from '@kit.NotificationKit';
import { Prefs } from '../../common/Prefs';
import { Res } from '../../common/Res';
import { appLock } from '../../common/AppLock';
import { AppLanguage } from '../../common/AppLanguage';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { accountManager } from '../../data/AccountManager';
import { Act, MailAction } from '../../data/Actions';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { Dialogs } from '../components/Dialogs';
import { SheetCard, SheetHeader } from '../components/Sheet';
import { FallbackPage } from '../main/Routes';
import { MyKSuiteDashboardPage } from './MyKSuiteDashboard';
import { AccountManagementPage, DataManagementPage } from './PrivacyAccountPages';
import {
  SettingsDivider, SettingsHeader, SettingsOption, SettingsOptionCell, SettingsSectionTitle, SettingsSubMenuCell,
  SettingsToggleCell
} from './SettingsCells';

interface DefaultSignatureBody {
  default_signature_id: number | null;
}

interface MyKSuiteInfo {
  is_free: boolean;
}

/** A SettingsOptionView: the values of one setting. */
export class OptionSpec {
  title: string = '';
  subtitle: string = '';
  options: SettingsOption[] = [];
  key: string = '';
  extra: string = '';
  get: () => string = () => '';
  set: (v: string) => void = () => {
  };
}

function delayTitle(n: number): string {
  return n === 0 ? Res.s('settingsDisabled') : Res.s('settingsDelaySeconds', n);
}

function cancelDelaySpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsCancellationPeriodTitle');
  o.subtitle = Res.s('settingsCancellationPeriodDescription');
  o.options = [0, 10, 15, 20, 25, 30].map((n) => new SettingsOption(`${n}`, delayTitle(n)));
  o.get = () => `${settings.cancelDelay}`;
  o.set = (v: string) => settings.update('cancelDelay', Number(v));
  return o;
}

function externalContentSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsExternalContentTitle');
  o.subtitle = Res.s('settingsExternalContentDescription');
  o.options = [new SettingsOption('always', Res.s('settingsOptionAlways')),
  new SettingsOption('askMe', Res.s('settingsOptionAskMe'))];
  o.get = () => settings.externalContent;
  o.set = (v: string) => settings.update('externalContent', v);
  return o;
}

function themeTitle(v: string): string {
  return v === 'light' ?
    Res.s('core_themeLight') :
    (v === 'dark' ? Res.s('core_themeDark') : Res.s('core_themeSystem'));
}

function themeSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('core_themeTitle');
  o.subtitle = Res.s('settingsThemeDescription');
  o.options = [new SettingsOption('light', themeTitle('light'), $r('app.media.theme_light')),
  new SettingsOption('dark', themeTitle('dark'), $r('app.media.theme_dark')),
  new SettingsOption('system', themeTitle('system'), $r('app.media.theme_tel'))];
  o.extra = 'darkMode';
  o.get = () => settings.theme;
  o.set = (v: string) => {
    settings.update('theme', v);
    settings.applyTheme(appState.ctx);
  };
  return o;
}

function languageTitle(v: string): string {
  return v === 'default' ? Res.s('core_themeSystem') : AppLanguage.nameOf(v);
}

function languageSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsLanguageTitle');
  o.options = ['default'].concat(AppLanguage.TAGS)
    .map((t) => new SettingsOption(t, languageTitle(t), undefined, '', false));
  o.get = () => AppLanguage.current();
  o.set = (v: string) => AppLanguage.apply(v);
  return o;
}

function accentTitle(v: string): string {
  return v === 'blue' ? Res.s('accentColorBlueTitle') : Res.s('accentColorPinkTitle');
}

function accentSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsAccentColor');
  o.subtitle = Res.s('settingsAccentColorDescription');
  o.options = [new SettingsOption('pink', accentTitle('pink'), $r('app.media.color_pink'), '', false),
  new SettingsOption('blue', accentTitle('blue'), $r('app.media.color_blue'), '', false)];
  o.get = () => settings.isPink() ? 'pink' : 'blue';
  o.set = (v: string) => settings.setAccent(v);
  return o;
}

const AUTO_ADVANCE: string[] = ['previousThread', 'followingThread', 'listOfThread', 'naturalThread'];

function autoAdvanceKey(v: string): string {
  return v === 'previousThread' ? 'PreviousThread' : (v === 'followingThread' ? 'FollowingThread' :
    (v === 'naturalThread' ? 'NaturalThread' : 'ListOfThreads'));
}

function autoAdvanceSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsAutoAdvanceTitle');
  o.subtitle = Res.s('settingsAutoAdvanceDescription');
  const icons: Resource[] = [$r('app.media.arrow_up'), $r('app.media.arrow_down'), $r('app.media.list_conversation'),
  $r('app.media.double_arrows_synchronize')];
  o.options = AUTO_ADVANCE.map((
    v,
    i
  ) => new SettingsOption(v, Res.s(`settingsAutoAdvance${autoAdvanceKey(v)}Title`), icons[i],
    v === 'naturalThread' ? Res.s('settingsAutoAdvanceNaturalThreadHint') : ''));
  o.get = () => settings.autoAdvance;
  o.set = (v: string) => settings.update('autoAdvance', v);
  return o;
}

function threadModeTitle(v: string): string {
  return v === 'message' ? Res.s('settingsOptionThreadModeMessage') : Res.s('settingsOptionThreadModeConversation');
}

function threadModeSpec(): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s('settingsThreadModeTitle');
  o.subtitle = Res.s('settingsSelectDisplayModeDescription');
  o.options = [new SettingsOption('conversation', threadModeTitle('conversation'), $r('app.media.conversation_email')),
  new SettingsOption('message', threadModeTitle('message'), $r('app.media.single_email'))];
  o.get = () => settings.threadMode;
  o.set = (v: string) => {
    // SettingsThreadModeView: confirmation, then the local data is rebuilt.
    Dialogs.confirm(Res.s('settingsThreadModeWarningTitle', threadModeTitle(v)),
      Res.s('settingsThreadModeWarningDescription'), Res.s('buttonConfirm'), () => {
        settings.update('threadMode', v);
        mailboxStore.resetThreads();
        mainState.refreshToken++;
      }, false);
  };
  return o;
}

/** SwipeType: the settings key and title of each swipe. */
class SwipeType {
  key: string;
  titleKey: string;
  excluded: string;

  constructor(key: string, titleKey: string, excluded: string) {
    this.key = key;
    this.titleKey = titleKey;
    this.excluded = excluded;
  }
}

const SWIPE_LEADING = new SwipeType('swipeShortRight', 'settingsSwipeShortRight', 'swipeLongRight');
const SWIPE_FULL_LEADING = new SwipeType('swipeLongRight', 'settingsSwipeLongRight', 'swipeShortRight');
const SWIPE_TRAILING = new SwipeType('swipeShortLeft', 'settingsSwipeShortLeft', 'swipeLongLeft');
const SWIPE_FULL_TRAILING = new SwipeType('swipeLongLeft', 'settingsSwipeLongLeft', 'swipeShortLeft');

function swipeValue(key: string): string {
  switch (key) {
    case 'swipeShortRight':
      return settings.swipeLeading;
    case 'swipeLongRight':
      return settings.swipeFullLeading;
    case 'swipeShortLeft':
      return settings.swipeTrailing;
    default:
      return settings.swipeFullTrailing;
  }
}

/** The action of a swipe setting, keeping the iOS raw values. */
function swipeAction(key: string): MailAction {
  return Act.fromSwipeSetting(swipeValue(key));
}

const SWIPE_IDS: string[] = ['delete', 'archive', 'markAsRead', 'openMovePanel', 'star', 'snooze', 'spam',
  'swipeQuickAction', 'none'];

function swipeSpec(t: SwipeType): OptionSpec {
  const o = new OptionSpec();
  o.title = Res.s(t.titleKey);
  // ActionsProvider.allAvailableSwipeActions minus the other swipe of the same edge (except none).
  const excluded = swipeAction(t.excluded).id;
  o.options = SWIPE_IDS
    .filter((id) => id !== 'snooze' || mailboxStore.isAvailable('snooze'))
    .map((id) => new SettingsOption(id, Act.fromSwipeSetting(id).title))
    .filter((op) => op.value === 'none' || Act.fromSwipeSetting(op.value).id !== excluded);
  o.get = () => {
    const a = swipeAction(t.key);
    return SWIPE_IDS.find((id) => Act.fromSwipeSetting(id).id === a.id) ?? 'none';
  };
  o.set = (v: string) => settings.update(t.key, v);
  return o;
}

/** SettingsOptionView. */
@ComponentV2
struct OptionPage {
  @Param spec: OptionSpec = new OptionSpec();
  @Event onBack: () => void = () => {
  };

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: this.spec.title, onBack: () => this.onBack() })
        List() {
          if (this.spec.subtitle.length > 0) {
            ListItem() {
              SettingsSectionTitle({ title: this.spec.subtitle })
            }
          }
          ForEach(this.spec.options, (op: SettingsOption, i: number) => {
            ListItem() {
              SettingsOptionCell({
                option: op,
                selected: this.spec.get() === op.value,
                isLast: i === this.spec.options.length - 1,
                action: () => this.spec.set(op.value)
              })
            }
          }, (op: SettingsOption) => op.value)
          if (this.spec.extra === 'darkMode') {
            ListItem() {
              SettingsToggleCell({
                title: Res.s('settingsEnableMailDarkMode'),
                isOn: settings.shouldAdaptMailToDarkMode,
                onChange: (on: boolean) => settings.update('shouldAdaptMailToDarkMode', on)
              })
            }
          }
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

function densityTitle(v: string): string {
  return v === 'compact' ?
    Res.s('settingsDensityOptionCompact') :
    (v === 'normal' ? Res.s('settingsDensityOptionNormal') :
      Res.s('settingsDensityOptionLarge'));
}

const DENSITIES: string[] = ['compact', 'normal', 'large'];

/** SettingsThreadDensityOptionView: segmented picker and the preview image (saved when leaving). */
@ComponentV2
struct DensityPage {
  @Local selected: number = Math.max(0, DENSITIES.indexOf(settings.threadDensity));
  @Event onBack: () => void = () => {
  };
  private items: SegmentButtonV2Items = new SegmentButtonV2Items(DENSITIES.map((d) => {
    const r: SegmentItem = { text: densityTitle(d) };
    return r;
  }));

  image(): Resource {
    const pink = settings.isPink();
    switch (DENSITIES[this.selected]) {
      case 'compact':
        return pink ? $r('app.media.density_compact_pink') : $r('app.media.density_compact_blue');
      case 'normal':
        return pink ? $r('app.media.density_normal_pink') : $r('app.media.density_normal_blue');
      default:
        return pink ? $r('app.media.density_large_pink') : $r('app.media.density_large_blue');
    }
  }

  leave(): void {
    settings.update('threadDensity', DENSITIES[this.selected]);
    this.onBack();
  }

  aboutToDisappear(): void {
    settings.update('threadDensity', DENSITIES[this.selected]);
  }

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('settingsThreadListDensityTitle'), onBack: () => this.leave() })
        SettingsSectionTitle({ title: Res.s('settingsSelectDisplayModeDescription') })
        TabSegmentButtonV2({
          items: this.items,
          selectedIndex: this.selected,
          $selectedIndex: (i: number) => {
            this.getUIContext().animateTo({ duration: 250 }, () => this.selected = i);
          },
          // ikSegmentedControl: accent colours.
          buttonBackgroundColor: ColorMetrics.resourceColor(settings.secondary()),
          itemSelectedBackgroundColor: ColorMetrics.resourceColor(settings.primary()),
          itemFontColor: ColorMetrics.resourceColor(settings.primary()),
          itemSelectedFontColor: ColorMetrics.resourceColor(settings.onAccent())
        })
          .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.large })
        Image(this.image())
          .width('100%')
          .objectFit(ImageFit.Contain)
          .padding({ left: Pad.medium, right: Pad.medium })
          .shadow({ radius: 6, color: '#26000000' })
          .accessibilityLevel('no')
        Blank()
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.leave();
      return true;
    })
  }
}

interface SegmentItem {
  text: string;
}

/** SwipeConfigCell: preview of the two swipe actions of an edge. */
@ComponentV2
struct SwipeConfigCell {
  @Param leading: boolean = true;

  @Builder
  skeleton(leading: boolean) {
    if (leading) {
      Row({ space: 16 }) {
        Column() {
          Circle()
            .width(30)
            .height(30)
            .fill('#AEAEB2')
          Blank()
        }
        .height('100%')
        Column({ space: 6 }) {
          Column()
            .width(72)
            .height(12)
            .borderRadius(6)
            .backgroundColor('#AEAEB2')
          Column()
            .width('100%')
            .height(8)
            .borderRadius(4)
            .backgroundColor('#AEAEB2')
          Column()
            .width('100%')
            .height(8)
            .borderRadius(4)
            .backgroundColor('#AEAEB2')
          Blank()
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .height('100%')
      }
      .layoutWeight(1)
      .height(80)
      .padding({ left: 16, top: 16, bottom: 16 })
    } else {
      Row({ space: 24 }) {
        Column({ space: 6 }) {
          Column()
            .width('100%')
            .height(8)
            .borderRadius(4)
            .backgroundColor('#AEAEB2')
          Column()
            .width(50)
            .height(8)
            .borderRadius(4)
            .backgroundColor('#AEAEB2')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .padding({ top: 40 })
        .height('100%')
        Column({ space: 6 }) {
          Column()
            .width(40)
            .height(8)
            .borderRadius(4)
            .backgroundColor('#AEAEB2')
          Blank()
        }
        .height('100%')
        .padding({ top: 16 })
      }
      .layoutWeight(1)
      .height(80)
      .padding({ right: 16 })
    }
  }

  // Reads the setting inside (builder parameters are copies).
  @Builder
  actionCell(key: string, first: boolean) {
    Stack() {
      if (swipeAction(key).id === 'noAction') {
        Text(Res.s('settingsSwipeActionToDefine'))
          .attributeModifier(TS.bodySmall)
          .textAlign(TextAlign.Center)
      } else {
        Image(swipeAction(key).icon)
          .width(24)
          .height(24)
          .fillColor(Color.White)
      }
    }
    .width(80)
    .height(80)
    .backgroundColor(swipeAction(key).id === 'noAction' ?
      (first ? $r('app.color.elementsColor') : $r('app.color.textTertiaryColor')) :
      (swipeAction(key).tint ?? $r('app.color.grayActionColor')))
  }

  build() {
    Column() {
      Row() {
        if (!this.leading) {
          this.skeleton(false)
        }
        if (this.leading) {
          this.actionCell('swipeLongRight', true)
          this.actionCell('swipeShortRight', false)
        } else {
          this.actionCell('swipeShortLeft', true)
          this.actionCell('swipeLongLeft', false)
        }
        if (this.leading) {
          this.skeleton(true)
        }
      }
      .width('100%')
      .height(80)
      .borderRadius(15)
      .clip(true)
      .backgroundColor($r('app.color.backgroundSecondaryColor'))
      .shadow({ radius: 4, color: '#40000000' })
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
    .accessibilityLevel('no')
  }
}

/** SettingsSwipeActionsView. */
@ComponentV2
struct SwipePage {
  @Event onBack: () => void = () => {
  };
  @Event open: (t: SwipeType) => void = () => {
  };

  icon(t: SwipeType): Resource {
    const pink = settings.isPink();
    switch (t.key) {
      case 'swipeShortRight':
        return pink ? $r('app.media.short_right_pink') : $r('app.media.short_right_blue');
      case 'swipeLongRight':
        return pink ? $r('app.media.long_right_pink') : $r('app.media.long_right_blue');
      case 'swipeShortLeft':
        return pink ? $r('app.media.short_left_pink') : $r('app.media.short_left_blue');
      default:
        return pink ? $r('app.media.long_left_pink') : $r('app.media.long_left_blue');
    }
  }

  @Builder
  cell(t: SwipeType) {
    SettingsSubMenuCell({
      title: Res.s(t.titleKey), subtitle: swipeAction(t.key).title, icon: this.icon(t),
      action: () => this.open(t)
    })
  }

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('settingsSwipeActionsTitle'), onBack: () => this.onBack() })
        Scroll() {
          Column() {
            SettingsSectionTitle({ title: Res.s('settingsSwipeDescription') })
            this.cell(SWIPE_LEADING)
            this.cell(SWIPE_FULL_LEADING)
            SwipeConfigCell({ leading: true })
            SettingsDivider()
            this.cell(SWIPE_TRAILING)
            this.cell(SWIPE_FULL_TRAILING)
            SwipeConfigCell({ leading: false })
          }
          .padding({ bottom: appState.bottomInset + Pad.medium })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

/** MailboxSettingsView. */
@ComponentV2
struct MailboxSettingsPage {
  @Param mailbox: Mailbox | undefined = undefined;
  @Event onBack: () => void = () => {
  };
  @Event openSignatures: () => void = () => {
  };

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: this.mailbox?.email_idn || this.mailbox?.email || '', onBack: () => this.onBack() })
        SettingsSectionTitle({ title: Res.s('settingsSectionGeneral') })
        SettingsSubMenuCell({ title: Res.s('settingsMailboxGeneralSignature'), action: () => this.openSignatures() })
        SettingsToggleCell({
          title: Res.s('settingsSendAcknowledgementTitle'),
          subtitle: Res.s('settingsSendAcknowledgementSubtitle'),
          isOn: settings.acknowledgement,
          onChange: (on: boolean) => settings.update('acknowledgement', on)
        })
        Blank()
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

/** MailboxSignatureSettingsView. */
@ComponentV2
struct SignaturesPage {
  @Param mailbox: Mailbox | undefined = undefined;
  @Event onBack: () => void = () => {
  };
  @Local signatures: Signature[] = [];

  aboutToAppear(): void {
    this.refresh();
  }

  url(): string {
    const m = this.mailbox;
    return m ? `${API_HOST}/1/mail_hostings/${m.hosting_id}/mailboxes/${m.mailbox}/signatures` : '';
  }

  async refresh(): Promise<void> {
    if (!this.mailbox) {
      return;
    }
    try {
      const res = await mailboxStore.api().get<SignatureResponse>(this.url());
      this.signatures = res.signatures ?? [];
    } catch (e) {
    }
  }

  /** The default signature of a my kSuite free mailbox can't be removed. */
  limited(): boolean {
    return this.signatures.some((s) => s.is_default) &&
      this.mailbox?.is_free === true &&
      this.mailbox?.is_limited === true;
  }

  async setDefault(s: Signature | undefined): Promise<void> {
    if (s?.is_default === true || (s === undefined && !this.signatures.some((x) => x.is_default))) {
      return;
    }
    try {
      const body: DefaultSignatureBody = { default_signature_id: s ? s.id : null };
      await mailboxStore.api().post<Object>(`${this.url()}/set_defaults`, body);
      await this.refresh();
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    }
  }

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('settingsSignatureTitle'), onBack: () => this.onBack() })
        List() {
          ListItem() {
            SettingsSectionTitle({ title: Res.s('settingsSignatureDescription') })
          }
          ListItem() {
            Stack({ alignContent: Alignment.End }) {
              SettingsOptionCell({
                option: new SettingsOption('none', Res.s('selectSignatureNone')),
                selected: !this.signatures.some((s) => s.is_default),
                isLast: this.signatures.length === 0,
                action: () => {
                  if (this.limited()) {
                    mainState.showUpgrade('myKSuite');
                  } else {
                    this.setDefault(undefined);
                  }
                }
              })
              if (this.limited()) {
                // MyKSuitePlusChip
                Row() {
                  Image($r('app.media.mks_plus_logo'))
                    .height(16)
                    .objectFit(ImageFit.Contain)
                }
                .padding({ left: Pad.mini, right: Pad.mini, top: 4, bottom: 4 })
                .borderRadius(20)
                .backgroundColor($r('app.color.myKSuiteBackgroundColor'))
                .margin({ right: Pad.medium })
                .hitTestBehavior(HitTestMode.Transparent)
                .accessibilityLevel('no')
              }
            }
          }
          ForEach(this.signatures, (s: Signature, i: number) => {
            ListItem() {
              SettingsOptionCell({
                option: new SettingsOption(`${s.id}`, s.name),
                selected: s.is_default,
                isLast: i === this.signatures.length - 1,
                action: () => this.setDefault(s)
              })
            }
          }, (s: Signature) => `${s.id}_${s.is_default}`)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

/** UserDefaults notificationsEnabled-<userId> and the stored subscription topics (InfomaniakNotifications). */
export class NotificationPrefs {
  static enabled(userId: number): boolean {
    return Prefs.bool(`notificationsEnabled-${userId}`, true);
  }

  static setEnabled(userId: number, v: boolean): void {
    Prefs.set(`notificationsEnabled-${userId}`, v);
  }

  /** Mailbox.notificationTopicName for each mailbox of the user until the user changes them. */
  static topics(userId: number): string[] {
    const raw = Prefs.str(`notificationTopics-${userId}`, '');
    if (raw.length > 0) {
      return JSON.parse(raw) as string[];
    }
    return accountManager.mailboxes(userId).map((m) => `mailbox-${m.mailbox_id}`);
  }

  static setTopics(userId: number, topics: string[]): void {
    Prefs.set(`notificationTopics-${userId}`, JSON.stringify(topics));
    // updateTopicsForCurrentUserIfNeeded
    PushNotifications.updateTopicsIfNeeded(userId, topics);
  }
}

function systemNotificationsEnabled(): boolean {
  try {
    return notificationManager.isNotificationEnabledSync();
  } catch (e) {
    return false;
  }
}

/** DeeplinkConstants.presentsNotificationSettings: the system notification settings of the app. */
function openNotificationSettings(done?: () => void): void {
  if (!appState.ctx) {
    return;
  }
  // The system page is a modal over the app: no foreground event when it closes.
  notificationManager.openNotificationSettings(appState.ctx).then(() => done?.()).catch(() => done?.());
}

/** SettingsNotificationsView. */
@ComponentV2
struct NotificationsPage {
  @Event onBack: () => void = () => {
  };
  @Local notifOn: boolean = NotificationPrefs.enabled(accountManager.currentUserId);
  @Local topics: string[] = NotificationPrefs.topics(accountManager.currentUserId);
  @Local showWarning: boolean = !systemNotificationsEnabled();

  aboutToAppear(): void {
    // sceneLifecycle(willEnterForeground:): the warning follows the system setting.
    appState.ctx?.getApplicationContext().on('applicationStateChange', {
      onApplicationForeground: () => this.showWarning = !systemNotificationsEnabled(),
      onApplicationBackground: () => {
      }
    });
    // SettingsNotificationToggleCell.onAppear sets the stored value: with the system permission off the page turns it
    // off and shows the instructions alert.
    if (this.notifOn && this.showWarning) {
      this.notifOn = false;
      this.topics = [];
      NotificationPrefs.setEnabled(accountManager.currentUserId, false);
      NotificationPrefs.setTopics(accountManager.currentUserId, this.topics);
      this.showInstructions();
    }
  }

  /** SettingsNotificationsInstructionsView (mailCustomAlert). */
  showInstructions(): void {
    Dialogs.confirm(Res.s('alertNotificationsDisabledTitle'),
      Res.s('alertNotificationsDisabledDescription').replace(/\*\*/g, ''),
      Res.s('alertNotificationsDisabledButton'), () => openNotificationSettings(() => this.refreshSystem()), false);
  }

  private poll: number = -1;

  /** The system modal gives no close event: check again each second for a minute. */
  refreshSystem(): void {
    this.showWarning = !systemNotificationsEnabled();
    clearInterval(this.poll);
    let left = 60;
    this.poll = setInterval(() => {
      this.showWarning = !systemNotificationsEnabled();
      left--;
      if (!this.showWarning || left <= 0) {
        clearInterval(this.poll);
      }
    }, 1000);
  }

  aboutToDisappear(): void {
    clearInterval(this.poll);
    NotificationPrefs.setTopics(accountManager.currentUserId, this.topics);
  }

  setEnabled(on: boolean): void {
    if (on && this.showWarning) {
      // SettingsNotificationsInstructionsView
      this.notifOn = false;
      this.showInstructions();
      return;
    }
    this.notifOn = on;
    NotificationPrefs.setEnabled(accountManager.currentUserId, on);
    if (!on) {
      this.topics = [];
    } else if (this.topics.length === 0) {
      this.topics = accountManager.mailboxes(accountManager.currentUserId).map((m) => `mailbox-${m.mailbox_id}`);
    }
    NotificationPrefs.setTopics(accountManager.currentUserId, this.topics);
  }

  setTopic(topic: string, on: boolean): void {
    this.topics = on ? this.topics.filter((t) => t !== topic).concat([topic]) : this.topics.filter((t) => t !== topic);
    NotificationPrefs.setTopics(accountManager.currentUserId, this.topics);
  }

  build() {
    NavDestination() {
      Column() {
        SettingsHeader({ title: Res.s('settingsMailboxGeneralNotifications'), onBack: () => this.onBack() })
        Scroll() {
          Column() {
            if (this.showWarning) {
              Column({ space: Pad.mini }) {
                Text(Res.s('warningNotificationsDisabledDescription'))
                  .attributeModifier(TS.bodySecondary)
                  .width('100%')
                Text(Res.s('warningNotificationsDisabledButton'))
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(settings.primary())
                  .onClick(() => openNotificationSettings(() => this.refreshSystem()))
              }
              .alignItems(HorizontalAlign.Start)
              .padding(Pad.medium)
              .borderRadius(8)
              .backgroundColor($r('app.color.backgroundBlueNavBarColor'))
              .margin(Pad.medium)
            }
            SettingsSectionTitle({ title: Res.s('ability_label') })
            SettingsToggleCell({
              title: Res.s('settingsEnableNotifications'), isOn: this.notifOn,
              onChange: (on: boolean) => this.setEnabled(on)
            })
            if (this.notifOn) {
              ForEach(accountManager.mailboxes(accountManager.currentUserId), (m: Mailbox) => {
                SettingsToggleCell({
                  title: m.email_idn || m.email,
                  isOn: this.topics.includes(`mailbox-${m.mailbox_id}`),
                  onChange: (on: boolean) => this.setTopic(`mailbox-${m.mailbox_id}`, on)
                })
              }, (m: Mailbox) => `${m.mailbox_id}`)
            }
          }
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.onBack();
      return true;
    })
  }
}

/** SettingsNavigationView + SettingsView, shown as a page sheet. */
@ComponentV2
export struct SettingsView {
  @Local myKSuite: string = '';
  @Local myKSuiteMailbox: Mailbox | undefined = undefined;
  @Local appLockAvailable: boolean = appLock.isAvailable();
  private stack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.loadMyKSuite();
  }

  async loadMyKSuite(): Promise<void> {
    try {
      const r = await mailboxStore.api().get<MyKSuiteInfo>(`${API_HOST}/1/my_ksuite/current?with=drive,mail`);
      const uid = accountManager.currentUserId;
      this.myKSuiteMailbox = accountManager.mailboxes(uid).find((m) => m.is_free);
      this.myKSuite = this.myKSuiteMailbox ? (r.is_free ? 'my kSuite' : 'my kSuite+') : '';
    } catch (e) {
      this.myKSuite = '';
    }
  }

  close(): void {
    mainState.stack.pop();
  }

  /** SettingsToggleCell.enableAppLock: enabling asks for authentication first. */
  async toggleAppLock(on: boolean): Promise<void> {
    settings.update('appLock', on);
    if (on) {
      appLock.setTime();
      if (!await appLock.evaluate(Res.s('appSecurityDescription'))) {
        settings.update('appLock', false);
      }
    }
  }

  back(): void {
    this.stack.pop();
  }

  @Builder
  pages(name: string, param: Object) {
    if (name === 'option') {
      OptionPage({ spec: param as OptionSpec, onBack: () => this.back() })
    } else if (name === 'density') {
      DensityPage({ onBack: () => this.back() })
    } else if (name === 'mailbox') {
      MailboxSettingsPage({
        mailbox: param as Mailbox, onBack: () => this.back(),
        openSignatures: () => this.stack.pushPathByName('signatures', param)
      })
    } else if (name === 'signatures') {
      SignaturesPage({ mailbox: param as Mailbox, onBack: () => this.back() })
    } else if (name === 'dataManagement') {
      DataManagementPage({ onBack: () => this.back() })
    } else if (name === 'accountManagement') {
      AccountManagementPage({ onBack: () => this.back() })
    } else if (name === 'myKSuiteDashboard') {
      MyKSuiteDashboardPage({ onBack: () => this.back() })
    } else if (name === 'notifications') {
      NotificationsPage({ onBack: () => this.back() })
    } else if (name === 'swipe') {
      SwipePage({
        onBack: () => this.back(),
        open: (t: SwipeType) => this.stack.pushPathByName('option', swipeSpec(t))
      })
    } else {
      FallbackPage({ title: name })
    }
  }

  @Builder
  mailboxCell(m: Mailbox) {
    SettingsSubMenuCell({ title: m.email_idn || m.email, action: () => this.stack.pushPathByName('mailbox', m) })
  }

  @Builder
  list() {
    Column() {
      SheetHeader({ title: Res.s('settingsTitle'), onClose: () => this.close() })
      Scroll() {
        Column() {
          if (this.myKSuite && this.myKSuiteMailbox) {
            SettingsSectionTitle({ title: this.myKSuite })
            this.mailboxCell(this.myKSuiteMailbox)
            SettingsSubMenuCell({
              title: Res.s('myKSuiteSubscriptionTitle'),
              action: () => this.stack.pushPathByName('myKSuiteDashboard', null)
            })
            SettingsDivider()
          }
          SettingsSectionTitle({ title: Res.s('settingsSectionEmailAddresses') })
          ForEach(accountManager.mailboxes(accountManager.currentUserId)
            .filter((m) => m.mailbox_id !== (this.myKSuiteMailbox?.mailbox_id ?? 0)), (m: Mailbox) => {
              this.mailboxCell(m)
            }, (m: Mailbox) => `${m.mailbox_id}`)
          SettingsDivider()

          SettingsSectionTitle({ title: Res.s('settingsSectionGeneral') })
          // appLockHelper.isAvailable: only with a device screen lock.
          if (this.appLockAvailable) {
            SettingsToggleCell({
              title: Res.s('settingsAppLock'), isOn: settings.appLock,
              onChange: (on: boolean) => this.toggleAppLock(on)
            })
          }
          SettingsSubMenuCell({
            title: Res.s('settingsMailboxGeneralNotifications'),
            action: () => this.stack.pushPathByName('notifications', null)
          })
          // Sync Calendar/Contacts: hidden like iOS on Mac (platformDetector.isMac): it installs an Apple
          // configuration profile (.mobileconfig), which HarmonyOS can't install.
          SettingsSubMenuCell({
            title: Res.s('settingsAutoAdvanceTitle'),
            subtitle: Res.s(`settingsAutoAdvance${autoAdvanceKey(settings.autoAdvance)}Description`),
            action: () => this.stack.pushPathByName('option', autoAdvanceSpec())
          })
          SettingsSubMenuCell({
            title: Res.s('settingsCancellationPeriodTitle'), subtitle: delayTitle(settings.cancelDelay),
            action: () => this.stack.pushPathByName('option', cancelDelaySpec())
          })
          SettingsSubMenuCell({
            title: Res.s('settingsExternalContentTitle'),
            subtitle: settings.externalContent === 'askMe' ?
              Res.s('settingsOptionAskMe') :
              Res.s('settingsOptionAlways'),
            action: () => this.stack.pushPathByName('option', externalContentSpec())
          })
          // iOS: the per-app language of the system Settings app (the app has 13 localizations). HarmonyOS
          // Settings has no per-app language page, so the choice lives here (i18n app preferred language).
          SettingsSubMenuCell({
            title: Res.s('settingsLanguageTitle'), subtitle: languageTitle(AppLanguage.current()),
            action: () => this.stack.pushPathByName('option', languageSpec())
          })
          SettingsDivider()

          SettingsSectionTitle({ title: Res.s('settingsSectionAppearance') })
          SettingsSubMenuCell({
            title: Res.s('settingsThreadListDensityTitle'), subtitle: densityTitle(settings.threadDensity),
            action: () => this.stack.pushPathByName('density', null)
          })
          SettingsSubMenuCell({
            title: Res.s('core_themeTitle'), subtitle: themeTitle(settings.theme),
            action: () => this.stack.pushPathByName('option', themeSpec())
          })
          SettingsSubMenuCell({
            title: Res.s('settingsAccentColor'), subtitle: accentTitle(settings.isPink() ? 'pink' : 'blue'),
            action: () => this.stack.pushPathByName('option', accentSpec())
          })
          SettingsSubMenuCell({
            title: Res.s('settingsSwipeActionsTitle'),
            action: () => this.stack.pushPathByName('swipe', null)
          })
          SettingsSubMenuCell({
            title: Res.s('settingsThreadModeTitle'), subtitle: threadModeTitle(settings.threadMode),
            action: () => this.stack.pushPathByName('option', threadModeSpec())
          })
          SettingsDivider()

          SettingsSectionTitle({ title: Res.s('settingsSectionDataPrivacy') })
          SettingsSubMenuCell({
            title: Res.s('settingsDataManagementTitle'),
            action: () => this.stack.pushPathByName('dataManagement', null)
          })
          SettingsSubMenuCell({
            title: Res.s('settingsAccountManagementTitle'),
            action: () => this.stack.pushPathByName('accountManagement', null)
          })
        }
        .padding({ bottom: appState.bottomInset + Pad.medium })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }

  build() {
    NavDestination() {
      SheetCard() {
        Navigation(this.stack) {
          this.list()
        }
        .mode(NavigationMode.Stack)
        .hideTitleBar(true)
        .hideToolBar(true)
        .navDestination(this.pages)
      }
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .onBackPressed(() => {
      if (this.stack.size() > 0) {
        this.stack.pop();
      } else {
        this.close();
      }
      return true;
    })
  }
}
