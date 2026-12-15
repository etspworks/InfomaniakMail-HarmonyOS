import { iconTint } from '../../common/Tint';
import { Folder, Mailbox } from '../../api/Models';
import { MailError } from '../../api/Api';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { accountManager } from '../../data/AccountManager';
import { mailboxStore, roleIcon, ROLE_ORDER } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { shareDataArchive } from '../menu/HelpView';
import { MainState, mainState } from '../../state/MainState';
import { RootController } from '../../state/RootController';
import { Dialogs, InputDialogParams } from '../components/Dialogs';
import { folderName } from './ThreadListView';

export const MAX_FOLDER_NAME = 255;

export class FolderRow {
  folder: Folder;
  level: number;
  hasChildren: boolean;

  constructor(folder: Folder, level: number, hasChildren: boolean) {
    this.folder = folder;
    this.level = level;
    this.hasChildren = hasChildren;
  }
}

/** Folder.shouldBeDisplayed of the iOS app. */
export function shouldBeDisplayed(f: Folder): boolean {
  if (f.name === '.ik') {
    return false;
  }
  if (f.role === 'SCHEDULED_DRAFTS' || f.role === 'SNOOZED') {
    return mailboxStore.cachedThreads(f.id).length > 0;
  }
  return true;
}

function walkFolder(f: Folder, level: number, out: FolderRow[], expandAll: boolean): void {
  const kids = (f.children ?? []).filter((c) => !c.role && c.name !== '.ik');
  out.push(new FolderRow(f, level, kids.length > 0));
  if (kids.length > 0 && (expandAll || mailboxStore.isExpanded(f.id))) {
    kids.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()))
      .forEach((c) => walkFolder(c, level + 1, out, expandAll));
  }
}

/** Flattened folder tree for the menu (FolderListViewModel). */
export function folderRows(roleFolders: boolean, expandAll: boolean, version: number = 0): FolderRow[] {
  // Role folders can be nested (INBOX/Snoozed): they are all listed at the top level.
  const all: Folder[] = [];
  const flatten = (list: Folder[]): void => {
    list.forEach((f) => {
      all.push(f);
      flatten(f.children ?? []);
    });
  };
  if (roleFolders) {
    flatten(mailboxStore.folders);
  }
  const roots = (roleFolders ? all : mailboxStore.folders)
    .filter((f) => shouldBeDisplayed(f) && (roleFolders ? !!f.role : !f.role));
  if (roleFolders) {
    roots.sort((a, b) => (ROLE_ORDER[a.role ?? ''] ?? 99) - (ROLE_ORDER[b.role ?? ''] ?? 99));
  } else {
    roots.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
  }
  const out: FolderRow[] = [];
  roots.forEach((f) => walkFolder(f, 0, out, expandAll));
  return out;
}

export function folderNameError(name: string, parent?: Folder): string {
  if (name.length >= MAX_FOLDER_NAME) {
    return Res.s('errorNewFolderNameTooLong');
  }
  if (name.toLowerCase() === 'inbox' || mailboxStore.siblingNames(parent).includes(name.toLowerCase())) {
    return Res.s('errorNewFolderAlreadyExists');
  }
  return '';
}

export function showCreateFolder(parent?: Folder, then?: (f: Folder) => void, button?: string): void {
  const p = new InputDialogParams();
  p.title = Res.s('newFolderDialogTitle');
  p.placeholder = Res.s('createFolderName');
  p.button = button ?? Res.s('buttonCreate');
  p.validate = (s: string) => folderNameError(s, parent);
  p.onDone = async (s: string) => {
    try {
      const f = await mailboxStore.createFolder(s, parent);
      then?.(f);
    } catch (e) {
      appState.showSnack((e as MailError).localized ? (e as MailError).localized() : Res.s('errorUnknown'));
      throw e as Error;
    }
  };
  Dialogs.input(p);
}

function showRenameFolder(f: Folder): void {
  const p = new InputDialogParams();
  p.title = Res.s('renameFolder');
  p.placeholder = Res.s('createFolderName');
  p.value = f.name;
  p.button = Res.s('buttonValid');
  p.validate = (s: string) => s === f.name ? '' : folderNameError(s);
  p.onDone = async (s: string) => {
    try {
      await mailboxStore.renameFolder(f, s);
    } catch (e) {
      appState.showSnack((e as MailError).localized ? (e as MailError).localized() : Res.s('errorUnknown'));
      throw e as Error;
    }
  };
  Dialogs.input(p);
}

