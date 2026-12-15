import { Badge } from '../common/Badge';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Api, MAIL_API, MAIL_HOST } from '../api/Api';
import { Folder, Mailbox, Message, Thread, ThreadResult, UserProfile } from '../api/Models';
import { accountManager, mailboxObjectId } from './AccountManager';
import { Db } from './Db';
import { settings } from '../common/Settings';

export const ROLE_ORDER: Record<string, number> = {
  'INBOX': 1, 'COMMERCIAL': 2, 'SOCIALNETWORKS': 3, 'SENT': 4, 'SCHEDULED_DRAFTS': 5, 'SNOOZED': 6, 'DRAFT': 7,
  'SPAM': 8, 'TRASH': 9, 'ARCHIVE': 10
};

export const KNOWN_ROLES: string[] = ['ARCHIVE', 'COMMERCIAL', 'DRAFT', 'INBOX', 'SCHEDULED_DRAFTS', 'SENT', 'SNOOZED',
  'SOCIALNETWORKS', 'SPAM', 'TRASH'];

export function roleIcon(role: string | undefined): Resource {
  switch (role) {
    case 'ARCHIVE':
      return $r('app.media.archives');
    case 'COMMERCIAL':
      return $r('app.media.promotions');
    case 'DRAFT':
      return $r('app.media.draft');
    case 'SCHEDULED_DRAFTS':
      return $r('app.media.clock_paperplane');
    case 'INBOX':
      return $r('app.media.drawer');
    case 'SENT':
      return $r('app.media.send');
    case 'SNOOZED':
      return $r('app.media.alarm_clock');
    case 'SOCIALNETWORKS':
      return $r('app.media.social_media');
    case 'SPAM':
      return $r('app.media.spam');
    case 'TRASH':
      return $r('app.media.bin');
    default:
      return $r('app.media.folder');
  }
}

/** A folder of the side menu with its depth (FolderListViewModel). */
export class FolderNode {
  folder: Folder;
  depth: number;
  parentId: string;
  hasSubFolders: boolean;

  constructor(folder: Folder, depth: number, parentId: string, hasSubFolders: boolean) {
    this.folder = folder;
    this.depth = depth;
    this.parentId = parentId;
    this.hasSubFolders = hasSubFolders;
  }
}

/** MailboxManager of the iOS app: the current mailbox, its folders and threads, cached in the Db. */
@ObservedV2
export class MailboxStore {
  @Trace mailbox: Mailbox | undefined = undefined;
  @Trace user: UserProfile | undefined = undefined;
  @Trace folders: Folder[] = [];
  @Trace expanded: Record<string, boolean> = {};
  @Trace foldersVersion: number = 0;
  @Trace threadsVersion: number = 0;
  /** FeatureFlagsManager: flags enabled for this mailbox (cached, refreshed on open). */
  @Trace features: string[] = [];

  get mb(): string {
    return this.mailbox ? mailboxObjectId(this.mailbox) : '';
  }

  api(): Api {
    return accountManager.api(this.mailbox?.userId ?? 0) as Api;
  }

  get uuid(): string {
    return this.mailbox?.uuid ?? '';
  }

  hasInbox(m: Mailbox): boolean {
    return Db.rows('SELECT json FROM folder WHERE mb = ?', [mailboxObjectId(m)])
      .some((j) => (JSON.parse(j) as Folder).role === 'INBOX');
  }

  async open(m: Mailbox): Promise<void> {
    this.mailbox = m;
    this.user = accountManager.user(m.userId ?? 0);
    this.loadFolders();
    const ff = Db.kvGet(this.mb, 'featureFlags');
    this.features = ff ? JSON.parse(ff) as string[] : [];
    this.refreshFeatures();
  }

  async refreshFeatures(): Promise<void> {
    const mb = this.mb;
    try {
      const flags = await this.api().get<string[]>(`${MAIL_API}/feature-flag/check?mailbox_uuid=${this.uuid}`);
      if (mb === this.mb) {
        this.features = flags;
        Db.kvSet(mb, 'featureFlags', JSON.stringify(flags));
      }
    } catch (e) {
      hilog.warn(0x0000, 'Mailbox', 'feature flags failed');
    }
  }

