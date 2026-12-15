import { UserProfile } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { accountManager } from '../../data/AccountManager';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { RootController } from '../../state/RootController';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { ContactCardView } from './ContactCardView';
import { Dialogs } from '../components/Dialogs';

/** The users of the logged-in accounts (stored profiles, refreshed in the background). */
function storedUsers(): UserProfile[] {
  const list: UserProfile[] = [];
  accountManager.accounts().forEach((t) => {
    const u = accountManager.user(t.user_id);
    if (u) {
      list.push(u);
    }
  });
  return list;
}

/** ContactCardButton: QR code button that flips once when shown. */
@ComponentV2
struct ContactCardButton {
  @Event action: () => void = () => {};
  @Local flipped: boolean = false;

  aboutToAppear(): void {
    setTimeout(() => {
      this.getUIContext().animateTo({ duration: 350 }, () => {
        this.flipped = !this.flipped;
      });
    }, 250);
  }

  build() {
    Stack() {
      Column()
        .width(40)
        .height(40)
        .borderRadius(8)
        .backgroundColor(settings.primary())
        .opacity(0.1)
      Image($r('app.media.qr_code'))
        .width(24)
        .height(24)
        .attributeModifier(iconTint($r('app.media.qr_code'), settings.primary()))
        .scale({ x: this.flipped ? -1 : 1, y: 1 })
    }
    .width(40)
    .height(40)
    .accessibilityText(Res.s('shortcutContactCardTitle'))
    .onClick(() => this.action())
  }
}

/** AccountListView + AccountActionsView of the iOS app ("My account" floating panel). */
@ComponentV2
export struct AccountPanel {
  @Event onClose: () => void = () => {};
  @Event onAddAccount: () => void = () => {};
  @Local users: UserProfile[] | undefined = undefined;
  @Local showContactCard: boolean = false;
  @Local cardUser: UserProfile | undefined = undefined;

  aboutToAppear(): void {
    const stored = storedUsers();
    this.users = stored.length === accountManager.accounts().length ? stored : undefined;
    this.updateUsers();
  }

  async updateUsers(): Promise<void> {
    await Promise.all(accountManager.accounts().map(async (t) => {
      try {
        await accountManager.updateUser(t.user_id);
      } catch (e) {
      }
    }));
    this.users = storedUsers();
  }

  logout(): void {
    const u = accountManager.user(accountManager.currentUserId);
    // LogoutConfirmationView: mailCustomAlert with ModalButtonsView (Cancel / Confirm).
    Dialogs.modal(Res.s('confirmLogoutTitle'), Res.s('confirmLogoutDescription', u?.email ?? ''),
      Res.s('buttonConfirm'), () => {
        this.onClose();
        accountManager.removeTokenAndAccountFor(accountManager.currentUserId);
        const next = accountManager.accounts()[0];
        if (next) {
          accountManager.switchAccount(next.user_id);
        }
        RootController.transitionToMainViewIfPossible();
      });
  }

  @Builder
  contactCardSheet() {
    ContactCardView({ user: this.cardUser, onClose: () => this.showContactCard = false })
  }

  @Builder
  placeholderCell() {
    Row({ space: Pad.mini }) {
      Circle()
        .width(40)
        .height(40)
        .fill($r('app.color.grayActionColor'))
      Column() {
        Text('user.displayName')
          .attributeModifier(TS.bodyMedium)
          .maxLines(1)
          .foregroundColor($r('app.color.grayActionColor'))
          .backgroundColor($r('app.color.grayActionColor'))
          .borderRadius(4)
        Text('user.email')
          .attributeModifier(TS.bodySecondary)
          .maxLines(1)
          .foregroundColor($r('app.color.grayActionColor'))
          .backgroundColor($r('app.color.grayActionColor'))
          .borderRadius(4)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
    .accessibilityLevel('no-hide-descendants')
  }

  @Builder
  userCell(u: UserProfile) {
    Row({ space: Pad.mini }) {
      AvatarView({ info: AvatarInfo.forUser(u), dim: 40 })
        .accessibilityText(Res.s('contentDescriptionUserAvatar'))
      Column() {
        Text(u.display_name)
          .attributeModifier(TS.bodyMedium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(u.email)
          .attributeModifier(TS.bodySecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (u.id === accountManager.currentUserId) {
        ContactCardButton({
          action: () => {
            this.cardUser = u;
            this.showContactCard = true;
          }
        })
      }
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
    .backgroundColor(u.id === accountManager.currentUserId ? settings.secondary() : Color.Transparent)
    .onClick(() => {
      if (u.id === accountManager.currentUserId) {
        return;
      }
      this.onClose();
      accountManager.switchAccount(u.id);
      RootController.transitionToMainViewIfPossible();
    })
  }

  @Builder
  actionRow(icon: Resource, title: string, color: ResourceColor, iconColor: ResourceColor, action: () => void) {
    Row({ space: Pad.medium }) {
      Image(icon)
        .width(24)
        .height(24)
        .attributeModifier(iconTint(icon, iconColor))
      Text(title)
        .attributeModifier(TS.body)
        .fontColor(color)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.medium })
    .onClick(action)
    .accessibilityText(title)
  }

  build() {
    Column() {
      Text(Res.p('titleMyAccount', accountManager.accounts().length))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.textPrimaryColor'))
        .padding({ top: Pad.mini, bottom: Pad.small })
      Column({ space: Pad.micro }) {
        if (this.users) {
          ForEach(this.users, (u: UserProfile) => {
            this.userCell(u)
          }, (u: UserProfile) => `${u.id}_${u.avatar}`)
        } else {
          ForEach(accountManager.accounts(), () => {
            this.placeholderCell()
          })
        }
      }
      .padding({ left: Pad.mini, right: Pad.mini })
      Divider()
        .color($r('app.color.elementsColor'))
        .margin({
          top: Pad.mini, bottom: Pad.mini, left: Pad.medium,
          right: Pad.medium
        })
      Column() {
        this.actionRow($r('app.media.plus_thin'), Res.s('buttonAddAccount'), $r('app.color.textPrimaryColor'),
          settings.primary(), () => this.onAddAccount())
        this.actionRow($r('app.media.logout'), Res.s('buttonAccountLogOut'), $r('app.color.redColor'),
          $r('app.color.redColor'), () => this.logout())
      }
      .padding({ left: Pad.mini, right: Pad.mini })
    }
    .width('100%')
    .padding({ bottom: Pad.medium + appState.bottomInset })
    .bindSheet(this.showContactCard, this.contactCardSheet(), {
      height: SheetSize.LARGE,
      dragBar: false,
      showClose: false,
      onDisappear: () => this.showContactCard = false
    })
  }
}
