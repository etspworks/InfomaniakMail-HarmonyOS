import { Bimi, Message, Recipient } from '../api/Models';
import { MailError } from '../api/Api';
import { Res } from '../common/Res';
import { appState } from '../state/AppState';
import { mainState } from '../state/MainState';
import { Draft, DraftApi, formatReplyingBody, SignatureStore, signatureStore } from './Draft';
import { mailboxStore } from './MailboxStore';

/** UIReactionAuthor */
export class ReactionAuthorUI {
  recipient: Recipient;
  bimi: Bimi | undefined;

  constructor(recipient: Recipient, bimi?: Bimi) {
    this.recipient = recipient;
    this.bimi = bimi;
  }
}

/** UIReaction */
export class UIReaction {
  emoji: string = '';
  authors: ReactionAuthorUI[] = [];
  hasUserReacted: boolean = false;
}

/** String.parseMessageIds */
export function parseMessageIds(s: string | undefined): string[] {
  const str = (s ?? '').trim().replace(/^</, '').replace(/>$/, '');
  if (!str) {
    return [];
  }
  return str.replace(/>\s*<|>?\s+<?/g, '><').split('><');
}

function bareId(s: string): string {
  return s.trim().replace(/^</, '').replace(/>$/, '');
}

function isMine(r: Recipient): boolean {
  const mb = mailboxStore.mailbox;
  const e = r.email.toLowerCase();
  return e === (mb?.email ?? '').toLowerCase() || (mb?.aliases ?? []).some((a) => a.toLowerCase() === e);
}

/** Thread.applyReactionIfPossible over the messages: reactions per target uid, and the applied reaction uids. */
export class ThreadReactions {
  byUid: Record<string, UIReaction[]> = {};
  applied: string[] = [];
  /** Unseen reaction messages per target uid (Message.hasUnseenReactions). */
  unseen: Record<string, boolean> = {};
}

export function computeReactions(messages: Message[]): ThreadReactions {
  const out = new ThreadReactions();
  const byId: Map<string, Message> = new Map();
  messages.forEach((m) => {
    if (m.msg_id) {
      byId.set(bareId(m.msg_id), m);
    }
  });
  messages.forEach((m) => {
    if (!m.emoji_reaction) {
      return;
    }
    let applied = false;
    parseMessageIds(m.in_reply_to).forEach((id) => {
      const target = byId.get(bareId(id));
      if (!target) {
        return;
      }
      const list = out.byUid[target.uid] ?? [];
      let r = list.find((x) => x.emoji === m.emoji_reaction);
      if (!r) {
        r = new UIReaction();
        r.emoji = m.emoji_reaction as string;
        list.push(r);
      }
      m.from.forEach((f) => {
        (r as UIReaction).authors.push(new ReactionAuthorUI(f, m.bimi));
        if (isMine(f)) {
          (r as UIReaction).hasUserReacted = true;
        }
      });
      out.byUid[target.uid] = list;
      if (!m.seen) {
        out.unseen[target.uid] = true;
      }
      applied = true;
    });
    if (applied) {
      out.applied.push(m.uid);
    }
  });
  return out;
}

/** MessageReactionsView.createReactingDraft + DraftManager.sendDraft: a reply-all draft with the reaction. */
export async function sendReaction(m: Message, emoji: string): Promise<boolean> {
  try {
    const d = Draft.replying(m, 'replyAll');
    d.emojiReaction = emoji;
    d.body = `<div>__REACTION_PLACEMENT__<br></div>${formatReplyingBody(m, 'replyAll')}`;
    const sig = SignatureStore.mostFitting(signatureStore.cached(), '', m, true);
    if (sig) {
      d.identityId = `${sig.id}`;
    }
    await DraftApi.send(d);
    appState.showSnack(Res.s('snackbarReactionSent', emoji));
    setTimeout(() => mainState.refreshToken++, 1500);
    return true;
  } catch (e) {
    appState.showSnack(e instanceof MailError ? (e as MailError).localized() : Res.s('errorUnknown'));
    return false;
  }
}
