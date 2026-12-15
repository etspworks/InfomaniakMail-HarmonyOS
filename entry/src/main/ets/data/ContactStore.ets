import { MAIL_API } from '../api/Api';
import { AddressBook, ContactEmail, GroupContact, InfomaniakContact } from '../api/Models';
import { Db } from './Db';
import { mailboxStore } from './MailboxStore';

/** A merged contact (MergedContact of the iOS app): one per email. */
export class MailContact {
  email: string;
  name: string;
  avatar: string;
  remote: boolean;
  contactedTimes: number;
  /** remoteAddressBookId / remoteGroupContactId */
  addressBookIds: number[] = [];
  groupIds: number[] = [];

  constructor(email: string, name: string, avatar: string, remote: boolean, contactedTimes: number) {
    this.email = email;
    this.name = name;
    this.avatar = avatar;
    this.remote = remote;
    this.contactedTimes = contactedTimes;
  }
}

/** Case and diacritic insensitive form ([cd] predicates). */
export function foldText(x: string): string {
  return x.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
}

/** ContactManager of the iOS app: Infomaniak address book contacts (local phone contacts are not read). */
@ObservedV2
export class ContactStore {
  @Trace version: number = 0;
  private byEmail: Map<string, MailContact> = new Map();
  addressBooks: AddressBook[] = [];
  private loadedFor: string = '';

  private key(): string {
    return `${mailboxStore.mailbox?.userId ?? 0}`;
  }

  loadCached(): void {
    const k = this.key();
    if (this.loadedFor === k) {
      return;
    }
    this.loadedFor = k;
    const raw = Db.kvGet('user_' + k, 'contacts');
    this.index(raw ? JSON.parse(raw) as InfomaniakContact[] : []);
    const ab = Db.kvGet('user_' + k, 'addressbooks');
    this.addressBooks = ab ? JSON.parse(ab) as AddressBook[] : [];
  }

  private index(list: InfomaniakContact[]): void {
    const map: Map<string, MailContact> = new Map();
    list.forEach((c) => {
      const name = c.name ?? `${c.firstname ?? ''} ${c.lastname ?? ''}`.trim();
      const emails: string[] = [];
      const raw: Object[] = (c.emails ?? []) as Object[];
      raw.forEach((e: Object) => {
        emails.push(typeof e === 'string' ? e as string : (e as ContactEmail).email);
      });
      emails.forEach((e) => {
        const times = c.contacted_times ? (c.contacted_times[e] ?? 0) : 0;
        const mc = new MailContact(e, name, c.avatar ?? '', true, times);
        mc.addressBookIds = c.addressbook_id !== undefined ? [c.addressbook_id] : [];
        mc.groupIds = c.categories ?? [];
        map.set(e.toLowerCase(), mc);
      });
    });
    this.byEmail = map;
    this.version++;
  }

  private lastRefresh: number = 0;
  private lastRefreshFor: string = '';

  /** ContactManager.refreshContactsAndAddressBooksIfNeeded: at most once a minute (CacheManager on foreground). */
  async refreshIfNeeded(): Promise<void> {
    if (!mailboxStore.mailbox) {
      return;
    }
    if (this.lastRefreshFor === this.key() && Date.now() - this.lastRefresh < 60000) {
      return;
    }
    this.lastRefreshFor = this.key();
    this.lastRefresh = Date.now();
    await this.refresh();
  }

  async refresh(): Promise<void> {
    this.loadCached();
    try {
      const api = mailboxStore.api();
      const list = await api.get<InfomaniakContact[]>(
        `${MAIL_API}/pim/contact/all?with=emails,details,others,contacted_times&filters=has_email`);
      Db.kvSet('user_' + this.key(), 'contacts', JSON.stringify(list));
      this.index(list);
      const books = await api.get<AddressBook[] | Record<string, AddressBook[]>>(
        `${MAIL_API}/pim/addressbook?with=categories,account_name`);
      this.addressBooks = Array.isArray(books) ?
        books as AddressBook[] :
        ((books as Record<string, AddressBook[]>)['addressbooks'] ?? []);
      Db.kvSet('user_' + this.key(), 'addressbooks', JSON.stringify(this.addressBooks));
    } catch (e) {
    }
  }

