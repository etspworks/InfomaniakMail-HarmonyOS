import { fileIo as fs } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { API_HOST, MAIL_API, MAIL_HOST, MailError } from '../api/Api';
import { Attachment, Message, Recipient, Signature, SignatureResponse } from '../api/Models';
import { Fmt } from '../common/Format';
import { Res } from '../common/Res';
import { settings } from '../common/Settings';
import { sanitize } from '../views/thread/MessageBody';
import { mailboxStore } from './MailboxStore';
import { recipientsForReplyTo } from './Reply';

export const SIGNATURE_CLASS = 'editorUserSignature';
export const FORWARD_CLASS = 'forwardContentMessage';
export const REPLY_CLASS = 'ik_mail_quote';
export const EDITOR_FIRST_LINES = '<div><br></div><div><br></div>';
export const MAX_RECIPIENTS = 99;
export const MAX_ATTACHMENTS = 96;

/** What the server sends for GET draft_resource (Draft of the iOS app, snake_case). */
export interface RemoteDraft {
  uuid: string;
  identity_id?: string | number;
  in_reply_to_uid?: string;
  forwarded_uid?: string;
  in_reply_to?: string;
  references?: string;
  body?: string;
  to?: Recipient[];
  cc?: Recipient[];
  bcc?: Recipient[];
  subject?: string;
  ack_request?: boolean;
  priority?: string;
  st_uuid?: string;
  attachments?: Attachment[];
  schedule_date?: string;
  encrypted?: boolean;
  encryption_password?: string;
  mentions?: string[];
  emoji_reaction?: string;
}

export interface DraftResponse {
  uuid: string;
  attachments?: Attachment[];
  uid: string;
}

export interface SendResponse {
  etop?: string;
  cancel_resource?: string;
}

export interface ScheduleResponse {
  uuid: string;
  uid: string;
  schedule_action: string;
}

interface ForwardResult {
  attachments: Attachment[];
}

/** Request body of POST/PUT /draft (Draft.encode of the iOS app). */
class DraftRequest {
  uuid: string = '';
  identity_id: string | null = null;
  in_reply_to_uid: string | null = null;
  forwarded_uid: string | null = null;
  in_reply_to: string | null = null;
  references: string | null = null;
  mime_type: string = 'text/html';
  body: string = '';
  to?: Recipient[];
  cc?: Recipient[];
  bcc?: Recipient[];
  subject: string = '';
  ack_request: boolean = false;
  priority: string = 'normal';
  st_uuid: string | null = null;
  attachments: string[] = [];
  action: string = 'save';
  delay?: number;
  schedule_date?: string;
  encrypted: boolean = false;
  encryption_password: string = '';
  mentions?: string[];
  emoji_reaction?: string;
}

class AttachmentsToForward {
  to_forward_uids: string[] = [];
  mode: string = 'inline';
}

class RecipientBody {
  email: string;
  name: string;

  constructor(r: Recipient) {
    this.email = r.email;
    this.name = r.name ?? '';
  }
}

/** The draft being composed (Draft of the iOS app). */
@ObservedV2
export class Draft {
  remoteUUID: string = '';
  messageUid: string = '';
  identityId: string = '';
  inReplyToUid: string = '';
  forwardedUid: string = '';
  inReplyTo: string = '';
  references: string = '';
  @Trace subject: string = '';
  body: string = '';
  @Trace to: Recipient[] = [];
  @Trace cc: Recipient[] = [];
  @Trace bcc: Recipient[] = [];
  @Trace attachments: Attachment[] = [];
  ackRequest: boolean = false;
  priority: string = 'normal';
  stUuid: string = '';
  @Trace encrypted: boolean = false;
  @Trace encryptionPassword: string = '';
  /** Draft.emojiReaction (action send_reaction). */
  emojiReaction: string = '';
  /** Emails mentioned in the body (Draft.mentions). */
  mentions: string[] = [];
  scheduleDate: string = '';
  /** Signature content put in the body when the draft was created (rawSignature). */
  rawSignature: string | undefined = undefined;

