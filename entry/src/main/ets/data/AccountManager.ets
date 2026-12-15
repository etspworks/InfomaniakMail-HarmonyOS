import { PushNotifications } from '../common/PushNotifications';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Api, API_HOST, MAIL_API, MailError, TokenListener } from '../api/Api';
import { ApiToken, TokenStore } from '../api/TokenStore';
import { Auth } from '../api/Auth';
import { Mailbox, MailboxPermissions, ExternalMailInfo, SendersRestrictions, Quotas, UserProfile } from '../api/Models';
import { Prefs } from '../common/Prefs';
import { Db } from './Db';

export function mailboxObjectId(m: Mailbox): string {
  return `${m.mailbox_id}_${m.userId ?? 0}`;
}

/** AccountManager + MailboxInfosManager + UserProfileStore of the iOS app. */
export class AccountManager implements TokenListener {
  private apis: Map<number, Api> = new Map();
  onDisconnected: ((userId: number) => void) | undefined = undefined;

  get currentUserId(): number {
    return Prefs.num('currentMailUserId', 0);
  }

  set currentUserId(v: number) {
    Prefs.set('currentMailUserId', v);
  }

  get currentMailboxId(): number {
    return Prefs.num('currentMailboxId', 0);
  }

  set currentMailboxId(v: number) {
    Prefs.set('currentMailboxId', v);
  }

  accounts(): ApiToken[] {
    return TokenStore.all();
  }

  currentAccount(): ApiToken | undefined {
    return TokenStore.tokenFor(this.currentUserId) ?? TokenStore.all()[0];
  }

  onTokenRefreshed(t: ApiToken): void {
    hilog.info(0x0000, 'Account', 'token refreshed for %{private}d', t.user_id);
  }

  onRefreshFailed(t: ApiToken): void {
    this.onDisconnected?.(t.user_id);
  }

  api(userId: number): Api | undefined {
    let a = this.apis.get(userId);
    if (!a) {
      const t = TokenStore.tokenFor(userId);
      if (!t) {
        return undefined;
      }
      a = new Api(t, this);
      this.apis.set(userId, a);
    }
    return a;
  }

  // ---- user profiles
  user(userId: number): UserProfile | undefined {
    const r = Db.rows('SELECT json FROM user_profile WHERE id = ?', [userId]);
    return r.length > 0 ? JSON.parse(r[0]) as UserProfile : undefined;
  }

  private saveUser(u: UserProfile): void {
    Db.exec('INSERT OR REPLACE INTO user_profile (id, json) VALUES (?, ?)', [u.id, JSON.stringify(u)]);
  }

  // ---- mailboxes
  mailboxes(userId: number): Mailbox[] {
    return Db.rows('SELECT json FROM mailbox WHERE user_id = ? ORDER BY rowid', [userId])
      .map((j) => JSON.parse(j) as Mailbox);
  }

  allMailboxes(): Mailbox[] {
    return Db.rows('SELECT json FROM mailbox ORDER BY rowid').map((j) => JSON.parse(j) as Mailbox);
  }

  mailbox(mailboxId: number, userId: number): Mailbox | undefined {
    return this.mailboxes(userId).find((m) => m.mailbox_id === mailboxId);
  }

  saveMailbox(m: Mailbox): void {
    Db.exec('INSERT OR REPLACE INTO mailbox (object_id, user_id, mailbox_id, json) VALUES (?, ?, ?, ?)',
      [mailboxObjectId(m), m.userId ?? 0, m.mailbox_id, JSON.stringify(m)]);
  }

  /** Returns the mailboxes that were removed. */
  private storeMailboxes(userId: number, list: Mailbox[]): Mailbox[] {
    const old = this.mailboxes(userId);
    const removed = old.filter((o) => !list.some((n) => n.mailbox_id === o.mailbox_id));
    Db.tx(() => {
      Db.exec('DELETE FROM mailbox WHERE user_id = ?', [userId]);
      list.forEach((m) => {
        m.userId = userId;
        const prev = old.find((o) => o.mailbox_id === m.mailbox_id);
        if (prev) {
          m.unseen_messages = m.unseen_messages ?? prev.unseen_messages;
        }
        this.saveMailbox(m);
      });
    });
    return removed;
  }

  currentMailbox(): Mailbox | undefined {
    const uid = this.currentAccount()?.user_id ?? 0;
    const list = this.mailboxes(uid);
    return list.find((m) => m.mailbox_id === this.currentMailboxId && !m.is_locked) ?? list.find((m) => !m.is_locked);
  }

  // ---- login
  async createAndSetCurrentAccount(code: string): Promise<void> {
    const token = await Auth.exchange(code);
    try {
      const mailboxes = await this.createAccount(token);
      await this.setCurrentAccount(token, mailboxes);
    } catch (e) {
      this.removeTokenAndAccountFor(token.user_id);
      throw e as Error;
    }
  }