  /** FeatureAvailableService.isAvailable */
  isAvailable(feature: string): boolean {
    switch (feature) {
      case 'snooze':
        return this.features.includes('mail-snooze') && settings.threadMode === 'conversation';
      case 'emojiReaction':
        return this.features.includes('mail-emoji-reaction') && settings.threadMode === 'conversation';
      case 'summarize':
        return this.features.includes('mail-email-summary');
      case 'translate':
        return this.features.includes('mail-translate-email');
      case 'replyWithEuria':
        return this.features.includes('mail-reply-with-euria');
      default:
        return this.features.includes(feature);
    }
  }

  private loadFolders(): void {
    const all = Db.rows('SELECT json FROM folder WHERE mb = ? ORDER BY rowid', [this.mb])
      .map((j) => JSON.parse(j) as Folder);
    this.folders = all;
    const exp = Db.kvGet(this.mb, 'expanded');
    this.expanded = exp ? JSON.parse(exp) as Record<string, boolean> : {};
    this.foldersVersion++;
  }

  /** Top-level folders as returned by the API (children nested). */
  roots(): Folder[] {
    return this.folders;
  }

  allFlat(): Folder[] {
    const out: Folder[] = [];
    const walk = (list: Folder[]) => {
      list.forEach((f) => {
        out.push(f);
        if (f.children) {
          walk(f.children);
        }
      });
    };
    walk(this.folders);
    return out;
  }

  folderWithRole(role: string): Folder | undefined {
    return this.allFlat().find((f) => f.role === role);
  }

  folder(id: string): Folder | undefined {
    return this.allFlat().find((f) => f.id === id);
  }

  static localizedName(f: Folder): string {
    return f.name;
  }

  private filterUnknown(list: Folder[]): Folder[] {
    return list.map((f) => {
      if (f.role && !KNOWN_ROLES.includes(f.role)) {
        f.role = undefined;
      }
      if (f.children) {
        f.children = this.filterUnknown(f.children);
      }
      return f;
    });
  }

  async refreshAllFolders(): Promise<void> {
    if (!this.mailbox) {
      return;
    }
    const res = await this.api().get<Folder[]>(`${MAIL_API}/mail/${this.uuid}/folder?with=ik-static`);
    const list = this.filterUnknown(res);
    const mb = this.mb;
    Db.tx(() => {
      Db.exec('DELETE FROM folder WHERE mb = ?', [mb]);
      list.forEach((
        f
      ) => Db.exec('INSERT OR REPLACE INTO folder (mb, id, json) VALUES (?, ?, ?)', [mb, f.id, JSON.stringify(f)]));
    });
    const ids = new Set<string>();
    const walk = (l: Folder[]) => l.forEach((f) => {
      ids.add(f.id);
      if (f.children) {
        walk(f.children);
      }
    });
    walk(list);
    Db.rows('SELECT DISTINCT folder_id FROM thread WHERE mb = ?', [mb]).forEach((fid) => {
      if (!ids.has(fid) && fid !== 'search') {
        Db.exec('DELETE FROM thread WHERE mb = ? AND folder_id = ?', [mb, fid]);
      }
    });
    this.loadFolders();
    Badge.update(); // MailboxManager.refreshFolderContent (inbox) -> updateUnreadCountBadge
  }

  setExpanded(id: string, v: boolean): void {
    const e: Record<string, boolean> = {};
    Object.keys(this.expanded).forEach((k) => e[k] = this.expanded[k]);
    e[id] = v;
    this.expanded = e;
    Db.kvSet(this.mb, 'expanded', JSON.stringify(e));
  }

  isExpanded(id: string): boolean {
    return this.expanded[id] ?? true;
  }

  /** Updates the unread count of a folder (stored in its JSON). */
  setUnread(folderId: string, count: number): void {
    const mb = this.mb;
    const update = (list: Folder[]): boolean => list.some((f) => {
      if (f.id === folderId) {
        f.unread_count = count;
        return true;
      }
      return f.children ? update(f.children) : false;
    });
    const roots = this.folders.slice();
    if (update(roots)) {
      Db.tx(() => roots.forEach((
        f
      ) => Db.exec('UPDATE folder SET json = ? WHERE mb = ? AND id = ?', [JSON.stringify(f), mb, f.id])));
      this.folders = roots;
      this.foldersVersion++;
    }
  }

