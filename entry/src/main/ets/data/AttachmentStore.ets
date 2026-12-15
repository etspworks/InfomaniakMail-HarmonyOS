import { fileIo as fs } from '@kit.CoreFileKit';
import { Attachment, Message } from '../api/Models';
import { MAIL_HOST } from '../api/Api';
import { appState } from '../state/AppState';
import { mailboxStore } from './MailboxStore';

/** Attachments shown in the list: not inline (Message.notInlineAttachments of iOS). */
export function notInlineAttachments(m: Message): Attachment[] {
  return (m.attachments ?? []).filter((a) => !a.content_id || a.disposition === 'attachment');
}

export function ensureDir(d: string): void {
  if (!fs.accessSync(d)) {
    fs.mkdirSync(d, true);
  }
}

export function safeName(name: string): string {
  const n = name.replace(/[\/\\:*?"<>|\u0000-\u001f]/g, '_').trim();
  return n.length > 0 ? n : 'attachment';
}

/** Downloads attachments into the cache (Attachment.getLocalURL / saveAttachmentLocally of iOS) with their progress. */
@ObservedV2
export class AttachmentStore {
  /** Progress per attachment key while downloading (0..1). */
  @Trace progress: Record<string, number> = {};
  @Trace busy: boolean = false;
  @Trace archiveProgress: number = -1;

  key(owner: string, a: Attachment): string {
    return `${owner}_${a.part_id ?? a.uuid ?? a.name}`;
  }

  private dir(owner: string, a: Attachment): string {
    return `${appState.ctx!.cacheDir}/attachments/${owner.replace(
      /[^\w@.-]/g,
      '_'
    )}/${String(a.part_id ?? a.uuid ?? '0').replace(/[^\w.-]/g, '_')}`;
  }

  localPath(owner: string, a: Attachment): string {
    return `${this.dir(owner, a)}/${safeName(a.name)}`;
  }

  isLocal(owner: string, a: Attachment): boolean {
    return fs.accessSync(this.localPath(owner, a));
  }

  private setProgress(key: string, p: number | undefined): void {
    const r: Record<string, number> = {};
    Object.keys(this.progress).forEach((k) => {
      if (k !== key) {
        r[k] = this.progress[k];
      }
    });
    if (p !== undefined) {
      r[key] = p;
    }
    this.progress = r;
  }

  /** The local file of an attachment (of a message or draft: owner), downloaded if needed. */
  async fetch(owner: string, a: Attachment): Promise<string> {
    const path = this.localPath(owner, a);
    if (fs.accessSync(path)) {
      return path;
    }
    if (!a.resource) {
      throw new Error('resourceError');
    }
    ensureDir(this.dir(owner, a));
    const key = this.key(owner, a);
    this.setProgress(key, 0);
    try {
      await mailboxStore.api()
        .downloadStream(`${MAIL_HOST}${a.resource}`, path, (p: number) => this.setProgress(key, p));
    } finally {
      this.setProgress(key, undefined);
    }
    return path;
  }

  /** All attachments of a message as one zip (downloadAttachments / attachmentsArchive). */
  async archive(m: Message): Promise<string> {
    const dir = `${appState.ctx!.cacheDir}/attachments/archive`;
    ensureDir(dir);
    const tmp = `${dir}/download.zip`;
    this.archiveProgress = 0;
    try {
      const name = await mailboxStore.api().downloadStream(`${MAIL_HOST}${m.resource}/attachmentsArchive`, tmp,
        (p: number) => this.archiveProgress = p);
      const finalPath = `${dir}/${safeName(name || `${m.subject ?? 'attachments'}.zip`)}`;
      if (finalPath !== tmp) {
        fs.renameSync(tmp, finalPath);
      }
      return finalPath;
    } finally {
      this.archiveProgress = -1;
    }
  }
}

export const attachmentStore: AttachmentStore = new AttachmentStore();