  recipientsCount(): number {
    return this.to.length + this.cc.length + this.bcc.length;
  }

  recipientsAreEmpty(): boolean {
    return this.recipientsCount() === 0;
  }

  /** Attachments shown as files (inline images have a content id). */
  fileAttachments(): Attachment[] {
    return this.attachments.filter((a) => !a.content_id);
  }

  hasAttachments(): boolean {
    return this.fileAttachments().length > 0;
  }

  request(action: string): string {
    const r = new DraftRequest();
    r.uuid = this.remoteUUID;
    r.identity_id = this.identityId ? this.identityId : null;
    r.in_reply_to_uid = this.inReplyToUid ? this.inReplyToUid : null;
    r.forwarded_uid = this.forwardedUid ? this.forwardedUid : null;
    r.in_reply_to = this.inReplyTo ? this.inReplyTo : null;
    r.references = this.references ? this.references : null;
    r.body = this.body;
    if (this.to.length > 0) {
      r.to = this.to.map((x) => new RecipientBody(x) as Object as Recipient);
    }
    if (this.cc.length > 0) {
      r.cc = this.cc.map((x) => new RecipientBody(x) as Object as Recipient);
    }
    if (this.bcc.length > 0) {
      r.bcc = this.bcc.map((x) => new RecipientBody(x) as Object as Recipient);
    }
    // Server limit (DraftManager.updateSubjectIfNeeded).
    r.subject = this.subject.length > 998 ? this.subject.substring(0, 998) : this.subject;
    r.ack_request = this.ackRequest;
    r.priority = this.priority;
    r.st_uuid = this.stUuid ? this.stUuid : null;
    r.attachments = this.attachments.filter((a) => !!a.uuid).map((a) => a.uuid as string);
    r.action = action;
    if (action === 'send') {
      r.delay = settings.cancelDelay;
    }
    if (action === 'schedule' && this.scheduleDate) {
      r.schedule_date = this.scheduleDate;
    }
    r.encrypted = this.encrypted;
    r.encryption_password = this.encryptionPassword;
    if (this.mentions.length > 0) {
      r.mentions = this.mentions;
    }
    if (this.emojiReaction) {
      r.emoji_reaction = this.emojiReaction;
    }
    return JSON.stringify(r);
  }

  static fromRemote(d: RemoteDraft): Draft {
    const x = new Draft();
    x.remoteUUID = d.uuid;
    x.identityId = d.identity_id !== undefined && d.identity_id !== null ? `${d.identity_id}` : '';
    x.inReplyToUid = d.in_reply_to_uid ?? '';
    x.forwardedUid = d.forwarded_uid ?? '';
    x.inReplyTo = d.in_reply_to ?? '';
    x.references = d.references ?? '';
    x.subject = d.subject ?? '';
    x.body = d.body ?? '';
    x.to = d.to ?? [];
    x.cc = d.cc ?? [];
    x.bcc = d.bcc ?? [];
    x.attachments = d.attachments ?? [];
    x.ackRequest = d.ack_request ?? false;
    x.priority = d.priority ?? 'normal';
    x.stUuid = d.st_uuid ?? '';
    x.encrypted = d.encrypted ?? false;
    x.encryptionPassword = d.encryption_password ?? '';
    x.mentions = d.mentions ?? [];
    x.scheduleDate = d.schedule_date ?? '';
    return x;
  }

