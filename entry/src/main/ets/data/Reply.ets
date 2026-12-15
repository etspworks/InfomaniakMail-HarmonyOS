import { Message, Recipient } from '../api/Models';
import { mailboxStore } from './MailboxStore';

export class RecipientHolder {
  to: Recipient[] = [];
  cc: Recipient[] = [];
}

/** Message.recipientsForReplyTo of the iOS app. */
export function recipientsForReplyTo(m: Message, replyAll: boolean): RecipientHolder {
  const me = (mailboxStore.mailbox?.email ?? '').toLowerCase();
  const own = (mailboxStore.mailbox?.aliases ?? []).map((a) => a.toLowerCase());
  const notMe = (r: Recipient) => r.email.toLowerCase() !== me && !own.includes(r.email.toLowerCase());
  const possible: [Recipient[], boolean][] = [
    [(m.reply_to ?? []).filter(notMe), false],
    [m.from.filter(notMe), false],
    [m.to.filter(notMe), true],
    [(m.cc ?? []).filter(notMe), true],
    [m.from, false]
  ];
  const h = new RecipientHolder();
  possible.forEach((p) => {
    if (h.to.length === 0) {
      h.to = p[0];
    } else if (replyAll && p[1]) {
      h.cc = h.cc.concat(p[0]);
    }
  });
  return h;
}

export function canReplyAll(m: Message): boolean {
  return recipientsForReplyTo(m, true).cc.length > 0;
}

const BASE_PREFIXES = ['no-reply', 'do-not-reply', 'ne-pas-repondre', 'postmaster', 'catchall', 'notification'];

function prefixes(): string[] {
  const out: string[] = [];
  BASE_PREFIXES.forEach((b) => {
    const words = b.split('-');
    if (words.length <= 1) {
      out.push(b);
    } else {
      ['', '-', '_', '.'].forEach((sep) => out.push(words.join(sep)));
    }
  });
  return out;
}

const NO_REPLY: string[] = prefixes();

export function isNoReply(email: string): boolean {
  const local = email.toLowerCase().split('@')[0];
  return NO_REPLY.some((p) => local.startsWith(p));
}

/** NoReplyAlert.verifySenders */
export function repliesToNoReply(m: Message, replyAll: boolean): boolean {
  const h = recipientsForReplyTo(m, replyAll);
  return h.cc.concat(h.to).some((r) => isNoReply(r.email));
}
