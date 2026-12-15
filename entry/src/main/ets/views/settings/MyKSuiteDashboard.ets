import { API_HOST } from '../../api/Api';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { SettingsHeader } from './SettingsCells';

/** MyKSuite of ios-features (GET /1/my_ksuite/current?with=drive,mail). */
export interface MyKSuite {
  is_free: boolean;
  trial_expiry_at?: number | null;
  drive: MyKSuiteDrive;
  mail: MyKSuiteMail;
}

interface MyKSuiteDrive {
  size: number;
  used_size: number;
}

interface MyKSuiteMail {
  email: string;
  daily_limit_sent: number;
  storage_size_limit: number;
  used_size: number;
}

const MANAGER_URL = 'https://manager.infomaniak.com/v3/ng/home';
const PRODUCT_MAIL = '#F2357A';
const PRODUCT_DRIVE = '#5C89F7';
const BAR_HEIGHT = 14;

/** MyKSuiteDashboardView of ios-features: subscription card (header, storage, plan details) and, for my kSuite+,
 * the benefits card. */
@ComponentV2
export struct MyKSuiteDashboardPage {
  @Event onBack: () => void = () => {
  };
  @Local kSuite: MyKSuite | undefined = undefined;
  @Local limitsOpen: boolean = false;

  aboutToAppear(): void {
    mailboxStore.api().get<MyKSuite>(`${API_HOST}/1/my_ksuite/current?with=drive,mail`)
      .then((k) => this.kSuite = k)
      .catch(() => appState.showSnack(Res.s('errorUnknown')));
  }

  @Builder
  progress(title: string, used: number, total: number, color: string) {
    Column({ space: Pad.mini }) {
      Row() {
        Text(title).attributeModifier(TS.body).layoutWeight(1)
        Text(`${Fmt.fileSize(used)} / ${Fmt.fileSize(total)}`).attributeModifier(TS.bodySmallSecondary)
      }
      .width('100%')
      // CustomProgressBar: the filled part is never shorter than the bar is high.
      Stack({ alignContent: Alignment.Start }) {
        Column().width('100%').height(BAR_HEIGHT).borderRadius(BAR_HEIGHT / 2)
          .backgroundColor($r('app.color.elementsColor'))
        Column()
          .width(`${Math.min(100, total > 0 ? used / total * 100 : 0)}%`)
          .constraintSize({ minWidth: BAR_HEIGHT })
          .height(BAR_HEIGHT)
          .borderRadius(BAR_HEIGHT / 2)
          .backgroundColor(color)
      }
      .width('100%')
    }
    .accessibilityGroup(true)
  }

  @Builder
  label(icon: Resource, text: string, color: ResourceColor = $r('app.color.textSecondaryColor')) {
    Row({ space: Pad.small }) {
      Image(icon).width(24).height(24).attributeModifier(iconTint(icon, color))
        .accessibilityLevel('no')
      Text(text).attributeModifier(TS.body).layoutWeight(1)
    }
    .width('100%')
    .padding({ top: Pad.mini, bottom: Pad.mini })
  }

  @Builder
  card(k: MyKSuite) {
    Column({ space: Pad.large }) {
      // HeaderView
      Row({ space: Pad.mini }) {
        Stack() {
          Image($r('app.media.mks_person')).width(16).height(16)
          .attributeModifier(iconTint($r('app.media.mks_person'), $r('app.color.textSecondaryColor')))
          if (mailboxStore.user) {
            AvatarView({ info: AvatarInfo.forUser(mailboxStore.user), dim: 24 })
          }
        }
        .width(24)
        .height(24)
        .clip(true)
        .borderRadius(12)
        .accessibilityLevel('no')
        Text(k.mail.email).attributeModifier(TS.body).layoutWeight(1).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Image(k.is_free ? $r('app.media.mks_logo') : $r('app.media.mks_plus_logo'))
          .height(28)
          .objectFit(ImageFit.Contain)
          .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
          .backgroundColor($r('app.color.backgroundSecondaryColor'))
          .borderRadius(12)
          .accessibilityText(k.is_free ? 'my kSuite' : 'my kSuite+')
      }
      .width('100%')
      Divider().color($r('app.color.elementsColor'))
      // SubscriptionProductsView
      Column({ space: Pad.medium }) {
        if (k.is_free) {
          this.progress('Mail', k.mail.used_size, k.mail.storage_size_limit, PRODUCT_MAIL)
        } else {
          Row() {
            Text('Mail').attributeModifier(TS.body).layoutWeight(1)
            Text(Res.s('mks_myKSuiteDashboardDataUnlimited')).attributeModifier(TS.bodySmallSecondary)
          }
          .width('100%')
        }
        this.progress('kDrive', k.drive.used_size, k.drive.size, PRODUCT_DRIVE)
      }
      Divider().color($r('app.color.elementsColor'))
      if (k.is_free) {
        this.freeDetails(k)
      } else {
        this.plusDetails(k)
      }
    }
    .padding(Pad.medium)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.backgroundColor'))
    .borderRadius(16)
    .shadow({ radius: 10, color: '#4D000000' })
  }