  /** Draft.replying of the iOS app. */
  static replying(m: Message, mode: string): Draft {
    const d = new Draft();
    let subject = Fmt.subject(m.subject);
    if (mode === 'forward') {
      if (!subject.startsWith('Fwd: ')) {
        subject = `Fwd: ${subject}`;
      }
    } else if (!subject.startsWith('Re: ')) {
      subject = `Re: ${subject}`;
    }
    d.subject = subject;
    if (mode !== 'forward') {
      const h = recipientsForReplyTo(m, mode === 'replyAll');
      d.to = h.to.slice();
      d.cc = h.cc.slice();
      d.inReplyToUid = m.uid;
    } else {
      d.forwardedUid = m.uid;
    }
    d.references = `${m.references ?? ''} ${m.msg_id ?? ''}`;
    d.inReplyTo = m.msg_id ?? '';
    d.encrypted = m.encrypted ?? false;
    return d;
  }

  /** Draft.mailTo of the iOS app. */
  static mailTo(url: string): Draft {
    const d = new Draft();
    const rest = url.replace(/^mailto:/i, '');
    const q = rest.indexOf('?');
    const path = q >= 0 ? rest.substring(0, q) : rest;
    const query = q >= 0 ? rest.substring(q + 1) : '';
    const params: Record<string, string> = {};
    query.split('&').forEach((p) => {
      const i = p.indexOf('=');
      if (i > 0) {
        try {
          params[p.substring(0, i).toLowerCase()] = decodeURIComponent(p.substring(i + 1).replace(/\+/g, ' '));
        } catch (e) {
          params[p.substring(0, i).toLowerCase()] = p.substring(i + 1);
        }
      }
    });
    const list = (s: string | undefined): Recipient[] => {
      if (!s) {
        return [];
      }
      let v = s;
      try {
        v = decodeURIComponent(s);
      } catch (e) {
        v = s;
      }
      return v.split(',').map((e) => e.trim()).filter((e) => e.length > 0).map((e): Recipient => {
        const r: Recipient = { email: e, name: '' };
        return r;
      });
    };
    d.to = list(path).concat(list(params['to']));
    d.cc = list(params['cc']);
    d.bcc = list(params['bcc']);
    d.subject = params['subject'] ?? '';
    d.body = (params['body'] ?? '').replace(/\r/g, '').replace(/\n/g, '<br>');
    return d;
  }
}

export function escapeHtml(s: string): string {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

function htmlDescription(r: Recipient): string {
  return r.name && r.name.length > 0 ? `${r.name} <${r.email}>` : `<${r.email}>`;
}

/** DateFormatter.localizedString(dateStyle: .medium, timeStyle: .short) */
export function localizedDate(d: Date): string {
  return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
    day: 'numeric', month: 'short', year: 'numeric'
  } as Intl.DateTimeFormatOptions)).format(d);
}

function line(text: string): string {
  return `<div>${escapeHtml(text)}</div>`;
}

/** extractHTMLFromReplyingBody: the message body with its head styles kept. */
function replyingBody(m: Message): string {
  const value = m.body?.value;
  if (!value) {
    return '';
  }
  if (m.body?.type === 'text/plain') {
    return `<pre>${escapeHtml(value)}</pre>`;
  }
  const clean = sanitize(value);
  const styles: string[] = [];
  const head = clean.match(/<head[^>]*>([\s\S]*?)<\/head>/i);
  if (head) {
    const re = /<style[\s\S]*?<\/style\s*>/gi;
    let s = re.exec(head[1]);
    while (s) {
      styles.push(s[0]);
      s = re.exec(head[1]);
    }
  }
  const body = clean.match(/<body[^>]*>([\s\S]*?)<\/body>/i);
  const inner = body ?
    body[1] :
    clean.replace(/<\/?(html|head|body)[^>]*>/gi, '').replace(/<head[\s\S]*?<\/head>/gi, '');
  return styles.join('') + inner;
}

function formattedFrom(m: Message): string {
  return m.from.length > 0 ? htmlDescription(m.from[0]) : Res.s('unknownRecipientTitle');
}