function deleteFolder(f: Folder): void {
  Dialogs.confirm(Res.s('deleteFolderDialogTitle'), Res.s('deleteFolderDialogDescription', f.name), Res.s('buttonYes'),
    async () => {
      try {
        await mailboxStore.deleteFolder(f);
        if (mainState.folderId === f.id) {
          mainState.folderId = mailboxStore.folderWithRole('INBOX')?.id ?? '';
        }
      } catch (e) {
        appState.showSnack((e as MailError).localized ? (e as MailError).localized() : Res.s('errorUnknown'));
      }
    });
}

/** CorePlatform.appVersionLabel */
const APP_VERSION_LABEL: string = 'Infomaniak Mail HarmonyOS version 1.24.0-1';

@ComponentV2
export struct ChevronIcon {
  @Param up: boolean = false;

  build() {
    Image($r('app.media.chevron_up'))
      .width(12)
      .height(12)
      .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
      .rotate({ angle: this.up ? 0 : 180 })
  }
}

/** Count shown next to a folder (Folder.countToDisplay). */
function folderCount(f: Folder): string {
  switch (f.role) {
    case 'SENT':
    case 'TRASH':
      return '';
    case 'DRAFT':
    case 'SCHEDULED_DRAFTS':
    case 'SNOOZED':
      const n = mailboxStore.cachedThreads(f.id).length;
      return n > 0 ? (n >= 100 ? '99+' : `${n}`) : '';
    default:
      const u = f.unread_count ?? 0;
      return u > 0 ? (u >= 100 ? '99+' : `${u}`) : '';
  }
}

/** MenuDrawerView of the iOS app. */
@ComponentV2
export struct MenuDrawer {
  @Local showMailboxes: boolean = false;
  @Local userFoldersExpanded: boolean = true;
  @Local advancedExpanded: boolean = false;
  @Local versionTaps: number = 0;
  @Local shareArchive: boolean = false;
  @Local main: MainState = mainState;

  @Monitor('main.drawerOpen')
  onDrawer(): void {
    if (!mainState.drawerOpen) {
      this.shareArchive = false;
      this.versionTaps = 0;
    }
  }
  @Event onClose: () => void = () => {
  };

  otherMailboxes(): Mailbox[] {
    const cur = mailboxStore.mailbox;
    if (!cur) {
      return [];
    }
    return accountManager.mailboxes(cur.userId ?? 0).filter((m) => m.mailbox_id !== cur.mailbox_id)
      .sort((a, b) => a.mailbox_id - b.mailbox_id);
  }

  @Builder
  divider() {
    Divider()
      .color($r('app.color.elementsColor'))
      .strokeWidth(1)
      .margin({ left: Pad.medium, right: Pad.medium })
  }