  /** Threads of the folders whose menu entry depends on their content (drafts, scheduled, snoozed). */
  async refreshCountedFolders(): Promise<void> {
    for (const role of ['DRAFT', 'SCHEDULED_DRAFTS', 'SNOOZED']) {
      const f = this.folderWithRole(role);
      if (f) {
        try {
          const r = await this.fetchThreads(f, 0, 'all');
          this.storeThreads(f.id, r.threads ?? [], true);
        } catch (e) {
        }
      }
    }
  }

  // ---- folder management
  async createFolder(name: string, parent?: Folder): Promise<Folder> {
    const body: Record<string, string> = { 'name': name };
    if (parent) {
      body['path'] = parent.path;
    }
    const f = await this.api().post<Folder>(`${MAIL_API}/mail/${this.uuid}/folder`, body);
    await this.refreshAllFolders();
    return f;
  }

  async renameFolder(f: Folder, name: string): Promise<void> {
    await this.api()
      .post<Folder>(`${MAIL_API}/mail/${this.uuid}/folder/${f.id}/rename`, { 'name': name } as Record<string, string>);
    await this.refreshAllFolders();
  }

  async deleteFolder(f: Folder): Promise<void> {
    await this.api().del<Object>(`${MAIL_API}/mail/${this.uuid}/folder/${f.id}`);
    await this.refreshAllFolders();
  }

  async flushFolder(f: Folder): Promise<void> {
    await this.api().post<boolean>(`${MAIL_API}/mail/${this.uuid}/folder/${f.id}/flush`);
    this.storeThreads(f.id, [], true);
  }

  /** Names of sibling folders (to check duplicates when creating). */
  siblingNames(parent?: Folder): string[] {
    const list = parent ? (parent.children ?? []) : this.folders;
    return list.map((f) => f.name.toLowerCase());
  }

  // ---- threads
  cachedThreads(folderId: string): Thread[] {
    const list = Db.rows('SELECT json FROM thread WHERE mb = ? AND folder_id = ? ORDER BY date DESC', [
      this.mb,
      folderId
    ])
      .map((j) => JSON.parse(j) as Thread);
    // ThreadsSort: snoozed by snooze end date, scheduled by date, both ascending.
    const role = this.folder(folderId)?.role;
    if (role === 'SNOOZED' || role === 'SCHEDULED_DRAFTS') {
      const key = (
        t: Thread
      ): number => new Date((role === 'SNOOZED' ? t.snooze_end_date : undefined) ?? t.date).getTime();
      list.reverse();
      list.sort((a, b) => key(a) - key(b));
    }
    return list;
  }

  lastUpdate(folderId: string): number {
    const v = Db.kvGet(this.mb, `lastUpdate_${folderId}`);
    return v ? Number.parseInt(v) : 0;
  }

  /** Threads just moved out of a folder: a refresh right after may still list them (server lag). */
  private removedAt: Map<string, number> = new Map();

  storeThreads(folderId: string, threads: Thread[], replace: boolean): void {
    const mb = this.mb;
    const now = Date.now();
    if (replace) {
      threads = threads.filter((t) => now - (this.removedAt.get(`${folderId}/${t.uid}`) ?? 0) > 15000);
    } else {
      threads.forEach((t) => this.removedAt.delete(`${folderId}/${t.uid}`));
    }
    Db.tx(() => {
      if (replace) {
        Db.exec('DELETE FROM thread WHERE mb = ? AND folder_id = ?', [mb, folderId]);
      }
      threads.forEach((t) => {
        t.folderId = folderId;
        dedupeThread(t, folderId);
        Db.exec('INSERT OR REPLACE INTO thread (mb, folder_id, uid, date, json) VALUES (?, ?, ?, ?, ?)',
          [mb, folderId, t.uid, t.date, JSON.stringify(t)]);
      });
    });
    this.threadsVersion++;
  }

  /** AccountManager.cleanAllRealms after a thread mode change: the cached lists of every mailbox are dropped. */
  resetThreads(): void {
    Db.exec('DELETE FROM thread', []);
    this.threadsVersion++;
  }

  updateThread(t: Thread): void {
    if (!t.folderId) {
      // A search result: its messages are the same as in the folder caches (one Message per uid in iOS Realm).
      this.mergeMessageFlags(t);
      this.threadsVersion++;
      return;
    }
    Db.exec('UPDATE thread SET json = ?, date = ? WHERE mb = ? AND folder_id = ? AND uid = ?',
      [JSON.stringify(t), t.date, this.mb, t.folderId, t.uid]);
    this.threadsVersion++;
  }