/** DraftContentManager.formatReplyingBody */
export function formatReplyingBody(m: Message, mode: string): string {
  const date = localizedDate(Fmt.parse(m.date));
  let content = '';
  if (mode === 'forward') {
    content = `<div class="${FORWARD_CLASS}">` +
      line(`---------- ${Res.s('messageForwardHeader')} ----------`) +
      line(`${Res.s('fromTitle')} ${formattedFrom(m)}`) +
      line(`${Res.s('dateTitle')} ${date}`) +
      line(`${Res.s('subjectTitle')} ${Fmt.subject(m.subject)}`) +
      (m.to.length > 0 ? line(`${Res.s('toTitle')} ${m.to.map(htmlDescription).join(', ')}`) : '') +
      ((m.cc ?? []).length > 0 ? line(`${Res.s('ccTitle')} ${m.cc.map(htmlDescription).join(', ')}`) : '') +
      line('') + line('') + replyingBody(m) + '</div>';
  } else {
    content = `<div class="${REPLY_CLASS}">` + line(Res.s('messageReplyHeader', date, formattedFrom(m))) +
      `<blockquote>${replyingBody(m)}</blockquote></div>`;
  }
  return EDITOR_FIRST_LINES + content;
}

/** Signature.appendSignature */
export function appendSignature(body: string, s: Signature): string {
  const html = `${EDITOR_FIRST_LINES}<div class="${SIGNATURE_CLASS}">${s.content}</div>`;
  return s.position === 'top' ? html + body : body + html;
}

/** Signatures of the current mailbox (refreshed when compose opens, like RefreshActor.refreshAllSignatures). */
export class SignatureStore {
  private cache: Map<string, Signature[]> = new Map();

  cached(): Signature[] {
    return this.cache.get(mailboxStore.uuid) ?? [];
  }

  async refresh(): Promise<Signature[]> {
    const mb = mailboxStore.mailbox;
    if (!mb) {
      return [];
    }
    const res = await mailboxStore.api().get<SignatureResponse>(
      `${API_HOST}/1/mail_hostings/${mb.hosting_id}/mailboxes/${mb.mailbox}/signatures`);
    const list = res.signatures ?? [];
    list.forEach((s) => {
      s.is_default_reply = res.default_reply_signature_id !== undefined && s.id === res.default_reply_signature_id;
    });
    this.cache.set(mailboxStore.uuid, list);
    return list;
  }

  static defaultSignature(list: Signature[], reply: boolean): Signature | undefined {
    const def = list.find((s) => s.is_default);
    if (reply) {
      return list.find((s) => s.is_default_reply === true) ?? def;
    }
    return def;
  }

  /** DraftContentManager.loadMostFittingSignature */
  static mostFitting(
    list: Signature[],
    identityId: string,
    replyTo: Message | undefined,
    replying: boolean
  ): Signature | undefined {
    const def = SignatureStore.defaultSignature(list, replying);
    if (identityId) {
      return list.find((s) => `${s.id}` === identityId) ?? def;
    }
    if (!replyTo || !replying) {
      return def;
    }
    const fields: Recipient[][] = [replyTo.to, replyTo.from, replyTo.cc ?? []];
    for (const field of fields) {
      const found = SignatureStore.inRecipients(field, list);
      if (found) {
        return found;
      }
    }
    return def;
  }

  private static score(s: Signature, r: Recipient): number {
    const exact = s.full_name === r.name;
    if (exact) {
      return s.is_default ? 4 : 3;
    }
    return s.is_default ? 2 : 1;
  }

  private static inRecipients(recipients: Recipient[], list: Signature[]): Signature | undefined {
    let best: Signature | undefined = undefined;
    let bestScore = 0;
    for (const r of recipients) {
      for (const s of list.filter((x) => x.sender === r.email)) {
        const sc = SignatureStore.score(s, r);
        if (sc === 4) {
          return s;
        }
        if (sc > bestScore) {
          bestScore = sc;
          best = s;
        }
      }
    }
    return best;
  }
}

export const signatureStore: SignatureStore = new SignatureStore();

