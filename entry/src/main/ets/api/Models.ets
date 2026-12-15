/** JSON shapes of the Infomaniak Mail API (snake_case like the server sends them). */

export interface UserProfile {
  id: number;
  user_id?: number;
  display_name: string;
  first_name?: string;
  last_name?: string;
  email: string;
  login?: string;
  avatar?: string;
  phones?: UserPhone[];
  is_staff?: boolean;
}

export interface UserPhone {
  phone: string;
}

export interface Quotas {
  size: number;
  size_checked_at?: number;
}

export interface MailboxPermissions {
  can_manage_filters?: boolean;
  can_change_password?: boolean;
  can_manage_signatures?: boolean;
  can_manage_aliases?: boolean;
  can_manage_security?: boolean;
  can_manage_rules?: boolean;
  can_manage_redirections?: boolean;
  can_manage_auto_reply?: boolean;
  can_access_logs?: boolean;
  can_restore_emails?: boolean;
  can_send_emails?: boolean;
}

export interface ExternalMailInfo {
  external_mail_flag_enabled?: boolean;
  domains?: string[];
  email_count?: number;
}

export interface SenderDetails {
  email: string;
}

export interface SendersRestrictions {
  authorized_senders?: SenderDetails[];
  blocked_senders?: SenderDetails[];
}

export interface Mailbox {
  uuid: string;
  email: string;
  email_idn: string;
  mailbox: string;
  access_id: number | string;
  mailbox_id: number;
  hosting_id: number;
  is_primary: boolean;
  is_locked: boolean;
  is_spam_filter?: boolean;
  use_external_mail_gateway?: boolean;
  is_limited: boolean;
  is_free: boolean;
  is_part_of_ksuite?: boolean;
  is_ksuite_essential?: boolean;
  is_part_of_starter_pack?: boolean;
  daily_limit?: number;
  owner_or_admin?: boolean;
  max_storage?: number;
  unseen_messages?: number;
  aliases?: string[];
  // local
  userId?: number;
  quotas?: Quotas;
  permissions?: MailboxPermissions;
  externalMailInfo?: ExternalMailInfo;
  sendersRestrictions?: SendersRestrictions;
}

export interface Folder {
  id: string;
  path: string;
  name: string;
  role?: string;
  unread_count?: number;
  is_favorite: boolean;
  separator: string;
  children?: Folder[];
}

export interface Recipient {
  email: string;
  name: string;
  has_external_provider?: boolean;
  is_infomaniak_hosted?: boolean;
  /** Recipient.isAddedByMe (local only, never sent) */
  is_added_by_me?: boolean;
}

export interface Bimi {
  svg_content: string;
  is_certified: boolean;
}

export interface Attachment {
  uuid?: string;
  part_id?: string | number;
  mime_type: string;
  encoding?: string;
  size: number;
  name: string;
  disposition: string;
  content_id?: string;
  resource?: string;
  drive_url?: string;
  // local
  localPath?: string;
}

export interface SubBody {
  body: Body;
  name?: string;
  type?: string;
  date?: string;
  subject?: string;
  from?: Recipient[];
  to?: Recipient[];
  part_id?: string;
}

export interface Body {
  value?: string;
  type?: string;
  sub_body?: SubBody[];
}

export interface ReactionAuthor {
  recipient?: Recipient;
  bimi?: Bimi;
}

export interface MessageReaction {
  reaction: string;
  authors: ReactionAuthor[];
  has_user_reacted: boolean;
}

export interface CalendarEventResponse {
  user_stored_event?: Object;
  attachment_event?: Object;
}

export interface Message {
  uid: string;
  msg_id?: string;
  subject?: string;
  priority?: string;
  internal_date: string;
  date: string;
  size: number;
  from: Recipient[];
  to: Recipient[];
  cc: Recipient[];
  bcc: Recipient[];
  reply_to: Recipient[];
  body?: Body;
  attachments?: Attachment[];
  dkim_status?: string;
  attachments_resources?: string;
  resource: string;
  download_resource: string;
  draft_resource?: string;
  st_uuid?: string;
  folder_id: string;
  references?: string;
  in_reply_to?: string;
  preview: string;
  answered: boolean;
  is_draft: boolean;
  has_attachments: boolean;
  seen: boolean;
  scheduled?: boolean;
  is_scheduled_draft?: boolean;
  schedule_date?: string;
  forwarded: boolean;
  flagged: boolean;
  has_unsubscribe_link?: boolean;
  bimi?: Bimi;
  snooze_state?: string;
  snooze_uuid?: string;
  snooze_end_date?: string;
  encrypted?: boolean;
  encryption_password?: string;
  crypt_password_validity?: string;
  emoji_reaction?: string;
  emoji_reaction_not_allowed_reason?: string;
  acknowledge?: string;
  mentions?: string[];
  headers?: Record<string, string>;
  emoji_reactions?: MessageReaction[];
  // local
  fullyDownloaded?: boolean;
  localSafeDisplay?: boolean;
  isDuplicate?: boolean;
}

export interface Thread {
  uid: string;
  /** Local (Thread.searchFolderName): the folder of a one-message search result, shown as a tag. */
  search_folder_name?: string;
  messages: Message[];
  unseen_messages: number;
  from: Recipient[];
  to: Recipient[];
  subject?: string;
  internal_date?: string;
  date: string;
  has_attachments: boolean;
  has_drafts: boolean;
  flagged: boolean;
  answered: boolean;
  forwarded: boolean;
  bimi?: Bimi;
  snooze_state?: string;
  snooze_uuid?: string;
  snooze_end_date?: string;
  // local
  folderId?: string;
  /** Copies of messages already in messages (see dedupeThread). */
  duplicates?: Message[];
}

export interface ThreadResult {
  threads?: Thread[];
  total_messages_count: number;
  messages_count: number;
  current_offset: number;
  thread_mode: string;
  folder_unseen_messages: number;
  resource_previous?: string;
  resource_next?: string;
}

export interface UndoResponse {
  undo_resource: string;
}

export interface Signature {
  id: number;
  name: string;
  reply_to: string;
  reply_to_idn: string;
  reply_to_id: number;
  full_name: string;
  sender: string;
  sender_idn: string;
  sender_id: number;
  content: string;
  position: string;
  is_default: boolean;
  is_default_reply?: boolean;
}

export interface SignatureResponse {
  signatures: Signature[];
  default_signature_id?: number;
  default_reply_signature_id?: number;
}

export interface Backup {
  date: string;
}

export interface BackupsList {
  backups: string[];
}

export interface FeatureFlag {
  name?: string;
}

export interface ContactEmail {
  email: string;
}

export interface InfomaniakContact {
  id: number | string;
  name?: string;
  firstname?: string;
  lastname?: string;
  emails?: string[] | ContactEmail[];
  avatar?: string;
  addressbook_id?: number;
  /** Group (category) ids. */
  categories?: number[];
  other?: boolean;
  contacted_times?: Record<string, number>;
}

/** GroupContact: an address book category. */
export interface GroupContact {
  id: number;
  name: string;
}

export interface AddressBook {
  id: number;
  uuid?: string;
  name: string;
  is_default?: boolean;
  organization_id?: number;
  account_name?: string;
  is_shared?: boolean;
  default?: boolean;
  categories?: GroupContact[];
  is_dynamic_organisation_member_directory?: boolean;
}

export interface AddressBookResult {
  addressbooks: AddressBook[];
}
