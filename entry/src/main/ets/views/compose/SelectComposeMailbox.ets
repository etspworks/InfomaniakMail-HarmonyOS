import { Mailbox, UserProfile } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { accountManager } from '../../data/AccountManager';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { RootController } from '../../state/RootController';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { ComposeIntent } from '../thread/ActionRunner';

/**
 * ComposeMessageIntent.shouldSelectMailbox for something shared from another app: with a single account holding a
 * single mailbox the message opens right away (SelectComposeMailboxViewModel.initDefaultAccountAndMailbox), otherwise
 * the user confirms the current mailbox or picks another one first.
 */
export function openSharedCompose(intent: ComposeIntent): void {
  if (accountManager.accounts().length === 1 && accountManager.allMailboxes().length === 1) {
    mainState.push('compose', intent);
  } else {
    mainState.push('selectComposeMailbox', intent);
  }
}

/** The users of the logged-in accounts, the current one first (SelectComposeMailboxViewModel.listProfiles). */
function profiles(): UserProfile[] {
  const list: UserProfile[] = [];
  accountManager.accounts().forEach((t) => {
    const u = accountManager.user(t.user_id);
    if (u) {
      list.push(u);
    }
  });
  return list.sort((
    a,
    b
  ) => (a.id === accountManager.currentUserId ? 0 : 1) - (b.id === accountManager.currentUserId ? 0 : 1));
}

/** CurrentComposeMailboxView + SelectComposeMailboxView */
@ComponentV2
export struct SelectComposeMailboxView {
  @Param intent: ComposeIntent = new ComposeIntent();
  /** false: CurrentComposeMailboxView, true: SelectComposeMailboxView */
  @Local choosing: boolean = false;
  @Local selected: Mailbox | undefined = undefined;
  @Local users: UserProfile[] = [];

  aboutToAppear(): void {
    this.users = profiles();
  }

  /** SelectComposeMailboxViewModel.selectMailbox */
  select(m: Mailbox): void {
    if (m.is_locked) {
      appState.showSnack(Res.s('errorMailboxUnavailable'));
      return;
    }
    if (m.permissions?.can_send_emails === false) {
      appState.showSnack(Res.s('snackbarAdminDisabledEmailSendingFromAddress'));
      return;
    }
    this.selected = m;
  }

  /** SelectComposeMailboxViewModel.validateMailboxChoice: the message is written from the chosen mailbox. */
  validate(m: Mailbox | undefined): void {
    if (!m) {
      appState.showSnack(Res.s('errorUnknown'));
      return;
    }
    if (m.permissions?.can_send_emails === false) {
      appState.showSnack(Res.s('snackbarAdminDisabledEmailSendingFromAddress'));
      return;
    }
    const intent = this.intent;
    if (m.mailbox_id !== accountManager.currentMailboxId || (m.userId ?? 0) !== accountManager.currentUserId) {
      accountManager.switchMailbox(m);
      RootController.transitionToMainViewIfPossible();
      setTimeout(() => mainState.push('compose', intent), 600);
    } else {
      mainState.stack.pop(false);
      mainState.push('compose', intent);
    }
  }

  @Builder
  selectedMailbox(m: Mailbox | undefined) {
    if (m) {
      Row({ space: Pad.mini }) {
        if (accountManager.user(m.userId ?? accountManager.currentUserId)) {
          AvatarView({
            info: AvatarInfo.forUser(accountManager.user(m.userId ?? accountManager.currentUserId)!),
            dim: 40
          })
        }
        Column() {
          Text(accountManager.user(m.userId ?? accountManager.currentUserId)?.display_name ?? '')
            .attributeModifier(TS.bodyMedium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(m.email_idn || m.email)
            .attributeModifier(TS.bodySecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .padding(Pad.medium)
      .borderRadius(16)
      .border({ width: 1, color: $r('app.color.elementsColor') })
    }
  }

  @Builder
  mailboxMenu(u: UserProfile) {
    Menu() {
      ForEach(accountManager.mailboxes(u.id), (m: Mailbox) => {
        MenuItem({
          startIcon: this.selected?.mailbox_id === m.mailbox_id ? $r('app.media.check') : undefined,
          content: m.email_idn || m.email
        })
          .onClick(() => this.select(m))
          .accessibilityDescription(Res.s('composeMailboxSelectionTitle'))
      }, (m: Mailbox) => `${m.mailbox_id}`)
    }
  }

  @Builder
  continueButton(enabled: boolean, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Text(Res.s('buttonContinue'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.onAccent())
    }
    .width('100%')
    .height(56)
    .borderRadius(16)
    .backgroundColor(settings.primary())
    .opacity(enabled ? 1 : 0.4)
    .enabled(enabled)
    .onClick(action)
  }

  build() {
    NavDestination() {
      Column() {
        Image(settings.accentColor === 'blue' ? $r('app.media.mailbox_blue') : $r('app.media.mailbox_pink'))
          .width(64)
          .height(64)
          .margin({ bottom: Pad.medium })
        if (!this.choosing) {
          Text(Res.s('composeMailboxCurrentTitle'))
            .attributeModifier(TS.header2)
            .textAlign(TextAlign.Center)
            .margin({ bottom: Pad.large })
          Column() {
            this.selectedMailbox(accountManager.currentMailbox())
          }
          .layoutWeight(1)
          .width('100%')
          Column({ space: Pad.medium }) {
            this.continueButton(true, () => this.validate(accountManager.currentMailbox()))
            Text(Res.s('buttonSendWithDifferentAddress'))
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(settings.primary())
              .onClick(() => this.choosing = true)
          }
          .padding({ left: Pad.mini, right: Pad.mini })
        } else {
          Text(Res.s('composeMailboxSelectionTitle'))
            .attributeModifier(TS.header2)
            .textAlign(TextAlign.Center)
            .margin({ bottom: Pad.medium })
          Scroll() {
            Column() {
              ForEach(this.users, (u: UserProfile) => {
                // AccountMailboxesListView: the account header opens the menu of its mailboxes.
                Row({ space: Pad.mini }) {
                  AvatarView({ info: AvatarInfo.forUser(u), dim: 40 })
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
                  Image($r('app.media.chevron_up'))
                    .width(16)
                    .height(16)
                    .rotate({ angle: 180 })
                    .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
                }
                .width('100%')
                .padding({ top: Pad.mini, bottom: Pad.mini })
                .margin({ top: Pad.mini })
                .bindMenu(this.mailboxMenu(u))
              }, (u: UserProfile) => `${u.id}`)
            }
          }
          .layoutWeight(1)
          .align(Alignment.Top)
          Column({ space: Pad.medium }) {
            this.selectedMailbox(this.selected)
            this.continueButton(this.selected !== undefined, () => this.validate(this.selected))
          }
          .padding({ left: Pad.mini, right: Pad.mini })
        }
      }
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: appState.bottomInset + Pad.large })
      .height('100%')
    }
    .hideTitleBar(false)
    .onBackPressed(() => {
      if (this.choosing) {
        this.choosing = false;
        return true;
      }
      return false;
    })
  }
}
