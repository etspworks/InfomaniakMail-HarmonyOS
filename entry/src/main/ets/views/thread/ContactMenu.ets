import { pasteboard } from '@kit.BasicServicesKit';
import { Recipient } from '../../api/Models';
import { MAIL_API, MailError } from '../../api/Api';
import { Res } from '../../common/Res';
import { contactStore } from '../../data/ContactStore';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { ActionRunner, ComposeIntent } from './ActionRunner';

/** ContactActionView.writeEmail: compose to that recipient. */
export function writeEmailTo(r: Recipient): void {
  const c = new ComposeIntent();
  c.mode = 'mailto';
  c.url = `mailto:${r.email}`;
  c.writeTo = r;
  ActionRunner.openCompose(c);
}

/** ContactManager.addContact: new contact in the default address book (NewContact). */
export async function addToContacts(r: Recipient): Promise<void> {
  try {
    const book = contactStore.addressBooks.find((b) => b.is_default === true) ?? contactStore.addressBooks[0];
    if (!book) {
      throw new Error('addressBookNotFound');
    }
    const parts = (r.name ?? '').split(' ');
    const first = parts.length > 0 ? parts[0] : '';
    const last = parts.length > 1 ? parts.slice(1).join(' ') : '';
    const body: Record<string, Object> = {
      'firstname': first,
      'lastname': last,
      'emails': [{ 'value': r.email, 'type': 'HOME' } as Record<string, string>],
      'addressbookId': book.id
    };
    await mailboxStore.api().post<number>(`${MAIL_API}/pim/contact`, body);
    appState.showSnack(Res.s('snackbarContactSaved'));
    contactStore.refresh();
  } catch (e) {
    appState.showSnack(e instanceof MailError ? (e as MailError).localized() : Res.s('errorUnknown'));
  }
}

export function copyEmail(email: string): void {
  pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, email)).catch(() => {
  });
}
