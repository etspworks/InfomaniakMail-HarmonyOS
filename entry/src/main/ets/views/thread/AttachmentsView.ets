import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { Attachment, Message } from '../../api/Models';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { attachmentStore, AttachmentStore, notInlineAttachments } from '../../data/AttachmentStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { AttachmentCard } from '../components/AttachmentCard';
import { PreviewRequest } from '../attachment/AttachmentPreview';
import { MAIL_API } from '../../api/Api';
import { mailboxStore } from '../../data/MailboxStore';
import { ensureDir, safeName } from '../../data/AttachmentStore';

/** SwissTransferAttachment.File */
export interface STFile {
  uuid: string;
  name: string;
  size: number;
  type: string;
}

/** SwissTransferAttachment: files of a big message sent through SwissTransfer (Message.stUuid). */
export interface STContainer {
  uuid: string;
  nbfiles: number;
  size: number;
  files: STFile[];
}

/** AttachmentsView of a message: the tiles, "n attachments (size)" and Download all. */
@ComponentV2
export struct AttachmentsView {
  @Param message: Message | undefined = undefined;
  @Local store: AttachmentStore = attachmentStore;
  @Local transfer: STContainer | undefined = undefined;
  @Local stProgress: Record<string, number> = {};
  private stLoaded: string = '';

  aboutToAppear(): void {
    this.loadTransfer();
  }

  @Monitor('message')
  onMessage(): void {
    this.loadTransfer();
  }

  /** MailboxManager.swissTransferAttachment(message:) */
  private async loadTransfer(): Promise<void> {
    const id = this.message?.st_uuid;
    if (!id || this.stLoaded === id) {
      return;
    }
    this.stLoaded = id;
    try {
      this.transfer = await mailboxStore.api().get<STContainer>(`${MAIL_API}/swisstransfer/containers/${id}`);
    } catch (e) {
      // try?: the transfer files are just not shown
    }
  }

  private stUrl(): string {
    return `${MAIL_API}/swisstransfer/containers/${this.transfer?.uuid ?? ''}`;
  }

  private stDir(): string {
    const d = `${appState.ctx!.cacheDir}/attachments/swisstransfer/${(this.transfer?.uuid ?? '0').replace(
      /[^\w-]/g,
      '_'
    )}`;
    ensureDir(d);
    return d;
  }

  private setStProgress(key: string, p: number | undefined): void {
    const r: Record<string, number> = {};
    Object.keys(this.stProgress).forEach((k) => {
      if (k !== key) {
        r[k] = this.stProgress[k];
      }
    });
    if (p !== undefined) {
      r[key] = p;
    }
    this.stProgress = r;
  }

