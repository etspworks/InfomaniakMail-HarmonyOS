import { zlib } from '@kit.BasicServicesKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { API_HOST } from '../../api/Api';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { SheetCard, SheetHeader } from '../components/Sheet';
import { BigButton } from '../onboarding/OnboardingView';
import { Fmt } from '../../common/Format';

/** URLConstants.chatbot */
const CHATBOT_URL: string = 'https://www.infomaniak.com/chatbot';

class HelpAction {
  title: string;
  url: string;

  constructor(title: string, url: string) {
    this.title = title;
    this.url = url;
  }
}

/** HelpView of the iOS app (side menu > Help). */
@ComponentV2
export struct HelpView {
  private actions: HelpAction[] = [new HelpAction(Res.s('helpFAQ'), Res.s('faqUrl')),
  new HelpAction(Res.s('helpChatbot'), CHATBOT_URL)];

  @Builder
  content() {
    Column() {
      SheetHeader({ title: Res.s('buttonHelp'), onClose: () => mainState.stack.pop() })
      List() {
        ListItemGroup({ header: this.header() }) {
          ForEach(this.actions, (a: HelpAction, i: number) => {
            ListItem() {
              Column() {
                Text(a.title)
                  .attributeModifier(TS.body)
                  .width('100%')
                  .padding({ left: 24, right: 24, top: 16, bottom: 16 })
                if (i < this.actions.length - 1) {
                  Divider()
                    .color($r('app.color.elementsColor'))
                    .margin({ left: 8, right: 8 })
                }
              }
              .onClick(() => appState.openLink(a.url))
            }
          }, (a: HelpAction) => a.url)
        }
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .padding({ top: Pad.medium })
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

  @Builder
  header() {
    Text(Res.s('helpSubtitle'))
      .attributeModifier(TS.bodySmallSecondary)
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
      .backgroundColor($r('app.color.backgroundColor'))
  }
}

class RestoreBody {
  date: string;

  constructor(date: string) {
    this.date = date;
  }
}

interface BackupsList {
  backups: string[];
  state: string;
}

/** RestoreEmailsView: restore the mailbox from a backup (side menu > Advanced actions). */
@ComponentV2
export struct RestoreEmailsView {
  @Event onClose: () => void = () => {};
  @Local dates: string[] = [];
  @Local selected: string = '';
  @Local noSelection: string = Res.s('loadingText');
  @Local busy: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  url(): string {
    const m = mailboxStore.mailbox;
    return m ? `${API_HOST}/1/mail_hostings/${m.hosting_id}/mailboxes/${m.mailbox}/backups` : '';
  }

  async load(): Promise<void> {
    try {
      const r = await mailboxStore.api().get<BackupsList>(this.url());
      this.getUIContext().animateTo({ duration: 250 }, () => {
        this.dates = r.backups;
        this.selected = r.backups.length > 0 ? r.backups[r.backups.length - 1] : '';
        this.noSelection = Res.s('pickerNoSelection');
      });
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    }
  }

  /** "yyyy-MM-dd'T'HH:mm:ss" -> date .long, time .shortened */
  name(d: string): string {
    const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})/.exec(d);
    if (!m) {
      return d;
    }
    const date = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6]));
    return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({ day: 'numeric', month: 'long', year: 'numeric' } as
      Intl.DateTimeFormatOptions)).format(date);
  }

  async restore(): Promise<void> {
    this.busy = true;
    try {
      await mailboxStore.api().put<boolean>(this.url(), new RestoreBody(this.selected));
      appState.showSnack(Res.s('snackbarRestorationLaunched'));
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    }
    this.busy = false;
    this.onClose();
  }

  @Builder
  pickerMenu() {
    Menu() {
      ForEach(this.dates, (d: string) => {
        MenuItem({ content: this.name(d), symbolEndIcon: undefined })
          .selected(d === this.selected)
          .onClick(() => this.selected = d)
      }, (d: string) => d)
    }
  }

  build() {
    Column() {
      Text(Res.s('restoreEmailsTitle'))
        .attributeModifier(TS.bodyMedium)
        .width('100%')
        .margin({ bottom: Pad.medium })
      Text(Res.s('restoreEmailsText'))
        .attributeModifier(TS.bodySecondary)
        .width('100%')
        .margin({ bottom: Pad.mini })
      // LargePicker
      Column({ space: 4 }) {
        Text(Res.s('restoreEmailsBackupDate'))
          .attributeModifier(TS.bodySmall)
          .width('100%')
        Row() {
          Text(this.selected ? this.name(this.selected) : this.noSelection)
            .attributeModifier(TS.body)
            .layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(16)
            .fontColor([$r('app.color.textPrimaryColor')])
        }
        .width('100%')
        .padding(Pad.small)
        .borderRadius(4)
        .border({ width: 1, color: '#E0E0E0' })
        .bindMenu(this.pickerMenu())
      }
      .margin({ bottom: Pad.large })
      // ModalButtonsView
      Row({ space: Pad.medium }) {
        Text(Res.s('buttonCancel'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .onClick(() => this.onClose())
        BigButton({
          title: Res.s('buttonConfirmRestoreEmails'), loading: this.busy, isEnabled: this.dates.length > 0,
          action: () => this.restore()
        })
          .layoutWeight(1)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: Pad.large, right: Pad.large, top: Pad.medium, bottom: Pad.medium + appState.bottomInset })
  }
}

/** AppVersionView: after 5 taps the version label shares an archive of the app's local data (RealmDebugArchiveBuilder). */
export async function shareDataArchive(label: string): Promise<void> {
  const ctx = appState.ctx;
  if (!ctx) {
    return;
  }
  const src = `${ctx.databaseDir}/rdb`;
  const out = `${ctx.cacheDir}/MailDebugArchive.zip`;
  try {
    if (fs.accessSync(out)) {
      fs.unlinkSync(out);
    }
    await zlib.compressFile(src, out, {
      level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION
    });
    const data = new systemShare.SharedData({
      utd: utd.UniformDataType.ARCHIVE, uri: fileUri.getUriFromPath(out),
      title: label
    });
    await new systemShare.ShareController(data).show(ctx, {
      previewMode: systemShare.SharePreviewMode.DETAIL,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  } catch (e) {
  }
}