  private mergeMessageFlags(t: Thread): void {
    const byUid: Map<string, Message> = new Map();
    t.messages.forEach((m) => byUid.set(m.uid, m));
    const folders = Db.rows('SELECT folder_id FROM thread WHERE mb = ? AND uid = ?', [this.mb, t.uid]);
    folders.forEach((folder) => {
      const json = Db.rows('SELECT json FROM thread WHERE mb = ? AND folder_id = ? AND uid = ?', [
        this.mb,
        folder,
        t.uid
      ]);
      if (json.length === 0) {
        return;
      }
      const cached = JSON.parse(json[0]) as Thread;
      cached.messages.forEach((m) => {
        const src = byUid.get(m.uid);
        if (src) {
          m.seen = src.seen;
          m.flagged = src.flagged;
        }
      });
      cached.unseen_messages = cached.messages.filter((m) => !m.seen).length;
      cached.flagged = cached.messages.some((m) => m.flagged);
      Db.exec('UPDATE thread SET json = ? WHERE mb = ? AND folder_id = ? AND uid = ?',
        [JSON.stringify(cached), this.mb, folder, t.uid]);
    });
  }

  removeThreads(folderId: string, uids: string[]): void {
    const mb = this.mb;
    uids.forEach((u) => this.removedAt.set(`${folderId}/${u}`, Date.now()));
    Db.tx(() => uids.forEach((
      u
    ) => Db.exec('DELETE FROM thread WHERE mb = ? AND folder_id = ? AND uid = ?', [mb, folderId, u])));
    this.threadsVersion++;
  }

  async fetchThreads(folder: Folder, offset: number, filter: string): Promise<ThreadResult> {
    const isDraft = folder.role === 'DRAFT';
    let url = `${MAIL_API}/mail/${this.uuid}/folder/${folder.id}/message?offset=${offset}&thread=${isDraft ||
      settings.threadMode === 'message' ?
      'off' :
      'on'}` +
      `&with=emoji_reactions_per_message`;
    if (filter !== 'all') {
      url += `&filters=${filter}`;
    }
    return this.api().get<ThreadResult>(url);
  }

  async fetchThreadsResource(resource: string): Promise<ThreadResult> {
    return this.api().get<ThreadResult>(`${MAIL_HOST}${resource}`);
  }

  // ---- messages
  cachedMessage(uid: string): Message | undefined {
    const r = Db.rows('SELECT json FROM message WHERE mb = ? AND uid = ?', [this.mb, uid]);
    return r.length > 0 ? JSON.parse(r[0]) as Message : undefined;
  }

  async fetchMessage(m: Message): Promise<Message> {
    const sep = m.resource.includes('?') ? '&' : '?';
    const full = await this.api().get<Message>(
      `${MAIL_HOST}${m.resource}${sep}prefered_format=html&with=auto_uncrypt,recipient_provider_source,emoji_reactions_per_message`
    );
    full.fullyDownloaded = true;
    Db.exec('INSERT OR REPLACE INTO message (mb, uid, json) VALUES (?, ?, ?)', [
      this.mb,
      full.uid,
      JSON.stringify(full)
    ]);
    return full;
  }

  log(msg: string): void {
    hilog.info(0x0000, 'Mailbox', '%{public}s', msg);
  }
}

export const mailboxStore: MailboxStore = new MailboxStore();

/**
 * Thread.addMessageIfNeeded of iOS: a message present twice (same Message-ID, e.g. sent to oneself) shows once;
 * the copy in the thread's folder is kept, the other goes to duplicates.
 */
export function dedupeThread(t: Thread, folderId: string): void {
  const kept: Message[] = [];
  const duplicates: Message[] = t.duplicates ?? [];
  t.messages.forEach((m: Message) => {
    const i = m.msg_id ? kept.findIndex((k) => k.msg_id === m.msg_id) : -1;
    if (i < 0) {
      kept.push(m);
    } else if (kept[i].folder_id === folderId) {
      duplicates.push(m);
    } else {
      duplicates.push(kept[i]);
      kept[i] = m;
    }
  });
  t.messages = kept;
  t.duplicates = duplicates;
  // Thread.recomputeThread: the flags come from the messages.
  t.flagged = kept.some((m) => m.flagged);
}