  /** DocumentPicker(.exportContent): the files are saved where the user picks. */
  private async exportFiles(paths: string[]): Promise<void> {
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = paths.map((p) => p.substring(p.lastIndexOf('/') + 1));
    const uris = await new picker.DocumentViewPicker(appState.ctx as Context).save(options);
    uris.forEach((uri, i) => {
      if (i >= paths.length) {
        return;
      }
      const src = fs.openSync(paths[i], fs.OpenMode.READ_ONLY);
      const dst = fs.openSync(uri, fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try {
        fs.copyFileSync(src.fd, dst.fd);
      } finally {
        fs.closeSync(src);
        fs.closeSync(dst);
      }
    });
  }

  /** downloadSwissTransferAttachment: download one file, then export it. */
  private async openTransferFile(f: STFile): Promise<void> {
    if (this.store.busy) {
      return;
    }
    this.store.busy = true;
    try {
      const path = `${this.stDir()}/${safeName(f.name)}`;
      if (!fs.accessSync(path)) {
        this.setStProgress(f.uuid, 0);
        await mailboxStore.api().downloadStream(`${this.stUrl()}/files/${f.uuid}`, path,
          (p: number) => this.setStProgress(f.uuid, p));
      }
      this.setStProgress(f.uuid, undefined);
      await this.exportFiles([path]);
    } catch (e) {
      this.setStProgress(f.uuid, undefined);
      appState.showSnack(Res.s('errorUnknown'));
    } finally {
      this.store.busy = false;
    }
  }

  private list(): Attachment[] {
    return this.message ? notInlineAttachments(this.message) : [];
  }

  /** formattedText (attachments and SwissTransfer files, as a list) + formattedSize */
  private summary(): string {
    const list = this.list();
    let size = list.reduce((s: number, a: Attachment) => s + (a.size ?? 0), 0);
    const parts: string[] = [];
    if (list.length > 0) {
      parts.push(Res.p('attachmentQuantity', list.length));
    }
    if (this.transfer) {
      parts.push(Res.p('fileQuantity', this.transfer.nbfiles));
      size += this.transfer.size;
    }
    let text = parts.join(', ');
    try {
      text = new Intl.ListFormat(Fmt.locale(), { type: 'conjunction' } as Intl.ListFormatOptions).format(parts);
    } catch (e) {
      text = parts.join(', ');
    }
    return `${text} (${Fmt.fileSize(size)})`;
  }

  private async open(a: Attachment): Promise<void> {
    const m = this.message;
    if (!m || this.store.busy) {
      return;
    }
    this.store.busy = true;
    try {
      const path = await this.store.fetch(m.uid, a);
      mainState.push('attachment', PreviewRequest.local(a.name, a.mime_type, path));
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    } finally {
      this.store.busy = false;
    }
  }

  /** DocumentPicker(.exportContent): the archive is saved where the user picks. */
  private async downloadAll(): Promise<void> {
    const m = this.message;
    if (!m || this.store.busy) {
      return;
    }
    this.store.busy = true;
    try {
      const paths: string[] = [];
      if (this.list().length > 0) {
        paths.push(await this.store.archive(m));
      }
      if (this.transfer) {
        const tmp = `${this.stDir()}/download.zip`;
        this.store.archiveProgress = 0;
        try {
          const name = await mailboxStore.api().downloadStream(`${this.stUrl()}/files/download`, tmp,
            (p: number) => this.store.archiveProgress = p);
          const finalPath = `${this.stDir()}/${safeName(name || 'SwissTransfer.zip')}`;
          if (finalPath !== tmp) {
            fs.renameSync(tmp, finalPath);
          }
          paths.push(finalPath);
        } finally {
          this.store.archiveProgress = -1;
        }
      }
      await this.exportFiles(paths);
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    } finally {
      this.store.busy = false;
    }
  }

  build() {
    Column({ space: Pad.medium }) {
      Scroll() {
        Row({ space: Pad.mini }) {
          ForEach(this.list(), (a: Attachment) => {
            AttachmentCard({
              title: a.name,
              subtitle: Fmt.fileSize(a.size ?? 0),
              mime: a.mime_type,
              circular: true,
              progress: this.store.progress[this.store.key(this.message!.uid, a)] ?? 1
            })
              .onClick(() => this.open(a))
              .accessibilityText(a.name)
          }, (a: Attachment) => this.store.key(this.message!.uid, a))
          ForEach(this.transfer?.files ?? [], (f: STFile) => {
            AttachmentCard({
              title: f.name,
              subtitle: Fmt.fileSize(f.size),
              mime: f.type,
              circular: true,
              progress: this.stProgress[f.uuid] ?? 1
            })
              .onClick(() => this.openTransferFile(f))
              .accessibilityText(f.name)
          }, (f: STFile) => f.uuid)
        }
        .padding({ left: Pad.medium, right: Pad.medium, top: 1, bottom: 1 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .align(Alignment.Start)
      .width('100%')

      Row({ space: Pad.mini }) {
        Image($r('app.media.attachment'))
          .width(16)
          .height(16)
          .attributeModifier(iconTint($r('app.media.attachment'), $r('app.color.textSecondaryColor')))
        Column({ space: Pad.micro }) {
          Text(this.summary())
            .attributeModifier(TS.bodySmallSecondary)
          Row({ space: Pad.mini }) {
            if (this.store.archiveProgress > 0 && this.store.archiveProgress < 1) {
              Progress({ value: this.store.archiveProgress * 100, total: 100, type: ProgressType.Ring })
                .width(16)
                .height(16)
                .color(settings.primary())
                .backgroundColor('#1A808080')
                .style({ strokeWidth: 3 })
            }
            Text(Res.s('buttonDownloadAll'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.store.busy ? $r('app.color.textTertiaryColor') : settings.primary())
              .onClick(() => this.downloadAll())
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .alignItems(VerticalAlign.Top)
      .padding({ left: Pad.medium, right: Pad.medium })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ bottom: Pad.medium })
  }
}