  @Builder
  itemCell(icon: Resource, label: string, action: () => void) {
    Row({ space: Pad.medium }) {
      Image(icon)
        .width(24)
        .height(24)
        .attributeModifier(iconTint(icon, settings.primary()))
      Text(label)
        .attributeModifier(TS.bodyMedium)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.small })
    .onClick(action)
  }

  @Builder
  folderMenu(f: Folder) {
    Menu() {
      MenuItem({ startIcon: $r('app.media.folder_add'), content: Res.s('newFolderDialogTitle') })
        .onClick(() => showCreateFolder(f))
      MenuItem({ startIcon: $r('app.media.pencil_plain'), content: Res.s('actionRename') })
        .onClick(() => showRenameFolder(f))
      MenuItem({ startIcon: $r('app.media.bin'), content: Res.s('actionDelete') })
        .onClick(() => deleteFolder(f))
    }
  }

  @Builder
  folderCell(r: FolderRow) {
    Row() {
      Row({ space: Pad.medium }) {
        Image(
          r.folder.role ?
            roleIcon(r.folder.role) :
            (r.folder.is_favorite ? $r('app.media.folder_star') : $r('app.media.folder'))
        )
          .width(24)
          .height(24)
          .attributeModifier(
            iconTint(
              r.folder.role ?
                roleIcon(r.folder.role) :
                (r.folder.is_favorite ? $r('app.media.folder_star') : $r('app.media.folder')),
              settings.primary()
            )
          )
        Text(folderName(r.folder))
          .attributeModifier(TS.bodyMedium)
          .fontColor(mainState.folderId === r.folder.id ? settings.primary() : $r('app.color.textPrimaryColor'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        if (folderCount(r.folder).length > 0) {
          Text(folderCount(r.folder))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(settings.primary())
        }
      }
      .layoutWeight(1)
      if (r.hasChildren) {
        Stack() {
          ChevronIcon({ up: mailboxStore.isExpanded(r.folder.id) })
        }
        .width(44)
        .height(24)
        .onClick(() => mailboxStore.setExpanded(r.folder.id, !mailboxStore.isExpanded(r.folder.id)))
        .accessibilityText(Res.s('contentDescriptionButtonExpandFolder', r.folder.name))
      }
    }
    .width('100%')
    .padding({
      left: Pad.medium + Pad.medium * Math.min(r.level, 5), right: r.hasChildren ? 0 : Pad.medium,
      top: Pad.small, bottom: Pad.small
    })
    .backgroundColor(mainState.folderId === r.folder.id ? settings.secondary() : Color.Transparent)
    .borderRadius({ topLeft: 8, bottomLeft: 8 })
    .onClick(() => {
      mainState.folderId = r.folder.id;
      this.onClose();
    })
  }

  @Builder
  userFolderCell(r: FolderRow) {
    Column() {
      this.folderCell(r)
    }
    .bindContextMenu(this.folderMenu(r.folder), ResponseType.LongPress)
  }

  build() {
    Column() {
      // MenuHeaderView
      Row() {
        Row() {
          Image($r('app.media.logo_text'))
            .height(32)
            .objectFit(ImageFit.Contain)
        }
        .layoutWeight(1)
        Stack() {
          Image($r('app.media.cog'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.cog'), settings.primary()))
        }
        .width(32)
        .height(32)
        .onClick(() => {
          // The settings sheet opens over the menu, which stays open (MenuHeaderView).
          mainState.push('settings');
        })
        .accessibilityText(Res.s('settingsTitle'))
      }
      .width('100%')
      .padding({ top: appState.topInset + Pad.medium, bottom: Pad.medium, left: Pad.large, right: Pad.micro })
      .backgroundColor($r('app.color.backgroundSecondaryColor'))
      .shadow({ radius: 1, color: $r('app.color.menuDrawerShadowColor'), offsetY: 2 })
      .zIndex(1)

      Scroll() {
        Column() {
          // MailboxesManagementView
          Row({ space: Pad.medium }) {
            Image($r('app.media.envelope'))
              .width(24)
              .height(24)
              .attributeModifier(iconTint($r('app.media.envelope'), settings.primary()))
            Text(mailboxStore.mailbox?.email ?? '')
              .attributeModifier(TS.bodyMedium)
              .fontColor(this.showMailboxes ? settings.primary() : $r('app.color.textPrimaryColor'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            if (this.otherMailboxes().length > 0) {
              ChevronIcon({ up: this.showMailboxes })
            }
          }
          .width('100%')
          .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.small })
          .onClick(() => {
            if (this.otherMailboxes().length > 0) {
              this.showMailboxes = !this.showMailboxes;
              if (this.showMailboxes && mailboxStore.mailbox) {
                accountManager.updateUser(mailboxStore.mailbox.userId ?? 0).catch(() => {
                });
              }
            }
          })
          if (this.showMailboxes) {
            ForEach(this.otherMailboxes(), (m: Mailbox) => {
              Row({ space: Pad.medium }) {
                Image($r('app.media.envelope'))
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint($r('app.media.envelope'), settings.primary()))
                Text(m.email)
                  .attributeModifier(TS.body)
                  .maxLines(1)
                  .layoutWeight(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (m.is_locked) {
                  Image($r('app.media.warning_fill'))
                    .width(16)
                    .height(16)
                    .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
                } else if ((m.unseen_messages ?? 0) > 0) {
                  Text((m.unseen_messages ?? 0) >= 100 ? '99+' : `${m.unseen_messages}`)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(settings.primary())
                }
              }
              .width('100%')
              .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.small })
              .onClick(() => {
                if (m.is_locked) {
                  Dialogs.alert(
                    Res.s('lockedMailboxBottomSheetTitle', m.email),
                    Res.s('lockedMailboxBottomSheetDescription')
                  );
                  return;
                }
                this.onClose();
                accountManager.switchMailbox(m);
                RootController.transitionToMainViewIfPossible();
              })
            }, (m: Mailbox) => `${m.mailbox_id}`)
          }
          this.divider()

          // role folders
          ForEach(folderRows(true, false, mailboxStore.threadsVersion), (r: FolderRow) => {
            this.folderCell(r)
          }, (
            r: FolderRow
          ) => `${r.folder.id}_${r.folder.unread_count}_${mailboxStore.foldersVersion}_${mailboxStore.threadsVersion}`)
          this.divider()

          // UserFoldersListView
          Row() {
            Row({ space: Pad.small }) {
              ChevronIcon({ up: this.userFoldersExpanded })
              Text(Res.s('buttonFolders'))
                .attributeModifier(TS.bodySmallSecondary)
            }
            .layoutWeight(1)
            .padding(Pad.medium)
            .onClick(() => this.userFoldersExpanded = !this.userFoldersExpanded)
            .accessibilityGroup(true)
            .accessibilityText(Res.s('contentDescriptionButtonExpandCustomFolders'))
            Stack() {
              Image($r('app.media.add_circle'))
                .width(16)
                .height(16)
                .attributeModifier(iconTint($r('app.media.add_circle'), settings.primary()))
            }
            .padding(Pad.medium)
            .onClick(() => showCreateFolder())
            .accessibilityText(Res.s('newFolderDialogTitle'))
          }
          .width('100%')
          if (this.userFoldersExpanded) {
            if (folderRows(false, false).length === 0) {
              Text(Res.s('noFolderTitle'))
                .attributeModifier(TS.bodySmallSecondary)
                .padding(Pad.medium)
                .width('100%')
                .textAlign(TextAlign.Center)
            } else {
              ForEach(folderRows(false, false), (r: FolderRow) => {
                this.userFolderCell(r)
              }, (
                r: FolderRow
              ) => `${r.folder.id}_${r.folder.name}_${r.folder.unread_count}_${mailboxStore.foldersVersion}`)
            }
          }
          this.divider()

          // MenuDrawerItemsAdvancedListView
          Row({ space: Pad.small }) {
            ChevronIcon({ up: this.advancedExpanded })
            Text(Res.s('menuDrawerAdvancedActions'))
              .attributeModifier(TS.bodySmallSecondary)
          }
          .width('100%')
          .padding(Pad.medium)
          .onClick(() => this.advancedExpanded = !this.advancedExpanded)
          if (this.advancedExpanded) {
            // "Calendar and contact synchronization" installs an Apple configuration profile: not on HarmonyOS.
            this.itemCell($r('app.media.drawer_download'), Res.s('buttonImportEmails'), () => {
              appState.openLink('https://import-email.infomaniak.com');
            })
            if (mailboxStore.mailbox?.permissions?.can_restore_emails === true) {
              this.itemCell($r('app.media.restore_arrow'), Res.s('buttonRestoreEmails'), () => {
                this.onClose();
                setTimeout(() => mainState.restoreOpen = true, 250);
              })
            }
          }
          this.divider()

          // MenuDrawerItemsHelpListView
          this.itemCell($r('app.media.feedback'), Res.s('buttonFeedback'), () => {
            appState.openLink(Res.s('urlUserReportiOS'));
          })
          this.itemCell($r('app.media.circle_questionmark'), Res.s('buttonHelp'), () => {
            this.onClose();
            mainState.push('help');
          })

          if (mailboxStore.mailbox?.is_limited && mailboxStore.mailbox?.quotas && mailboxStore.mailbox?.max_storage) {
            this.divider()
            // MailboxQuotaView
            Row({ space: Pad.medium }) {
              Stack() {
                Progress({
                  value: Math.max(0.03, mailboxStore.mailbox.quotas.size / mailboxStore.mailbox.max_storage) * 100,
                  total: 100, type: ProgressType.Ring
                })
                  .width(40)
                  .height(40)
                  .color(settings.primary())
                  .backgroundColor($r('app.color.elementsColor'))
                  .style({ strokeWidth: 4, shadow: false, status: ProgressStatus.PROGRESSING })
                Image($r('app.media.drawer'))
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint($r('app.media.drawer'), settings.primary()))
              }
              .width(40)
              .height(40)
              Text(Res.s('menuDrawerMailboxStorage', Fmt.fileSize(mailboxStore.mailbox.quotas.size),
                Fmt.fileSize(mailboxStore.mailbox.max_storage)))
                .attributeModifier(TS.bodyMedium)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.small })
          }
          this.divider()
          // AppVersionView: 5 taps turn the label into a share button for the local data archive.
          Text(APP_VERSION_LABEL)
            .attributeModifier(TS.labelSecondary)
            .fontColor(this.shareArchive ? settings.primary() : $r('app.color.textSecondaryColor'))
            .padding(Pad.medium)
            .width('100%')
            .onClick(() => {
              if (this.shareArchive) {
                shareDataArchive(APP_VERSION_LABEL);
                return;
              }
              this.versionTaps++;
              if (this.versionTaps >= 5) {
                this.versionTaps = 0;
                this.shareArchive = true;
              }
            })
        }
        .padding({ top: Pad.mini, bottom: Pad.mini + appState.bottomInset, left: Pad.mini })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundSecondaryColor'))
  }
}