  async createAccount(token: ApiToken): Promise<Mailbox[]> {
    TokenStore.add(token);
    this.apis.delete(token.user_id);
    const api = this.api(token.user_id) as Api;
    const user = await api.get<UserProfile>(`${API_HOST}/2/profile?with=emails,phones`);
    this.saveUser(user);
    const mailboxes = await api.get<Mailbox[]>(`${MAIL_API}/mailbox?with=unseen,aliases`);
    if (mailboxes.length === 0) {
      throw new MailError('noMailbox');
    }
    await this.fetchMailboxesMetadata(mailboxes, api);
    this.storeMailboxes(token.user_id, mailboxes);
    return mailboxes;
  }

  async setCurrentAccount(token: ApiToken, mailboxes: Mailbox[]): Promise<void> {
    const available = mailboxes.filter((m) => !m.is_locked);
    const main = available.find((m) => m.is_primary) ?? available[0];
    if (main) {
      PushNotifications.updateTopicsIfNeeded(token.user_id, [`mailbox-${main.mailbox_id}`]);
    }
    this.currentUserId = token.user_id;
    if (main) {
      this.currentMailboxId = main.mailbox_id;
    }
  }

  async updateUser(userId: number): Promise<Mailbox[]> {
    const api = this.api(userId);
    if (!api) {
      throw new MailError('noToken');
    }
    const user = await api.get<UserProfile>(`${API_HOST}/2/profile?with=emails,phones`);
    this.saveUser(user);
    const mailboxes = await api.get<Mailbox[]>(`${MAIL_API}/mailbox?with=unseen,aliases`);
    if (mailboxes.length === 0) {
      this.removeAccountFor(userId);
      throw new MailError('noMailbox');
    }
    await this.fetchMailboxesMetadata(mailboxes, api);
    const removed = this.storeMailboxes(userId, mailboxes);
    removed.forEach((m) => Db.clearMailbox(mailboxObjectId(m)));
    return mailboxes;
  }

  private async fetchMailboxesMetadata(mailboxes: Mailbox[], api: Api): Promise<void> {
    await Promise.all(mailboxes.filter((m) => !m.is_locked).map(async (m) => {
      const perm = api.get<MailboxPermissions>(
        `${MAIL_API}/mailbox/permissions?access_id=${m.access_id}&product_id=${m.hosting_id}`
      )
        .catch(() => undefined);
      const ext = api.get<ExternalMailInfo>(
        `${API_HOST}/1/mail_hostings/${m.hosting_id}/mailboxes/${m.mailbox}/external_mail_flag`
      )
        .catch(() => undefined);
      const restr = api.get<SendersRestrictions>(
        `${MAIL_API}/securedProxy/1/mail_hostings/${m.hosting_id}/mailboxes/${m.mailbox}?with=authorized_senders,blocked_senders`
      )
        .catch(() => undefined);
      if (m.is_limited) {
        const q = await api.get<Quotas>(
          `${MAIL_API}/mailbox/quotas?mailbox=${m.mailbox}&product_id=${m.hosting_id}&unit=B`
        )
          .catch(() => undefined);
        m.quotas = q;
      }
      m.permissions = await perm;
      m.externalMailInfo = await ext;
      m.sendersRestrictions = await restr;
    }));
  }

  switchAccount(userId: number): void {
    this.currentUserId = userId;
    const mbs = this.mailboxes(userId);
    const first = mbs.find((m) => m.is_primary && !m.is_locked) ?? mbs.find((m) => !m.is_locked);
    if (first) {
      this.currentMailboxId = first.mailbox_id;
    }
  }

  switchMailbox(m: Mailbox): void {
    this.currentUserId = m.userId ?? this.currentUserId;
    this.currentMailboxId = m.mailbox_id;
  }

  removeAccountFor(userId: number): void {
    this.mailboxes(userId).forEach((m) => Db.clearMailbox(mailboxObjectId(m)));
    Db.exec('DELETE FROM mailbox WHERE user_id = ?', [userId]);
    Db.exec('DELETE FROM user_profile WHERE id = ?', [userId]);
    if (this.currentUserId === userId) {
      this.currentUserId = 0;
      this.currentMailboxId = 0;
    }
  }

  removeTokenAndAccountFor(userId: number): void {
    const t = TokenStore.tokenFor(userId);
    TokenStore.remove(userId);
    PushNotifications.removeStoredTokenFor(userId);
    this.apis.delete(userId);
    this.removeAccountFor(userId);
    if (t) {
      Auth.logout(t);
    }
  }
}

export const accountManager: AccountManager = new AccountManager();