  isContact(email: string): boolean {
    this.loadCached();
    return this.byEmail.has(email.toLowerCase());
  }

  contact(email: string): MailContact | undefined {
    this.loadCached();
    return this.byEmail.get(email.toLowerCase());
  }

  /** frozenContactsAsync: contacts whose name or email contains the text (case and diacritic insensitive), most
   * contacted first. */
  search(text: string, limit: number = 10): MailContact[] {
    this.loadCached();
    const q = foldText(text.trim().replace(/\s+/g, ' '));
    if (q.length === 0) {
      return [];
    }
    const out: MailContact[] = [];
    this.byEmail.forEach((c) => {
      if (foldText(c.email).includes(q) || foldText(c.name).includes(q)) {
        out.push(c);
      }
    });
    out.sort((a, b) => b.contactedTimes - a.contactedTimes);
    return out.slice(0, limit);
  }

  /** frozenGroupContacts: address book categories whose name contains the text. */
  searchGroups(text: string, limit: number = 10): GroupContact[] {
    this.loadCached();
    const q = foldText(text.trim().replace(/\s+/g, ' '));
    const out: GroupContact[] = [];
    if (q.length === 0) {
      return out;
    }
    this.addressBooks.forEach((b) => (b.categories ?? []).forEach((g) => {
      if (foldText(g.name ?? '').includes(q) && !out.some((x) => x.id === g.id)) {
        out.push(g);
      }
    }));
    return out.slice(0, limit);
  }

  /** frozenAddressBookContacts: address books holding a contact, whose name or organisation contains the text. */
  searchAddressBooks(text: string, limit: number = 10): AddressBook[] {
    this.loadCached();
    const q = foldText(text.trim().replace(/\s+/g, ' '));
    if (q.length === 0) {
      return [];
    }
    const used: Set<number> = new Set();
    this.byEmail.forEach((c) => c.addressBookIds.forEach((id) => used.add(id)));
    return this.addressBooks.filter((b) => used.has(b.id) &&
      (foldText(b.name ?? '').includes(q) || foldText(b.account_name ?? '').includes(q))).slice(0, limit);
  }

  /** The address book holding a group (getFrozenAddressBook(for:)). */
  addressBookOfGroup(groupId: number): AddressBook | undefined {
    this.loadCached();
    return this.addressBooks.find((b) => (b.categories ?? []).some((g) => g.id === groupId));
  }

  /** getContacts(with groupContactId:) */
  contactsInGroup(groupId: number): MailContact[] {
    this.loadCached();
    const out: MailContact[] = [];
    this.byEmail.forEach((c) => {
      if (c.groupIds.includes(groupId)) {
        out.push(c);
      }
    });
    return out;
  }

  /** getContacts(for addressBookId:) */
  contactsInAddressBook(bookId: number): MailContact[] {
    this.loadCached();
    const out: MailContact[] = [];
    this.byEmail.forEach((c) => {
      if (c.addressBookIds.includes(bookId)) {
        out.push(c);
      }
    });
    return out;
  }
}

export const contactStore: ContactStore = new ContactStore();

const DAEMON = /mailer-daemon@(?:.+.)?infomaniak\.ch/;

/** Recipient.isExternal of the iOS app. */
export function isExternal(email: string): boolean {
  const mb = mailboxStore.mailbox;
  const info = mb?.externalMailInfo;
  if (!mb || !info || !info.external_mail_flag_enabled) {
    return false;
  }
  const known = (info.domains ?? []).some((d) => email.endsWith(d));
  const alias = (mb.aliases ?? []).includes(email);
  return !known && !DAEMON.test(email) && !alias && !contactStore.isContact(email);
}

/** DisplayExternalRecipientStatus: the external recipients found (max 2). */
export function externalState(emails: string[]): string[] {
  const out: string[] = [];
  for (const e of emails) {
    if (out.length >= 2) {
      break;
    }
    if (isExternal(e)) {
      out.push(e);
    }
  }
  return out;
}

export function externalIsUnknown(): boolean {
  return mailboxStore.mailbox?.is_free === true;
}