/** Draft endpoints (MailApiFetcher+Extended / +Common of the iOS app). */
export class DraftApi {
  private static base(): string {
    return `${MAIL_API}/mail/${mailboxStore.uuid}/draft`;
  }

  static async load(resource: string): Promise<Draft> {
    const d = await mailboxStore.api().get<RemoteDraft>(`${MAIL_HOST}${resource}`);
    return Draft.fromRemote(d);
  }

  private static url(d: Draft): string {
    return d.remoteUUID ? `${DraftApi.base()}/${d.remoteUUID}` : DraftApi.base();
  }

  static async save(d: Draft): Promise<DraftResponse> {
    const body = d.request('save');
    const res = d.remoteUUID ? await mailboxStore.api().put<DraftResponse>(DraftApi.url(d), body) :
      await mailboxStore.api().post<DraftResponse>(DraftApi.url(d), body);
    d.remoteUUID = res.uuid;
    d.messageUid = res.uid;
    return res;
  }

  static async send(d: Draft): Promise<SendResponse> {
    const body = d.request(d.emojiReaction ? 'send_reaction' : 'send');
    return d.remoteUUID ? await mailboxStore.api().put<SendResponse>(DraftApi.url(d), body) :
      await mailboxStore.api().post<SendResponse>(DraftApi.url(d), body);
  }

  static async schedule(d: Draft): Promise<ScheduleResponse> {
    const body = d.request('schedule');
    return d.remoteUUID ? await mailboxStore.api().put<ScheduleResponse>(DraftApi.url(d), body) :
      await mailboxStore.api().post<ScheduleResponse>(DraftApi.url(d), body);
  }

  static async remove(d: Draft): Promise<void> {
    if (!d.remoteUUID) {
      return;
    }
    try {
      await mailboxStore.api().del<Object>(`${DraftApi.base()}/${d.remoteUUID}`);
    } catch (e) {
      // The API answers with an error even when the draft is deleted (iOS ignores it too).
    }
  }

  static async removeResource(resource: string): Promise<void> {
    try {
      await mailboxStore.api().del<Object>(`${MAIL_HOST}${resource}`);
    } catch (e) {
    }
  }

  static async cancelSend(resource: string): Promise<void> {
    await mailboxStore.api().put<Object>(`${MAIL_HOST}${resource}`);
  }

  static async deleteSchedule(scheduleAction: string): Promise<void> {
    await mailboxStore.api().del<Object>(`${MAIL_HOST}${scheduleAction}`);
  }

  static async changeSchedule(draftResource: string, date: string): Promise<void> {
    const body: Record<string, string> = { 'schedule_date': date };
    await mailboxStore.api().put<Object>(`${MAIL_HOST}${draftResource}/schedule`, body);
  }

  static async attachmentsToForward(m: Message): Promise<Attachment[]> {
    const b = new AttachmentsToForward();
    b.to_forward_uids = [m.uid];
    const r = await mailboxStore.api()
      .post<ForwardResult>(`${DraftApi.base()}/attachmentsToForward`, JSON.stringify(b));
    return r.attachments ?? [];
  }

  /** createAttachment: raw file body with x-ws-attachment-* headers. */
  static async upload(
    path: string,
    name: string,
    mime: string,
    disposition: string = 'attachment'
  ): Promise<Attachment> {
    const stat = fs.statSync(path);
    const buf = new ArrayBuffer(stat.size);
    const f = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      fs.readSync(f.fd, buf);
    } finally {
      fs.closeSync(f);
    }
    const headers: Record<string, string> = {
      'x-ws-attachment-filename': encodeURIComponent(name),
      'x-ws-attachment-mime-type': mime,
      'x-ws-attachment-disposition': disposition,
      'Content-Type': 'application/octet-stream'
    };
    const res = await mailboxStore.api()
      .full<Attachment>(`${DraftApi.base()}/attachment`, http.RequestMethod.POST, buf, headers);
    if (!res.data) {
      throw new MailError('unknownError');
    }
    return res.data as Attachment;
  }
}