  /** SubscriptionFreeDetailsView: free address, then the limits in a disclosure group. */
  @Builder
  freeDetails(k: MyKSuite) {
    Column({ space: Pad.mini }) {
      this.label($r('app.media.envelope'), Res.s('mks_myKSuiteDashboardFreeMailLabel'))
      Row({ space: Pad.small }) {
        Image($r('app.media.mks_lock')).width(24).height(24)
          .attributeModifier(iconTint($r('app.media.mks_lock'), $r('app.color.textSecondaryColor')))
          .accessibilityLevel('no')
        Text(Res.s('mks_myKSuiteDashboardLimitedFunctionalityLabel')).attributeModifier(TS.body).layoutWeight(1)
        Image($r('app.media.chevron_up'))
          .width(16)
          .height(16)
          .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
          .rotate({ angle: this.limitsOpen ? 0 : 180 })
          .accessibilityLevel('no')
      }
      .width('100%')
      .padding({ top: Pad.mini, bottom: Pad.mini })
      .accessibilityGroup(true)
      .onClick(() => this.limitsOpen = !this.limitsOpen)
      if (this.limitsOpen) {
        Column({ space: Pad.mini }) {
          Text(Res.s('mks_myKSuiteDashboardFunctionalityMailAndDrive')).attributeModifier(TS.bodySmallSecondary)
          Row() {
            Text(Res.s('mks_myKSuiteDashboardFunctionalityLimit')).attributeModifier(TS.bodySmallSecondary)
              .layoutWeight(1)
            Text(`${k.mail.daily_limit_sent}`).attributeModifier(TS.bodySmallMedium)
          }
          .width('100%')
          Text(Res.s('mks_myKSuiteDashboardFunctionalityCustomReminders')).attributeModifier(TS.bodySmallSecondary)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ top: Pad.mini })
      }
    }
    .alignItems(HorizontalAlign.Start)
  }

  /** SubscriptionPlusDetailsView: trial end, then how to manage the offer on the web. */
  @Builder
  plusDetails(k: MyKSuite) {
    Column({ space: Pad.large }) {
      if (k.trial_expiry_at) {
        Row() {
          Text(Res.s('mks_myKSuiteDashboardTrialPeriod')).attributeModifier(TS.body).layoutWeight(1)
          Text(Res.s('mks_myKSuiteDashboardUntil',
            new Date(k.trial_expiry_at * 1000).toLocaleDateString(Fmt.locale(), { dateStyle: 'short' })))
            .attributeModifier(TS.bodySecondary)
        }
        .width('100%')
      }
      Row({ space: Pad.small }) {
        Image($r('app.media.mks_information')).width(24).height(24)
          .attributeModifier(iconTint($r('app.media.mks_information'), $r('app.color.textSecondaryColor')))
          .accessibilityLevel('no')
        Column({ space: Pad.medium }) {
          Text(Res.s('mks_myKSuiteManageSubscriptionDescription')).attributeModifier(TS.body)
          Text(Res.s('mks_myKSuiteManageSubscriptionButton'))
            .attributeModifier(TS.bodyMedium)
            .fontColor($r('app.color.textSovereignBlueColor'))
            .onClick(() => appState.openLink(MANAGER_URL))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .alignItems(VerticalAlign.Top)
      .padding(Pad.medium)
      .backgroundColor($r('app.color.backgroundSecondaryColor'))
      .borderRadius(12)
    }
  }

  /** SubscriptionBenefitsView (my kSuite+ only). */
  @Builder
  benefits() {
    Column({ space: Pad.large }) {
      Text(Res.s('mks_myKSuiteUpgradeBenefitsTitle')).attributeModifier(TS.bodySmallSecondary)
      this.label($r('app.media.mks_drive'), Res.s('mks_myKSuiteUpgradeDriveLabel'), $r('app.color.textPrimaryColor'))
      this.label($r('app.media.mks_plane'), Res.s('mks_myKSuiteUpgradeUnlimitedMailLabel'), $r('app.color.textPrimaryColor'))
      this.label($r('app.media.mks_gift'), Res.s('mks_myKSuiteUpgradeLabel'), $r('app.color.textPrimaryColor'))
    }
    .padding(Pad.medium)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.backgroundColor'))
    .borderRadius(16)
    .shadow({ radius: 10, color: '#4D000000' })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Image($r('app.media.mks_background')).width('100%').objectFit(ImageFit.Cover).accessibilityLevel('no')
        Column() {
          SettingsHeader({ title: Res.s('mks_myKSuiteDashboardTitle'), onBack: () => this.onBack() })
          Scroll() {
            Column({ space: Pad.large }) {
              if (this.kSuite) {
                this.card(this.kSuite)
                if (!this.kSuite.is_free) {
                  this.benefits()
                }
              } else {
                LoadingProgress().width(40).height(40).margin(Pad.large)
              }
            }
            .padding(Pad.medium)
          }
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')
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
