import { MailboxStore } from '../../data/MailboxStore';
import { Folder } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { ActionsManager } from '../../data/Actions';
import { mailboxStore, roleIcon } from '../../data/MailboxStore';
import { mainState } from '../../state/MainState';
import { appState } from '../../state/AppState';
import { MoveRequest } from '../thread/ActionRunner';
import { folderName, TopBarButton } from '../main/ThreadListView';
import { FolderRow, folderRows, showCreateFolder } from '../main/MenuDrawer';
import { SheetCard, SheetHeader } from '../components/Sheet';

/** Folder.isAcceptingMove */
function acceptsMove(f: Folder): boolean {
  return !['SENT', 'DRAFT', 'SCHEDULED_DRAFTS', 'SNOOZED'].includes(f.role ?? '');
}

function fold(s: string): string {
  return s.normalize('NFD').replace(/[\u0300-\u036F]/g, '').toLowerCase();
}

export function folderIcon(f: Folder): Resource {
  return f.role ? roleIcon(f.role) : (f.is_favorite ? $r('app.media.folder_star') : $r('app.media.folder'));
}

/** MoveEmailView + SearchableFolderListView of the iOS app. */
@ComponentV2
export struct MoveView {
  @Param request: MoveRequest | undefined = undefined;
  @Local query: string = '';
  @Local store: MailboxStore = mailboxStore;
  @Local roleRows: FolderRow[] = [];
  @Local userRows: FolderRow[] = [];

  aboutToAppear(): void {
    this.compute();
  }

  @Monitor('query', 'store.foldersVersion')
  compute(): void {
    const q = fold(this.query.trim());
    if (!q) {
      this.roleRows = folderRows(true, true).filter((r) => acceptsMove(r.folder));
      this.userRows = folderRows(false, true).filter((r) => acceptsMove(r.folder));
      return;
    }
    const all = folderRows(true, true).concat(folderRows(false, true)).filter((r) => acceptsMove(r.folder));
    const hits = all.filter((r) => fold(folderName(r.folder)).includes(q) || fold(r.folder.name).includes(q))
      .map((r) => new FolderRow(r.folder, 0, false));
    this.roleRows = hits.filter((r) => !!r.folder.role);
    this.userRows = hits.filter((r) => !r.folder.role);
  }

  close(): void {
    mainState.stack.pop();
  }

  async move(f: Folder): Promise<void> {
    const r = this.request;
    this.close();
    if (!r) {
      return;
    }
    const ok = await ActionsManager.move(r.threads, r.messages, f, r.single);
    if (ok) {
      r.done();
    }
  }

  @Builder
  row(r: FolderRow) {
    Row({ space: Pad.medium }) {
      Image(folderIcon(r.folder))
        .width(24)
        .height(24)
        .attributeModifier(iconTint(folderIcon(r.folder), settings.primary()))
      Column() {
        Text(folderName(r.folder))
          .attributeModifier(TS.body)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.query.trim() && r.folder.path && r.folder.path.includes('/')) {
          Text(r.folder.path.split('/').slice(0, -1).join(' > '))
            .attributeModifier(TS.labelSecondary)
            .maxLines(1)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (r.folder.id === this.request?.folder?.id) {
        Image($r('app.media.check'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.check'), settings.primary()))
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: Pad.medium + r.level * 24, right: Pad.medium })
    .onClick(() => this.move(r.folder))
    .accessibilityText(folderName(r.folder))
  }

  @Builder
  addButton() {
    TopBarButton({
      icon: $r('app.media.folder_add'), label: Res.s('newFolderDialogTitle'), action: () => {
        showCreateFolder(undefined, (f: Folder) => this.move(f), Res.s('newFolderDialogMovePositiveButton'));
      }
    })
  }

  @Builder
  content() {
    Column() {
      SheetHeader({
        title: Res.s('actionMove'), onClose: () => this.close(), trailing: () => {
          this.addButton()
        }
      })
      Stack({ alignContent: Alignment.Bottom }) {
        List() {
          ForEach(this.roleRows, (r: FolderRow) => {
            ListItem() {
              this.row(r)
            }
          }, (r: FolderRow) => r.folder.id + r.level)
          if (!this.query.trim() && this.userRows.length > 0) {
            ListItem() {
              Divider()
                .color($r('app.color.elementsColor'))
                .margin({ top: Pad.mini, bottom: Pad.mini })
            }
          }
          ForEach(this.userRows, (r: FolderRow) => {
            ListItem() {
              this.row(r)
            }
          }, (r: FolderRow) => r.folder.id + r.level)
          ListItem() {
            Column()
              .height(100)
          }
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        Row() {
          Search({ value: this.query, placeholder: Res.s('searchAction') })
            .onChange((v: string) => this.query = v)
            .backgroundColor($r('app.color.backgroundColor'))
            .height(48)
            .borderRadius(24)
            .shadow({ radius: 16, color: '#1F000000', offsetY: 2 })
        }
        .width('100%')
        .padding({ left: Pad.large, right: Pad.large, bottom: appState.bottomInset + Pad.medium })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.content()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
  }
}
