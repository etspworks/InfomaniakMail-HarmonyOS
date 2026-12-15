import { ScheduleRequest } from '../../state/ScheduleRequest';
import { isoLocal } from '../schedule/SchedulePanel';
import { upgradePanelFor } from '../upsale/UpSalePanel';
import { isMailboxOverQuota } from '../main/QuotasAlertView';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { fileIo as fs, fileUri, picker } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { KeyboardAvoidMode, window } from '@kit.ArkUI';
import { MailError } from '../../api/Api';
import { AddressBook, Attachment, GroupContact, Message, Recipient, Signature } from '../../api/Models';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { contactStore, externalIsUnknown, externalState, isExternal, MailContact } from '../../data/ContactStore';
import {
  appendSignature, Draft, DraftApi, formatReplyingBody, MAX_ATTACHMENTS, MAX_RECIPIENTS, signatureStore, SignatureStore
} from '../../data/Draft';
import { mailboxStore } from '../../data/MailboxStore';
import { ATTACHMENTS_REMINDER } from '../../data/ReminderRegex';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { Prefs } from '../../common/Prefs';
import { ReviewManager } from '../../common/ReviewManager';
import { AttachmentCard } from '../components/AttachmentCard';
import { PreviewRequest } from '../attachment/AttachmentPreview';
import { AvatarInfo, AvatarView, IconAvatar } from '../components/Avatar';
import { Dialogs, LinkDialogParams, showLinkDialog } from '../components/Dialogs';
import { EuriaOrb } from '../components/EuriaOrb';
import { SheetCard } from '../components/Sheet';
import { TopBarButton } from '../main/ThreadListView';
import { ComposeIntent } from '../thread/ActionRunner';
import {
  autoEncryptDisabledRecipients, canAutoEncrypt, EncryptionRequest, EncryptionStateView, shouldPresentEncryptAd,
  updateRecipientsAutoEncrypt
} from '../encryption/Encryption';
import { AIModel } from '../../data/AIModel';
import { AIInsertHandler, AIPromptView, AIPropositionRequest, EuriaDiscoveryIllustration } from '../ai/AIWriter';
import { DiscoveryView } from '../components/DiscoveryView';
import { localPack } from '../upsale/UpSalePanel';
import { EasterEgg } from '../../common/EasterEgg';
import { DraftInfo, EditorHandle, HtmlEditor, TextAttributes } from './RichEditor';

const REMINDER: RegExp = new RegExp(ATTACHMENTS_REMINDER.join('|'), 'i');
const EMAIL: RegExp = /^[^\s@<>()\[\],;:"]+@[^\s@<>()\[\],;:"]+\.[^\s@<>()\[\],;:"]{2,}$/;

/** Constants.maxAttachmentsSize */
const MAX_ATTACHMENTS_SIZE = 26214400;

/** An attachment being uploaded or already on the draft (UIAttachment + AttachmentTask of the iOS app). */
@ObservedV2
class UploadItem {
  @Trace name: string = '';
  @Trace size: number = 0;
  @Trace mime: string = '';
  @Trace uploading: boolean = false;
  @Trace error: string = '';
  attachment: Attachment | undefined = undefined;
  key: string = '';
  /** The imported copy (previewed on tap). */
  path: string = '';
}

class HighlightPart {
  text: string = '';
  match: boolean = false;
}

/** Splits text around the first case and accent insensitive match of query (RecipientCell highlight). */
function highlightParts(text: string, query: string): HighlightPart[] {
  const fold = (x: string): string => x.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  const q = fold(query);
  const i = q.length > 0 && fold(text).length === text.length ? fold(text).indexOf(q) : -1;
  const part = (t: string, m: boolean): HighlightPart => {
    const p = new HighlightPart();
    p.text = t;
    p.match = m;
    return p;
  };
  if (i < 0) {
    return [part(text, false)];
  }
  return [part(text.substring(0, i), false), part(text.substring(i, i + q.length), true),
  part(text.substring(i + q.length), false)].filter((p) => p.text.length > 0);
}

/** One autocompletion row: a contact or the "add unknown recipient" proposal. */
class Suggestion {
  /** 'contact' (MergedContact), 'group' (GroupContact), 'book' (AddressBook) or the unknown recipient proposal. */
  kind: string = 'contact';
  id: number = 0;
  email: string = '';
  name: string = '';
  title: string = '';
  subtitle: string = '';
  unknown: boolean = false;
  added: boolean = false;
}

/** AutocompletionCell title / subtitle of an address book. */
function bookTitles(b: AddressBook): string[] {
  const other = Res.s('otherOrganisation');
  const org = b.is_dynamic_organisation_member_directory ? (b.account_name ?? other) : b.name;
  return [Res.s('addressBookTitle', org), Res.s('organizationName', b.account_name ?? other)];
}

/** AutocompletionCell subtitle of a group: the address book holding it. */
function groupSubtitle(g: GroupContact): string {
  const b = contactStore.addressBookOfGroup(g.id);
  if (!b) {
    return '';
  }
  if (b.name) {
    return Res.s('addressBookTitle', b.name);
  }
  return b.account_name ? Res.s('addressBookTitle', b.account_name) : '';
}

const MIME: Record<string, string> = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'heic': 'image/heic',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'pdf': 'application/pdf',
  'txt': 'text/plain',
  'html': 'text/html',
  'csv': 'text/csv',
  'zip': 'application/zip',
  'json': 'application/json',
  'mp3': 'audio/mpeg',
  'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'ics': 'text/calendar',
  'vcf': 'text/vcard'
};

function mimeOf(name: string): string {
  const dot = name.lastIndexOf('.');
  return dot >= 0 ?
    (MIME[name.substring(dot + 1).toLowerCase()] ?? 'application/octet-stream') :
    'application/octet-stream';
}

function signatureLabel(s: Signature): string {
  return `${s.full_name} <${s.sender_idn}> (${s.name})`;
}

/** ComposeMessageView of the iOS app. */
@ComponentV2
export struct ComposeView {
  @Param intent: ComposeIntent = new ComposeIntent();
  @Local draft: Draft = new Draft();
  @Local loading: boolean = true;
  @Local initialHtml: string = '';
  @Local signatures: Signature[] = [];
  @Local signature: Signature | undefined = undefined;
  @Local showCcBcc: boolean = false;
  @Local focused: string = '';
  @Local acType: string = '';
  @Local acText: string = '';
  @Local suggestions: Suggestion[] = [];
  @Local editorFocused: boolean = false;
  @Local mentionQuery: string = '';
  @Local mentionSuggestions: Recipient[] = [];
  private mentionTimer: number = -1;
  @Local formatting: boolean = false;
  @Local uploads: UploadItem[] = [];
  @Local headerHeight: number = 0;
  @Local viewport: number = 600;
  @Local closing: boolean = false;
  @Local keyboard: number = 0;
  @Local hideExternal: boolean = false;
  private readyAt: number = 0;
  private win: window.Window | undefined = undefined;
  @Local aiModel: AIModel = new AIModel(new Draft(), false, undefined);
  /** EncryptionButton state */
  @Local encryptLoading: boolean = false;
  @Local encryptStateOpen: boolean = false;
  private justActivatedEncryption: boolean = false;
  private canShowIncompleteUserSnackbar: boolean = true;
  private encryptTaskKey: string = '';
  private onKeyboard: (h: number) => void = (h: number) => this.keyboard = h;
  @Local attributes: TextAttributes = new TextAttributes();
  private editor: EditorHandle = new EditorHandle();
  private scroller: Scroller = new Scroller();
  private replyMessage: Message | undefined = undefined;
  private initialQuote: string | null = null;
  private isNewDraft: boolean = true;
  private acTimer: number = -1;
  private previousAvoidMode: KeyboardAvoidMode | undefined = undefined;

  aboutToAppear(): void {
    try {
      const ui = this.getUIContext();
      this.previousAvoidMode = ui.getKeyboardAvoidMode();
      ui.setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch (e) {
    }
    if (appState.ctx) {
      window.getLastWindow(appState.ctx).then((w) => {
        this.win = w;
        w.on('keyboardHeightChange', this.onKeyboard);
      }).catch(() => {
      });
    }
    this.prepare();
  }

  aboutToDisappear(): void {
    // ComposeMessageView.onDisappear: AskForReviewView when the review manager says so.
    if (ReviewManager.shouldRequestReview()) {
      Dialogs.review(() => ReviewManager.requestReview(appState.ctx), () => ReviewManager.dislike());
    }
    try {
      this.win?.off('keyboardHeightChange', this.onKeyboard);
    } catch (e) {
    }
    try {
      if (this.previousAvoidMode !== undefined) {
        this.getUIContext().setKeyboardAvoidMode(this.previousAvoidMode);
      }
    } catch (e) {
    }
  }

  /** ComposeMessageIntentView + DraftContentManager.prepareCompleteDraft */
  async prepare(): Promise<void> {
    const mode = this.intent.mode;
    let signatures = signatureStore.cached();
    try {
      signatures = await signatureStore.refresh();
    } catch (e) {
      hilog.warn(0x0000, 'Compose', 'signatures %{public}s', JSON.stringify(e));
    }
    this.signatures = signatures;
    let body = '';
    let addSignature = true;
    let draft = new Draft();
    try {
      if ((mode === 'reply' || mode === 'replyAll' || mode === 'forward') && this.intent.message) {
        let m = this.intent.message;
        if (!m.fullyDownloaded || !m.body) {
          m = await mailboxStore.fetchMessage(m);
        }
        this.replyMessage = m;
        draft = Draft.replying(m, mode);
        body = formatReplyingBody(m, mode);
        if (mode === 'forward') {
          draft.attachments = await DraftApi.attachmentsToForward(m);
        }
      } else if (mode === 'edit' && this.intent.message?.draft_resource) {
        draft = await DraftApi.load(this.intent.message.draft_resource);
        body = draft.body;
        addSignature = false;
        this.isNewDraft = false;
      } else if (mode === 'edit' && this.intent.draftResource) {
        draft = await DraftApi.load(this.intent.draftResource);
        body = draft.body;
        addSignature = false;
        this.isNewDraft = false;
      } else if (this.intent.url) {
        draft = Draft.mailTo(this.intent.url);
        body = draft.body;
        if (this.intent.writeTo) {
          draft.to = [this.intent.writeTo];
        }
      }
    } catch (e) {
      appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
      mainState.stack.pop();
      return;
    }
    // AttachmentsManagerWorker.processHTMLAttachments: the shared html goes before the body, a usable title
    // becomes the subject.
    if (this.intent.sharedHtml.length > 0) {
      body = this.intent.sharedHtml + body;
    }
    if (this.intent.sharedTitle.length > 0 && draft.subject.length === 0) {
      draft.subject = this.intent.sharedTitle;
    }
    if (this.isNewDraft) {
      draft.ackRequest = settings.acknowledgement;
    }
    const replying = mode === 'reply' || mode === 'replyAll';
    const sig = SignatureStore.mostFitting(signatures, draft.identityId, this.replyMessage, replying);
    if (sig && !draft.identityId) {
      draft.identityId = `${sig.id}`;
      if (addSignature) {
        draft.rawSignature = sig.content;
        body = appendSignature(body, sig);
      }
    }
    this.signature = sig;
    this.uploads = draft.fileAttachments().map((a) => {
      const u = new UploadItem();
      u.name = a.name;
      u.size = a.size;
      u.mime = a.mime_type;
      u.attachment = a;
      u.key = a.uuid ?? a.name;
      return u;
    });
    this.showCcBcc = draft.cc.length > 0 || draft.bcc.length > 0;
    this.draft = draft;
    const model = new AIModel(draft, mode === 'reply' || mode === 'replyAll', this.replyMessage);
    model.signatures = signatures;
    this.aiModel = model;
    this.initialHtml = body;
    this.loading = false;
    this.readyAt = Date.now();
    // ComposeMessageWrapperView: the shared files become attachments.
    this.importShared();
    // Reply with Euria (AIWriterReplyPanel): the reply opens on the prompt.
    if (this.intent.euria) {
      setTimeout(() => this.aiModel.isShowingPrompt = true, 500);
      return;
    }
    // ComposeMessageView.onAppear: the Euria discovery replaces the initial focus.
    if (mailboxStore.isAvailable('ai-mail-composer') && Prefs.bool('shouldPresentAIFeature', true)) {
      setTimeout(() => this.aiModel.isShowingDiscovery = true, 500);
      return;
    }
    setTimeout(() => {
      // ComposeMessageView.onAppear: the editor for a reply, the To field otherwise.
      if (this.intent.mode !== 'reply' && this.intent.mode !== 'replyAll') {
        this.getUIContext().getFocusController().requestFocus('compose_to');
      } else {
        this.editor.focus();
      }
    }, 400);
    setTimeout(async () => {
      const info = await this.editor.info(this.draft.rawSignature);
      this.initialQuote = info?.quoteText ?? null;
    }, 1200);
  }

  // MARK: - Recipients

  private list(type: string): Recipient[] {
    return type === 'cc' ? this.draft.cc : type === 'bcc' ? this.draft.bcc : this.draft.to;
  }

  private setList(type: string, l: Recipient[]): void {
    if (type === 'cc') {
      this.draft.cc = l;
    } else if (type === 'bcc') {
      this.draft.bcc = l;
    } else {
      this.draft.to = l;
    }
  }

  private updateSuggestions(type: string, text: string): void {
    this.acText = text;
    this.acType = text.trim().length > 0 ? type : '';
    if (this.acTimer >= 0) {
      clearTimeout(this.acTimer);
    }
    this.acTimer = setTimeout(() => {
      this.acTimer = -1;
      const search = text.trim();
      if (!search) {
        this.suggestions = [];
        return;
      }
      // ContactManager.searchAllAutocompletable: contacts + groups + address books, the first 10.
      const added = this.list(type).map((r) => r.email.toLowerCase());
      const res: Suggestion[] = [];
      contactStore.search(search, 10).forEach((c: MailContact) => {
        const s = new Suggestion();
        s.email = c.email;
        s.name = c.name;
        s.title = c.name;
        s.subtitle = c.email;
        s.added = added.includes(c.email.toLowerCase());
        res.push(s);
      });
      const groups = contactStore.searchGroups(search, 10);
      groups.forEach((g) => {
        const s = new Suggestion();
        s.kind = 'group';
        s.id = g.id;
        s.name = g.name;
        s.title = Res.s('groupContactsTitle', g.name);
        s.subtitle = groupSubtitle(g);
        res.push(s);
      });
      contactStore.searchAddressBooks(search, 10).forEach((b) => {
        const s = new Suggestion();
        s.kind = 'book';
        s.id = b.id;
        s.name = b.name;
        const t = bookTitles(b);
        s.title = t[0];
        s.subtitle = t[1];
        res.push(s);
      });
      res.splice(10);
      // AutocompletionView.shouldAddUserProposal: always, unless the only new group is named exactly like the text.
      const realGroups = groups.filter((g) => !added.includes(g.name));
      const proposal = !(realGroups.length === 1 && realGroups[0].name === text);
      if (proposal) {
        const s = new Suggestion();
        s.kind = 'unknown';
        s.email = text;
        s.name = text;
        s.unknown = true;
        res.push(s);
      }
      this.suggestions = res;
    }, 150);
  }

  /** ComposeMessageCellRecipients.addNewRecipient */
  private addRecipient(type: string, email: string, name: string): void {
    if (this.draft.recipientsCount() > MAX_RECIPIENTS) {
      appState.showSnack(Res.s('errorTooManyRecipients'));
      return;
    }
    const clean = email.trim();
    if (!EMAIL.test(clean)) {
      appState.showSnack(Res.s('addUnknownRecipientInvalidEmail'));
    } else if (this.list(type).some((r) => r.email === clean)) {
      appState.showSnack(Res.s('addUnknownRecipientAlreadyUsed'));
    } else {
      const r: Recipient = { email: clean, name: name === clean ? '' : name, is_added_by_me: true };
      this.setList(type, this.list(type).concat([r]));
    }
    this.acText = '';
    this.acType = '';
    this.suggestions = [];
  }

  /** ComposeMessageCellRecipients.addNewRecipient for a suggestion: a group or an address book adds its contacts. */
  private addSuggestion(type: string, s: Suggestion): void {
    if (s.kind !== 'group' && s.kind !== 'book') {
      this.addRecipient(type, s.email, s.name);
      return;
    }
    const contacts = s.kind === 'group' ? contactStore.contactsInGroup(s.id) : contactStore.contactsInAddressBook(s.id);
    const valid = contacts.filter((c) => EMAIL.test(c.email));
    const list = this.list(type);
    const fresh = valid.filter((c) => !list.some((r) => r.email === c.email));
    if (valid.length === 0) {
      appState.showSnack(Res.s('addUnknownRecipientInvalidEmail'));
    } else if (fresh.length === 0) {
      appState.showSnack(Res.s('addUnknownRecipientAlreadyUsed'));
    } else {
      const capacity = 100 - list.length;
      if (fresh.length > capacity) {
        appState.showSnack(Res.s('errorTooManyRecipients'));
      }
      const added: Recipient[] = fresh.slice(0, Math.max(capacity, 0)).map((c) =>
        ({ email: c.email, name: c.name === c.email ? '' : c.name } as Recipient));
      this.setList(type, list.concat(added));
    }
    this.acText = '';
    this.acType = '';
    this.suggestions = [];
  }

  private removeRecipient(type: string, r: Recipient): void {
    this.setList(type, this.list(type).filter((x) => x !== r));
  }

  private submitField(type: string): void {
    const text = this.acText.trim();
    if (!text) {
      return;
    }
    // Pasted lists ("a@b.c, d@e.f") are split like handlePaste.
    const parts = text.split(/[,; ]+/).filter((p) => p.length > 0);
    if (parts.length > 1) {
      parts.forEach((p) => {
        const c = contactStore.search(p, 1);
        this.addRecipient(type, c.length > 0 ? c[0].email : p, c.length > 0 ? c[0].name : p);
      });
      return;
    }
    const best = this.suggestions.length > 0 ? this.suggestions[0] : undefined;
    if (best) {
      this.addSuggestion(type, best);
    } else {
      this.addRecipient(type, text, text);
    }
  }

  // MARK: - Signature

  private selectSignature(s: Signature | undefined): void {
    this.signature = s;
    this.draft.identityId = s ? `${s.id}` : '';
    this.draft.rawSignature = s?.content;
    this.editor.setSignature(s ? s.content : null);
  }

  // MARK: - Attachments

  private async pickPhotos(): Promise<void> {
    const left = MAX_ATTACHMENTS - this.uploads.length;
    if (left <= 0) {
      return;
    }
    try {
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE;
      opts.maxSelectNumber = Math.min(left, 20);
      const res = await new photoAccessHelper.PhotoViewPicker().select(opts);
      res.photoUris.forEach((u) => this.importUri(u));
    } catch (e) {
      hilog.warn(0x0000, 'Compose', 'photo picker %{public}s', JSON.stringify(e));
    }
  }

  private async pickFiles(): Promise<void> {
    const left = MAX_ATTACHMENTS - this.uploads.length;
    if (left <= 0) {
      return;
    }
    try {
      const opts = new picker.DocumentSelectOptions();
      opts.maxSelectNumber = Math.min(left, 20);
      const uris = await new picker.DocumentViewPicker(appState.ctx as Context).select(opts);
      uris.forEach((u) => this.importUri(u));
    } catch (e) {
      hilog.warn(0x0000, 'Compose', 'document picker %{public}s', JSON.stringify(e));
    }
  }

  private async takePhoto(): Promise<void> {
    if (!appState.ctx) {
      return;
    }
    try {
      // Like UIImagePickerController: the photo goes to the app's cache, not to the gallery.
      const path = `${appState.ctx.cacheDir}/IMG_${Date.now()}.jpg`;
      fs.closeSync(fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE));
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK,
        saveUri: fileUri.getUriFromPath(path)
      };
      const res = await cameraPicker.pick(appState.ctx, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (res.resultCode === 0 && res.resultUri) {
        this.importUri(res.resultUri);
      }
    } catch (e) {
      hilog.warn(0x0000, 'Compose', 'camera %{public}s', JSON.stringify(e));
    }
  }

  /**
   * ComposeMessageWrapperView: the shared files become attachments (at most the free attachment slots); from the
   * share extension the first imported file's title (its name without the extension) fills an empty subject
   * (AttachmentsManagerWorker.attachmentsTitles).
   */
  private async importShared(): Promise<void> {
    const uris = this.intent.attachments.slice(0, Math.max(0, MAX_ATTACHMENTS - this.draft.attachments.length));
    if (uris.length === 0) {
      return;
    }
    const titles = await Promise.all(uris.map((u) => this.importUri(u)));
    const title = titles.find((t) => t.length > 0);
    if (title && this.draft.subject.length === 0) {
      this.draft.subject = title;
    }
  }

  /** AttachmentsManager.importAttachments: copy to the cache then upload; gives the title ('' on failure). */
  private async importUri(uri: string): Promise<string> {
    const ctx = appState.ctx;
    if (!ctx) {
      return '';
    }
    let name = uri.substring(uri.lastIndexOf('/') + 1);
    try {
      name = decodeURIComponent(name);
    } catch (e) {
    }
    const item = new UploadItem();
    item.name = name;
    item.mime = mimeOf(name);
    item.uploading = true;
    item.key = `${Date.now()}_${Math.random()}`;
    this.uploads = this.uploads.concat([item]);
    try {
      const dest = `${ctx.cacheDir}/upload_${item.key.replace('.', '')}_${name}`;
      const src = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      try {
        fs.copyFileSync(src.fd, dest);
      } finally {
        fs.closeSync(src);
      }
      item.size = fs.statSync(dest).size;
      item.path = dest;
      // AttachmentsManagerWorker.importAttachment: the attachments together stay under 25 MB.
      const total = this.uploads.reduce((n: number, u: UploadItem) => n + u.size, 0);
      if (total >= MAX_ATTACHMENTS_SIZE) {
        this.uploads = this.uploads.filter((x) => x !== item);
        fs.unlinkSync(dest);
        Dialogs.message(Res.s('attachmentFileLimitReached'), Res.s('buttonClose'));
        return '';
      }
      const a = await DraftApi.upload(dest, name, item.mime);
      item.attachment = a;
      item.uploading = false;
      if (this.uploads.includes(item)) {
        this.draft.attachments = this.draft.attachments.concat([a]);
      }
      const dot = name.lastIndexOf('.');
      return dot > 0 ? name.substring(0, dot) : name;
    } catch (e) {
      item.uploading = false;
      item.error = (e instanceof MailError) ? e.localized() : Res.s('errorUnknown');
      hilog.warn(0x0000, 'Compose', 'upload %{public}s', JSON.stringify(e));
      return '';
    }
  }

  /** AttachmentUploadCell tap: preview the file. */
  private previewUpload(u: UploadItem): void {
    if (u.uploading || u.error) {
      return;
    }
    if (u.path && fs.accessSync(u.path)) {
      mainState.push('attachment', PreviewRequest.local(u.name, u.mime, u.path));
    } else if (u.attachment) {
      mainState.push('attachment', PreviewRequest.remote(`draft_${this.draft.remoteUUID || 'new'}`, u.attachment));
    }
  }

  private removeUpload(u: UploadItem): void {
    this.uploads = this.uploads.filter((x) => x !== u);
    if (u.attachment) {
      this.draft.attachments = this.draft.attachments.filter((a) => a !== u.attachment);
    }
  }

  private allUploaded(): boolean {
    return !this.uploads.some((u) => u.uploading);
  }

  // MARK: - Close, save, send

  /** isSendButtonDisabled: also waits for every recipient to be encryptable (or a password). */
  private sendDisabled(): boolean {
    const encryptionReady = this.draft.encrypted && this.draft.encryptionPassword.length === 0 ?
      [...this.draft.to, ...this.draft.cc, ...this.draft.bcc].every((r) => canAutoEncrypt(r)) : true;
    return this.scheduleDisabled() || !encryptionReady;
  }

  /** isScheduleSendButtonDisabled */
  private scheduleDisabled(): boolean {
    const canSend = mailboxStore.mailbox?.permissions?.can_send_emails !== false;
    return this.loading || !canSend || this.draft.recipientsAreEmpty() || !this.allUploaded();
  }

  /** DraftContentDiffHelper.containsUserEdition + draft.hasAttachments */
  private shouldSave(info: DraftInfo): boolean {
    if (!this.isNewDraft || this.draft.hasAttachments()) {
      return true;
    }
    if (info.userText.length > 0) {
      return true;
    }
    if (this.draft.rawSignature !== undefined &&
      (!info.hasSignature || (info.savedSignatureText ?? '') !== info.signatureText)) {
      return true;
    }
    return !!this.draft.inReplyToUid && this.initialQuote !== null && info.quoteText !== null &&
      info.quoteText !== this.initialQuote;
  }

  async close(): Promise<void> {
    if (this.closing) {
      return;
    }
    if (!this.allUploaded()) {
      Dialogs.confirm('', Res.s('errorCancelAttachmentsUploadInProgress'), Res.s('buttonClose'), () => {
        this.uploads = this.uploads.filter((u) => !u.uploading);
        this.close();
      }, false);
      return;
    }
    if (this.loading) {
      mainState.stack.pop();
      return;
    }
    this.closing = true;
    const info = await this.editor.info(this.draft.rawSignature);
    mainState.stack.pop();
    if (!info) {
      return;
    }
    this.draft.body = info.html;
    if (!this.shouldSave(info)) {
      return;
    }
    const draft = this.draft;
    const initial = this.isNewDraft && !draft.remoteUUID;
    try {
      await DraftApi.save(draft);
      if (initial) {
        appState.showSnack(Res.s('snackbarDraftSaved'), Res.s('actionDelete'), async () => {
          await DraftApi.remove(draft);
          appState.showSnack(Res.s('snackbarDraftDeleted'));
          mainState.refreshToken++;
        });
      }
      mainState.refreshToken++;
    } catch (e) {
      appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
    }
  }

  /** ComposeMessageView.trySendingMessage */
  async trySend(skipSubject: boolean, skipAttachments: boolean): Promise<void> {
    if (this.sendDisabled()) {
      return;
    }
    if (!skipSubject && this.draft.subject.length === 0) {
      Dialogs.confirm(
        Res.s('emailWithoutSubjectTitle'),
        Res.s('emailWithoutSubjectDescription'),
        Res.s('buttonContinue'),
        () => this.trySend(true, skipAttachments),
        false
      );
      return;
    }
    const info = await this.editor.info(this.draft.rawSignature);
    if (!info) {
      return;
    }
    if (!skipAttachments && this.draft.attachments.length === 0 && REMINDER.test(info.userText)) {
      Dialogs.confirm(
        Res.s('attachmentsReminderTitle'),
        Res.s('attachmentsReminderDescription'),
        Res.s('buttonContinue'),
        () => this.trySend(true, true),
        false
      );
      return;
    }
    if (isMailboxOverQuota()) {
      // handleMailboxFull: the draft is kept to be saved, compose stays open.
      const kind = upgradePanelFor();
      appState.showSnack(Res.s('myKSuiteSpaceFullAlert'), Res.s('buttonUpgrade'), () => {
        if (kind !== '') {
          mainState.showUpgrade(kind);
        }
      });
      return;
    }
    this.draft.body = info.html;
    this.closing = true;
    mainState.stack.pop();
    ComposeView.send(this.draft);
    mainState.easterEgg = EasterEgg.determine();
  }

  /** didScheduleDraft: the draft is saved with the schedule action and the composer closes. */
  async didScheduleDraft(d: Date): Promise<void> {
    const info = await this.editor.info(this.draft.rawSignature);
    if (!info) {
      return;
    }
    this.draft.body = info.html;
    this.draft.scheduleDate = isoLocal(d);
    this.closing = true;
    mainState.stack.pop();
    ComposeView.schedule(this.draft, d);
  }

  /** DraftManager.sendOrSchedule (schedule) + showScheduledSnackBar */
  static async schedule(draft: Draft, date: Date): Promise<void> {
    appState.showSnack(Res.s('snackbarScheduling'));
    try {
      const res = await DraftApi.schedule(draft);
      const formatted = new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
        day: 'numeric', month: 'short', year: 'numeric'
      } as Intl.DateTimeFormatOptions)).format(date);
      appState.showSnack(Res.s('snackbarScheduleSaved', formatted), Res.s('buttonCancel'), async () => {
        try {
          await DraftApi.deleteSchedule(res.schedule_action);
          mainState.refreshToken++;
          mailboxStore.refreshCountedFolders();
          appState.showSnack(Res.s('snackbarSaveInDraft'), Res.s('draftFolder'), () => {
            const drafts = mailboxStore.folderWithRole('DRAFT');
            if (drafts) {
              mainState.stack.clear(false);
              mainState.folderId = drafts.id;
            }
          });
        } catch (e) {
          appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
        }
      });
      mainState.refreshToken++;
      mailboxStore.refreshCountedFolders();
    } catch (e) {
      appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
    }
  }

  /** DraftManager.sendOrSchedule (send) */
  static async send(draft: Draft): Promise<void> {
    appState.showSnack(Res.s('snackbarEmailSending'));
    try {
      const res = await DraftApi.send(draft);
      const delay = Math.max(0, settings.cancelDelay - 2);
      if (res.cancel_resource && delay > 0) {
        const resource = res.cancel_resource;
        appState.showSnack(Res.s('snackbarEmailSent'), Res.s('buttonCancel'), async () => {
          try {
            await DraftApi.cancelSend(resource);
            appState.showSnack(Res.s('snackbarSendCancelled'));
            mainState.refreshToken++;
          } catch (e) {
            appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
          }
        }, delay * 1000);
      } else {
        appState.showSnack(Res.s('snackbarEmailSent'));
      }
      mainState.refreshToken++;
      setTimeout(() => mainState.refreshToken++, (settings.cancelDelay + 2) * 1000);
    } catch (e) {
      appState.showSnack((e instanceof MailError) ? e.localized() : Res.s('errorUnknown'));
      if (e instanceof MailError && e.code === 'send_limit_exceeded') {
        try {
          await DraftApi.save(draft);
        } catch (e2) {
        }
      }
    }
  }

  private onCaret(y: number, h: number): void {
    // The initial focus reports a caret before the content is laid out: keep the header visible like iOS.
    if (Date.now() - this.readyAt < 2000) {
      return;
    }
    const top = this.headerHeight + y;
    const offset = this.scroller.currentOffset().yOffset;
    if (top + h + 24 > offset + this.viewport) {
      this.scroller.scrollTo({ xOffset: 0, yOffset: top + h + 48 - this.viewport, animation: true });
    } else if (top < offset) {
      this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, top - 24), animation: true });
    }
  }

  private formatLink(): void {
    if (this.attributes.hasLink) {
      this.editor.unlink();
      return;
    }
    const p = new LinkDialogParams();
    const sel = this.editor.selection.trim();
    if (sel) {
      if (/^((http|https):\/\/)?([wW]{3}\.)?.+\.[A-Za-z]{2,3}(\.)?(\/.*)?$/.test(sel) && !/\s/.test(sel)) {
        p.url = sel;
      } else {
        p.text = sel;
      }
    }
    this.editor.saveSelection();
    p.onDone = (url: string, text: string) => this.editor.addLink(url, text);
    showLinkDialog(p);
  }

  // MARK: - UI

  @Builder
  topBar() {
    Row({ space: Pad.mini }) {
      TopBarButton({ icon: $r('app.media.close'), dim: 18, label: Res.s('buttonClose'), action: () => this.close() })
      Blank()
      if (mailboxStore.isAvailable('schedule-send-draft')) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.clock_paperplane'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.clock_paperplane'), this.scheduleDisabled() ?
              $r('app.color.textTertiaryColor') : $r('app.color.textPrimaryColor')))
        }
        .width(44)
        .height(44)
        .backgroundColor($r('app.color.backgroundColor'))
        .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
        .enabled(!this.scheduleDisabled())
        .accessibilityText(Res.s('scheduleSendingTitle'))
        .onClick(() => {
          if (this.draft.encrypted) {
            appState.showSnack(Res.s('encryptedMessageSnackbarScheduledUnavailable'));
          } else {
            // scheduleFloatingPanel(type: .scheduledDraft)
            const r = new ScheduleRequest();
            r.type = 'scheduledDraft';
            r.initialDate = this.draft.scheduleDate ? Fmt.parse(this.draft.scheduleDate) : undefined;
            r.onDate = (d: Date) => this.didScheduleDraft(d);
            mainState.showSchedule(r);
          }
        })
      }
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.send'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.send'), Color.White))
      }
      .width(44)
      .height(44)
      .backgroundColor(this.sendDisabled() ? $r('app.color.textTertiaryColor') : settings.primary())
      .enabled(!this.sendDisabled())
      .accessibilityText(Res.s('send'))
      .onClick(() => this.trySend(false, false))
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
  }

  @Builder
  signatureMenu() {
    Menu() {
      MenuItem(() => {
        this.signatureItem(
          Res.s('selectSignatureNone'),
          mailboxStore.mailbox?.email_idn ?? '',
          this.signature === undefined
        )
      })
        .onClick(() => this.selectSignature(undefined))
      ForEach(this.signatures, (s: Signature) => {
        MenuItem(() => {
          this.signatureItem(`${s.full_name} (${s.name})`, s.sender_idn, this.signature?.id === s.id)
        })
          .onClick(() => this.selectSignature(s))
      }, (s: Signature) => `${s.id}`)
    }
  }

  /** A menu Button of iOS: checkmark, title, address below. */
  @Builder
  signatureItem(title: string, subtitle: string, checked: boolean) {
    Row({ space: Pad.small }) {
      Image($r('app.media.check'))
        .width(16)
        .height(16)
        .visibility(checked ? Visibility.Visible : Visibility.Hidden)
        .attributeModifier(iconTint($r('app.media.check'), $r('app.color.textPrimaryColor')))
      Column({ space: 2 }) {
        Text(title)
          .attributeModifier(TS.body)
        Text(subtitle)
          .attributeModifier(TS.labelSecondary)
          .wordBreak(WordBreak.BREAK_ALL)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
    .constraintSize({ minWidth: 220, maxWidth: 280 })
  }

  @Builder
  fromRow() {
    Column() {
      Row({ space: Pad.mini }) {
        Text(Res.s('fromTitle'))
          .attributeModifier(TS.bodySecondary)
        Text(
          this.signature ? (this.signatures.length > 0 ? signatureLabel(this.signature) : this.signature.sender_idn) :
            (mailboxStore.mailbox?.email_idn ?? '')
        )
          .attributeModifier(TS.body)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .wordBreak(WordBreak.BREAK_ALL)
          .layoutWeight(1)
        if (this.signatures.length > 0) {
          Image($r('app.media.chevron_up'))
            .width(16)
            .height(16)
            .rotate({ angle: 180 })
            .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
        }
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.medium })
      .bindMenu(this.signatureMenu)
      .enabled(this.signatures.length > 0)
      .accessibilityText(Res.s('contentDescriptionButtonSelectSignature'))
      Divider()
        .color($r('app.color.elementsColor'))
        .margin({ left: Pad.medium, right: Pad.medium })
    }
  }

  @Builder
  chipMenu(type: string, r: Recipient) {
    Menu() {
      MenuItem(() => {
        this.chipHeader(r)
      })
      MenuItemGroup() {
        MenuItem({ startIcon: $r('app.media.duplicate'), content: Res.s('contactActionCopyEmailAddress') })
          .onClick(() => {
            const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, r.email);
            pasteboard.getSystemPasteboard().setData(data).catch(() => {
            });
          })
        MenuItem({ startIcon: $r('app.media.bin'), content: Res.s('actionDelete') })
          .contentFontColor($r('app.color.redColor'))
          .onClick(() => this.removeRecipient(type, r))
      }
    }
  }

  /** RecipientHeaderCell */
  @Builder
  chipHeader(r: Recipient) {
    Row({ space: Pad.medium }) {
      AvatarView({ info: AvatarInfo.forRecipient(r), dim: 24 })
      Column() {
        Text(r.name && r.name !== r.email ? r.name : r.email)
          .attributeModifier(TS.bodyMedium)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .wordBreak(WordBreak.BREAK_ALL)
        if (r.name && r.name !== r.email) {
          Text(r.email)
            .attributeModifier(TS.bodySmallSecondary)
            .maxLines(2)
            .wordBreak(WordBreak.BREAK_ALL)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
    .constraintSize({ minWidth: 220, maxWidth: 280 })
  }

  /** RecipientChipLabelView: the encrypted or the plain chip. */
  @Builder
  chip(type: string, r: Recipient) {
    if (this.draft.encrypted) {
      this.encryptedChip(type, r)
    } else {
      this.plainChip(type, r)
    }
  }

  /** RecipientChipLabelView with type .encrypted(passwordSecured:) */
  @Builder
  encryptedChip(type: string, r: Recipient) {
    Row({ space: 4 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        if (canAutoEncrypt(r) || this.draft.encryptionPassword.length > 0) {
          Image($r('app.media.lock_square_fill'))
            .width(16)
            .height(16)
            .attributeModifier(iconTint($r('app.media.lock_square_fill'), $r('app.color.iconSovereignBlueColor')))
        } else {
          Image($r('app.media.unlock_square_fill'))
            .width(16)
            .height(16)
            .attributeModifier(iconTint($r('app.media.unlock_square_fill'), $r('app.color.textSecondaryColor')))
          Circle()
            .width(8)
            .height(8)
            .fill($r('app.color.orangeColor'))
            .offset({ x: 2 })
        }
      }
      .width(16)
      .height(16)
      Text(r.name ? r.name : r.email)
        .fontSize(16)
        .fontColor($r('app.color.textSovereignBlueColor'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 240 })
    }
    .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
    .backgroundColor($r('app.color.backgroundSovereignBlueColor'))
    .borderRadius(16)
    .margin({ right: Pad.mini, top: 3, bottom: 3 })
    .bindMenu(this.chipMenu(type, r))
  }

  @Builder
  plainChip(type: string, r: Recipient) {
    Text(r.name ? r.name : r.email)
      .fontSize(16)
      .fontColor(this.chipExternal(r) ? $r('app.color.textPrimaryColor') : settings.primary())
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .constraintSize({ maxWidth: 260 })
      .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
      .backgroundColor(this.chipExternal(r) ? $r('app.color.textFieldColor') : settings.secondary())
      .border({ width: this.chipExternal(r) ? 1 : 0, color: $r('app.color.yellowColor'), radius: 16 })
      .margin({ right: Pad.mini, top: 3, bottom: 3 })
      .bindMenu(this.chipMenu(type, r))
  }

  @Builder
  recipientRow(type: string, title: string) {
    Column() {
      Row() {
        Text(title)
          .attributeModifier(TS.bodySecondary)
          .margin({ right: Pad.mini })
          .height(40)
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          if (this.focused === type || this.list(type).length <= 1) {
            ForEach(this.list(type), (r: Recipient) => {
              this.chip(type, r)
            }, (r: Recipient) => `${r.email}_${r.is_infomaniak_hosted}_${r.has_external_provider}`)
          } else {
            this.chip(type, this.list(type)[0])
            Text(`+${this.list(type).length - 1}`)
              .fontSize(16)
              .fontColor(settings.primary())
              .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
              .backgroundColor(settings.secondary())
              .borderRadius(16)
              .margin({ top: 3, bottom: 3 })
          }
          TextInput({ text: this.acType === type ? this.acText : '' })
            .id(`compose_${type}`)
            .type(InputType.Email)
            .enterKeyType(EnterKeyType.Next)
            .fontSize(16)
            .backgroundColor(Color.Transparent)
            .padding(0)
            .height(40)
            .borderRadius(0)
            .flexGrow(1)
            .constraintSize({ minWidth: 60 })
            .accessibilityText(title)
            .onChange((v: string) => this.updateSuggestions(type, v))
            .onSubmit((key: EnterKeyType, ev: SubmitEvent) => {
              this.submitField(type);
              ev.keepEditableState();
            })
            .onFocus(() => this.focused = type)
            .onBlur(() => {
              if (this.focused === type) {
                this.focused = '';
              }
            })
        }
        .layoutWeight(1)
        if (type === 'to' && this.acType === '' && this.draft.cc.length === 0 && this.draft.bcc.length === 0) {
          Image($r('app.media.chevron_up'))
            .width(32)
            .height(32)
            .rotate({ angle: this.showCcBcc ? 0 : 180 })
            .attributeModifier(iconTint($r('app.media.chevron_up'), $r('app.color.textSecondaryColor')))
            .padding(Pad.mini)
            .margin({ top: 4 })
            .accessibilityText(Res.s('ccTitle'))
            .onClick(() => this.showCcBcc = !this.showCcBcc)
        }
        if (this.acType === type && this.acText.length > 0) {
          Image($r('app.media.remove'))
            .width(48)
            .height(48)
            .padding(Pad.medium)
            .attributeModifier(iconTint($r('app.media.remove'), $r('app.color.textTertiaryColor')))
            .margin({ top: -4, right: -Pad.medium })
            .accessibilityText(Res.s('actionDelete'))
            .onClick(() => this.updateSuggestions(type, ''))
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
      .onClick(() => this.getUIContext().getFocusController().requestFocus(`compose_${type}`))
      Divider()
        .color($r('app.color.elementsColor'))
        .margin({ left: Pad.medium, right: Pad.medium })
      if (this.acType === type) {
        this.autocompletion(type)
      }
    }
  }

  /** ComposeMessageView .task(id: mentionQuery): 3 contacts after 200 ms. */
  private onMentionQuery(q: string): void {
    this.mentionQuery = q;
    if (this.mentionTimer >= 0) {
      clearTimeout(this.mentionTimer);
    }
    this.mentionTimer = setTimeout(() => {
      this.mentionTimer = -1;
      if (!this.mentionQuery) {
        this.mentionSuggestions = [];
        return;
      }
      this.mentionSuggestions = contactStore.search(this.mentionQuery, 3)
        .map((c: MailContact) => ({ email: c.email, name: c.name } as Recipient));
    }, 200);
  }

  /** ComposeMessageView.addMention */
  private addMention(r: Recipient): void {
    if (!this.draft.mentions.includes(r.email)) {
      this.draft.mentions = this.draft.mentions.concat([r.email]);
    }
    if (!this.draft.to.some((x) => x.email.toLowerCase() === r.email.toLowerCase())) {
      this.draft.to = this.draft.to.concat([r]);
    }
    this.editor.insertMention(r.email, r.name ?? r.email, this.mentionQuery);
    this.mentionQuery = '';
    this.mentionSuggestions = [];
  }

  /** The matched part of a suggestion in the accent colour (RecipientCell highlight). */
  @Builder
  highlighted(text: string, style: TS, query: string) {
    Text() {
      ForEach(highlightParts(text, query), (p: HighlightPart) => {
        Span(p.text)
          .fontColor(p.match ? settings.primary() : undefined)
      }, (p: HighlightPart, i: number) => `${i}_${p.text}_${p.match}`)
    }
    .attributeModifier(style)
    .maxLines(1)
    .textOverflow({ overflow: TextOverflow.Ellipsis })
  }

  /** ComposeMessageContactList: the suggestions above the editor toolbar, then the unknown email. */
  @Builder
  mentionList() {
    Column() {
      ForEach(this.mentionSuggestions, (r: Recipient) => {
        Row({ space: Pad.medium }) {
          AvatarView({ info: AvatarInfo.forRecipient(r), dim: 40 })
          Column() {
            if (r.name && r.name !== r.email) {
              this.highlighted(r.name, TS.bodyMedium, this.mentionQuery)
            }
            this.highlighted(
              r.email,
              r.name && r.name !== r.email ? TS.bodySecondary : TS.bodyMedium,
              this.mentionQuery
            )
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
        .onClick(() => this.addMention(r))
      }, (r: Recipient) => r.email)
      if (EMAIL.test(this.mentionQuery) &&
        !this.mentionSuggestions.some((r) => r.email.toLowerCase() === this.mentionQuery.toLowerCase())) {
        Row({ space: Pad.medium }) {
          IconAvatar({ icon: $r('app.media.user') })
          Column() {
            Text(Res.s('addUnknownRecipientTitle'))
              .attributeModifier(TS.bodyMedium)
            Text(this.mentionQuery)
              .attributeModifier(TS.bodySecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
        .onClick(() => this.addMention({ email: this.mentionQuery, name: this.mentionQuery } as Recipient))
      }
    }
    .width('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }

  @Builder
  autocompletion(type: string) {
    Column() {
      ForEach(this.suggestions, (s: Suggestion, i: number) => {
        Column() {
          Row({ space: Pad.mini }) {
            if (s.unknown) {
              IconAvatar({ icon: $r('app.media.user') }) // UnknownRecipientCell
              Column() {
                Text(Res.s('addUnknownRecipientTitle'))
                  .attributeModifier(TS.bodyMedium)
                Text(s.email)
                  .attributeModifier(TS.bodySecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            } else {
              if (s.kind === 'group') {
                IconAvatar({ icon: $r('app.media.teams_user') })
              } else if (s.kind === 'book') {
                IconAvatar({ icon: $r('app.media.book_user') })
              } else {
                AvatarView({ info: AvatarInfo.forRecipient({ email: s.email, name: s.name } as Recipient), dim: 40 })
              }
              // RecipientCell: the title (or the subtitle alone), the typed text in the accent colour.
              Column() {
                if (!s.title || s.title === s.subtitle) {
                  this.highlighted(s.subtitle, TS.bodyMedium, this.acText)
                } else {
                  this.highlighted(s.title, TS.bodyMedium, this.acText)
                  if (s.subtitle) {
                    this.highlighted(s.subtitle, TS.bodySecondary, this.acText)
                  }
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              if (s.added) {
                Image($r('app.media.checkmark_circle_fill'))
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint($r('app.media.checkmark_circle_fill'), $r('app.color.textTertiaryColor')))
              }
            }
          }
          .width('100%')
          .padding({ top: Pad.micro, bottom: Pad.micro })
          .opacity(s.added && !s.unknown ? 0.5 : 1)
          .enabled(!s.added || s.unknown)
          .onClick(() => this.addSuggestion(type, s))
          if (i < this.suggestions.length - 1) {
            Divider()
              .color($r('app.color.elementsColor'))
              .margin({ top: Pad.mini })
          }
        }
        .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini })
      }, (s: Suggestion) => `${s.kind}_${s.id}_${s.email}_${s.added}`)
    }
    .width('100%')
  }

  @Builder
  subjectRow() {
    Column() {
      Row({ space: Pad.mini }) {
        Text(Res.s('subjectTitle'))
          .attributeModifier(TS.bodySecondary)
          .height(40)
        TextArea({ text: this.draft.subject })
          .id('compose_subject')
          .fontSize(16)
          .backgroundColor(Color.Transparent)
          .padding({ top: 9, bottom: 9, left: 0, right: 0 })
          .constraintSize({ minHeight: 40 })
          .enterKeyType(EnterKeyType.Next)
          .borderRadius(0)
          .layoutWeight(1)
          .accessibilityText(Res.s('subjectTitle'))
          .onChange((v: string) => this.draft.subject = v.replace(/\n/g, ''))
          .onSubmit(() => this.editor.focus())
          .onFocus(() => this.focused = 'subject')
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
      Divider()
        .color($r('app.color.elementsColor'))
        .margin({ left: Pad.medium, right: Pad.medium })
    }
  }

  @Builder
  removeButton(u: UploadItem) {
    Image($r('app.media.close'))
      .width(24)
      .height(24)
      .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textSecondaryColor')))
      .padding(Pad.micro)
      .onClick(() => this.removeUpload(u))
  }

  @Builder
  attachmentsHeader() {
    if (this.uploads.length > 0) {
      Scroll() {
        Row({ space: Pad.mini }) {
          ForEach(this.uploads, (u: UploadItem) => {
            AttachmentCard({
              title: u.name,
              subtitle: u.error ? u.error : Fmt.fileSize(u.size),
              subtitleError: u.error.length > 0,
              mime: u.mime,
              progress: u.uploading ? 0 : 1,
              accessoryWidth: 24,
              accessory: () => {
                this.removeButton(u)
              }
            })
              .onClick(() => this.previewUpload(u))
          }, (u: UploadItem) => u.key)
        }
        .padding({ left: Pad.medium, right: Pad.medium })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .align(Alignment.Start)
      .width('100%')
      .padding({ top: Pad.medium })
    }
  }

  private isActive(key: string): boolean {
    const a = this.attributes;
    switch (key) {
      case 'bold':
        return a.hasBold;
      case 'italic':
        return a.hasItalic;
      case 'underline':
        return a.hasUnderline;
      case 'strike':
        return a.hasStrikeThrough;
      case 'list':
        return a.hasUnorderedList;
      case 'link':
        return a.hasLink;
      default:
        return false;
    }
  }

  @Builder
  toolbarButton(icon: Resource, label: string, key: string, action: () => void, tint?: ResourceColor) {
    Stack() {
      // The tint modifier isn't re-applied on change: one image per state.
      if (this.isActive(key)) {
        Image(icon)
          .width(24)
          .height(24)
          .attributeModifier(iconTint(icon, $r('app.color.backgroundColor')))
      } else {
        Image(icon)
          .width(24)
          .height(24)
          .attributeModifier(iconTint(icon, tint ?? $r('app.color.textSecondaryColor')))
      }
    }
    .width(40)
    .height(40)
    .opacity(key === 'editText' && !this.editorFocused ? 0.25 : 1)
    .backgroundColor(this.isActive(key) ? (tint ?? $r('app.color.textSecondaryColor')) : Color.Transparent)
    .borderRadius(6)
    .margin({ top: Pad.micro, bottom: Pad.micro })
    .accessibilityText(label)
    .accessibilityGroup(true)
    .onClick(action)
  }

  @Builder
  attachmentMenu() {
    // iOS opens this menu upward from the bottom toolbar and puts the first item (Camera) next to the
    // button, so the items read Browse files / Gallery / Camera from top to bottom.
    Menu() {
      MenuItem({ startIcon: $r('app.media.attachment'), content: Res.s('core_buttonUploadFromFiles') })
        .onClick(() => this.pickFiles())
      MenuItem({ startIcon: $r('app.media.picture'), content: Res.s('core_buttonUploadFromGallery') })
        .onClick(() => this.pickPhotos())
      MenuItem({ startIcon: $r('app.media.photo'), content: Res.s('core_buttonUploadFromCamera') })
        .onClick(() => this.takePhoto())
    }
  }

  // MARK: - Euria (AI writer)

  /** MobileMainToolbarView.performToolbarAction(.ai) */
  private didTapAI(): void {
    const pack = localPack();
    if (pack === 'kSuiteFree' || pack === 'starterPack') {
      mainState.showUpgrade('kSuitePro');
    } else if (pack === 'myKSuiteFree') {
      mainState.showUpgrade('myKSuite');
    } else {
      this.aiModel.isShowingPrompt = true;
    }
  }

  /** AIPromptView.onDisappear: a started generation opens the proposition. */
  private onPromptDismissed(): void {
    this.aiModel.isShowingPrompt = false;
    if (this.aiModel.isLoading) {
      this.aiModel.isShowingProposition = true;
      const handler = new AIInsertHandler();
      handler.bodyHasUserEdition = async () => {
        const info = await this.editor.info(this.draft.rawSignature);
        return (info?.userText ?? '').trim().length > 0;
      };
      handler.replaceContent = (subject: string | undefined, body: string) => {
        if (subject !== undefined) {
          this.draft.subject = subject;
        }
        this.editor.replaceContent(body);
      };
      mainState.push('aiProposition', new AIPropositionRequest(this.aiModel, handler));
    }
  }

  @Builder
  aiPromptSheet() {
    AIPromptView({
      model: this.aiModel,
      bottomInset: this.getUIContext().px2vp(this.keyboard),
      onDismiss: () => this.aiModel.isShowingPrompt = false
    })
  }

  @Builder
  euriaIllustration() {
    EuriaDiscoveryIllustration()
  }

  @Builder
  aiDiscoverySheet() {
    DiscoveryView({
      hasIllustration: true,
      illustration: () => {
        this.euriaIllustration()
      },
      title: Res.s('aiDiscoveryTitle'),
      description: Res.s('aiDiscoveryDescription'),
      primaryLabel: Res.s('buttonTry'),
      onPrimary: () => {
        this.aiModel.isShowingDiscovery = false;
        setTimeout(() => this.aiModel.isShowingPrompt = true, 400);
      },
      onLater: () => this.aiModel.isShowingDiscovery = false
    })
  }

  // MARK: - Encryption (EncryptionButton)

  private encryptCount(): number {
    if (!this.draft.encrypted || this.draft.encryptionPassword.length > 0) {
      return 0;
    }
    return autoEncryptDisabledRecipients(this.draft).length;
  }

  private didTapEncrypt(): void {
    if (!this.draft.encrypted) {
      if (shouldPresentEncryptAd()) {
        mainState.push('encryptionAd', new EncryptionRequest(this.draft, () => this.enableEncryption()));
      } else {
        this.enableEncryption();
      }
    } else {
      this.encryptStateOpen = true;
    }
  }

  private enableEncryption(): void {
    this.justActivatedEncryption = true;
    this.draft.encrypted = true;
  }

  private disableEncryption(): void {
    this.draft.encrypted = false;
    this.draft.encryptionPassword = '';
    appState.showSnack(Res.s('encryptedMessageSnackbarEncryptionDisabled'));
    this.canShowIncompleteUserSnackbar = true;
  }

  private openPasswordView(): void {
    mainState.push('encryptionPassword', new EncryptionRequest(this.draft, () => {
    }));
  }

  /** .task(id: "\(draft.encrypted)-\(draft.allRecipients.count)") */
  @Monitor('draft.encrypted', 'draft.to', 'draft.cc', 'draft.bcc')
  onEncryptionInputs(): void {
    const count = this.draft.to.length + this.draft.cc.length + this.draft.bcc.length;
    const key = `${this.draft.encrypted}-${count}`;
    if (key === this.encryptTaskKey) {
      return;
    }
    this.encryptTaskKey = key;
    if (!this.draft.encrypted) {
      return;
    }
    this.loadRecipientsAutoEncrypt().then((n) => this.showEncryptionSnackbarIfNeeded(n));
  }

  private async loadRecipientsAutoEncrypt(): Promise<number> {
    if (this.draft.to.length + this.draft.cc.length + this.draft.bcc.length === 0) {
      return 0;
    }
    this.encryptLoading = true;
    let n = 0;
    try {
      n = await updateRecipientsAutoEncrypt(this.draft);
    } catch (e) {
      n = 0;
    }
    this.encryptLoading = false;
    return n;
  }

  private showEncryptionSnackbarIfNeeded(count: number): void {
    const protect = () => this.openPasswordView();
    if (count === 1 && this.canShowIncompleteUserSnackbar) {
      appState.showSnack(Res.p('encryptedMessageIncompleteUser', count, count),
        Res.s('encryptedMessageSnackbarProtectAction'), protect);
      this.canShowIncompleteUserSnackbar = false;
    } else if (this.justActivatedEncryption) {
      if (count > 0) {
        appState.showSnack(Res.p('encryptedMessageIncompleteUser', count, count),
          Res.s('encryptedMessageSnackbarProtectAction'), protect);
      } else {
        appState.showSnack(Res.s('encryptedMessageSnackbarEncryptionActivated'));
      }
    }
    this.justActivatedEncryption = false;
  }

  @Builder
  encryptionButton() {
    Stack({ alignContent: Alignment.TopEnd }) {
      if (this.draft.encrypted) {
        Image($r('app.media.lock_square'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.lock_square'), $r('app.color.sovereignBlueColor')))
      } else {
        Image($r('app.media.unlock_square'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.unlock_square'), $r('app.color.textSecondaryColor')))
      }
      if (this.encryptCount() > 0 || this.encryptLoading) {
        Stack() {
          if (this.encryptCount() > 0) {
            Text(this.encryptCount() > 9 ? '9+' : `${this.encryptCount()}`)
              .fontSize(8)
              .fontColor($r('app.color.backgroundTertiaryColor'))
          } else {
            Circle()
              .width(2)
              .height(2)
              .fill(Color.White)
          }
        }
        .width(16)
        .height(16)
        .borderRadius(8)
        .backgroundColor($r('app.color.orangeColor'))
        .offset({ x: 8, y: 0 })
      }
    }
    .width(24)
    .height(24)
    .margin({ left: Pad.mini, right: Pad.mini, top: Pad.micro + 8, bottom: Pad.micro + 8 })
    .accessibilityText(Res.s('encryptedStatePanelTitle'))
    .accessibilityGroup(true)
    .onClick(() => this.didTapEncrypt())
    .bindSheet(this.encryptStateOpen, this.encryptionStatePanel(), {
      detents: [SheetSize.FIT_CONTENT],
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.backgroundSecondaryColor'),
      onDisappear: () => this.encryptStateOpen = false
    })
  }

  @Builder
  encryptionStatePanel() {
    EncryptionStateView({
      password: this.draft.encryptionPassword,
      autoEncryptDisableCount: autoEncryptDisabledRecipients(this.draft).length,
      onPassword: () => {
        this.encryptStateOpen = false;
        setTimeout(() => this.openPasswordView(), 300);
      },
      onDisable: () => {
        this.disableEncryption();
        this.encryptStateOpen = false;
      }
    })
  }

  @Builder
  mainToolbar() {
    Row({ space: Pad.mini }) {
      this.toolbarButton($r('app.media.text_modes'), Res.s('buttonEditText'), 'editText', () => {
        if (this.editorFocused) {
          this.formatting = true;
        }
      })
      Image($r('app.media.attachment'))
        .width(40)
        .height(40)
        .attributeModifier(iconTint($r('app.media.attachment'), $r('app.color.textSecondaryColor')))
        .padding(Pad.mini)
        .margin({ top: Pad.micro, bottom: Pad.micro })
        .accessibilityText(Res.s('attachmentActionTitle'))
        .bindMenu(this.attachmentMenu)
      if (mailboxStore.isAvailable('ai-mail-composer')) {
        Column() {
          EuriaOrb({ dim: 24 })
        }
        .padding(Pad.mini)
        .margin({ top: Pad.micro, bottom: Pad.micro })
        .accessibilityText(Res.s('aiDiscoveryTitle'))
        .onClick(() => this.didTapAI())
        .bindSheet(this.aiModel.isShowingPrompt, this.aiPromptSheet(), {
          // The page itself resizes for the keyboard (KeyboardAvoidMode.RESIZE), which leaves a sheet's own
          // avoidance short: grow the sheet by the keyboard and pad its content instead.
          height: 232 + this.getUIContext().px2vp(this.keyboard),
          keyboardAvoidMode: SheetKeyboardAvoidMode.NONE,
          showClose: false,
          dragBar: true,
          backgroundColor: $r('app.color.backgroundSecondaryColor'),
          onDisappear: () => this.onPromptDismissed()
        })
      }
      Blank()
      if (mailboxStore.isAvailable('mail-compose-encrypted')) {
        this.encryptionButton()
      }
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium })
    .bindSheet(this.aiModel.isShowingDiscovery, this.aiDiscoverySheet(), {
      detents: [SheetSize.FIT_CONTENT],
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.backgroundColor'),
      onDisappear: () => {
        this.aiModel.isShowingDiscovery = false;
        Prefs.set('shouldPresentAIFeature', false);
      }
    })
  }

  @Builder
  formattingToolbar() {
    Row({ space: Pad.mini }) {
      Image($r('app.media.close'))
        .width(24)
        .height(24)
        .attributeModifier(iconTint($r('app.media.close'), $r('app.color.backgroundColor')))
        .padding(Pad.mini)
        .backgroundColor($r('app.color.textSecondaryColor'))
        .borderRadius(12)
        .margin({ left: Pad.mini, right: Pad.mini, top: Pad.small, bottom: Pad.small })
        .accessibilityText(Res.s('buttonClose'))
        .onClick(() => this.formatting = false)
      Scroll() {
        Row({ space: Pad.large }) {
          Row({ space: 2 }) {
            this.toolbarButton($r('app.media.bold'), Res.s('buttonBold'), 'bold', () => this.editor.bold())
            this.toolbarButton($r('app.media.italic'), Res.s('buttonItalic'), 'italic',
              () => this.editor.italic())
            this.toolbarButton($r('app.media.underline'), Res.s('buttonUnderline'), 'underline',
              () => this.editor.underline())
            this.toolbarButton($r('app.media.strike_through'), Res.s('buttonStrikeThrough'),
              'strike', () => this.editor.strikethrough())
          }
          this.toolbarButton($r('app.media.list'), Res.s('buttonUnorderedList'), 'list',
            () => this.editor.unorderedList())
          this.toolbarButton($r('app.media.hyperlink'), Res.s('buttonHyperlink'), 'link',
            () => this.formatLink())
        }
        .padding({ right: Pad.medium })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: Pad.mini })
  }

  private showExternalBanner(): boolean {
    return !this.hideExternal && this.externals().length > 0;
  }

  private externals(): string[] {
    return externalState(this.draft.to.concat(this.draft.cc).concat(this.draft.bcc)
      .filter((r) => !r.is_added_by_me).map((r) => r.email));
  }

  /** Recipient.isExternal: an address typed by me is never external. */
  private chipExternal(r: Recipient): boolean {
    return !r.is_added_by_me && isExternal(r.email);
  }

  /** ExternalTagBottomView */
  @Builder
  externalBanner() {
    Row({ space: Pad.mini }) {
      Row({ space: Pad.mini }) {
        Text(externalIsUnknown() ? Res.s('unknownDialogTitleRecipient') : Res.s('externalDialogTitleRecipient'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.onTagExternalColor'))
        Image($r('app.media.info'))
          .width(16)
          .height(16)
          .attributeModifier(iconTint($r('app.media.info'), $r('app.color.onTagExternalColor')))
      }
      .layoutWeight(1)
      .onClick(() => {
        const ext = this.externals();
        Dialogs.alertButton(
          externalIsUnknown() ? Res.s('unknownDialogTitleRecipient') : Res.s('externalDialogTitleRecipient'),
          ext.length === 1 ? Res.s('externalDialogDescriptionRecipient', ext[0]) :
            Res.s('externalDialogDescriptionRecipient_plural'),
          Res.s('externalDialogConfirmButton')
        );
      })
      Image($r('app.media.close'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.close'), $r('app.color.onTagExternalColor')))
        .accessibilityText(Res.s('buttonClose'))
        .onClick(() => this.hideExternal = true)
    }
    .width('100%')
    .padding({
      left: Pad.medium, right: Pad.medium, top: Pad.medium,
      bottom: Pad.medium + (this.keyboard > 0 ? 0 : appState.bottomInset)
    })
    .backgroundColor($r('app.color.yellowColor'))
  }

  @Builder
  content() {
    Column() {
      this.topBar()
      Stack() {
        Scroll(this.scroller) {
          Column() {
            Column() {
              if (this.acType === '') {
                this.fromRow()
              }
              if (this.acType === '' || this.acType === 'to') {
                this.recipientRow('to', Res.s('toTitle'))
              }
              if (this.showCcBcc && (this.acType === '' || this.acType === 'cc')) {
                this.recipientRow('cc', Res.s('ccTitle'))
              }
              if (this.showCcBcc && (this.acType === '' || this.acType === 'bcc')) {
                this.recipientRow('bcc', Res.s('bccTitle'))
              }
              if (this.acType === '') {
                this.subjectRow()
                this.attachmentsHeader()
              }
            }
            .onAreaChange((o: Area, n: Area) => this.headerHeight = n.height as number)
            HtmlEditor({
              handle: this.editor,
              attributes: this.attributes,
              initialHtml: this.initialHtml,
              minHeight: Math.max(200, this.viewport - this.headerHeight),
              onFocusChange: (f: boolean) => {
                this.editorFocused = f;
                if (f) {
                  this.focused = 'editor';
                }
              },
              onCaret: (y: number, h: number) => this.onCaret(y, h),
              onChange: () => {
              },
              mentions: mailboxStore.features.includes('mail-composer-uses-mentions'),
              onMentionQuery: (q: string) => this.onMentionQuery(q),
              onMentionsDeleted: (refs: string[]) => {
                this.draft.mentions = this.draft.mentions.filter((m) => !refs.includes(m));
              }
            })
              .visibility(this.acType === '' ? Visibility.Visible : Visibility.None)
          }
          .width('100%')
        }
        .width('100%')
        .height('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .onAreaChange((o: Area, n: Area) => this.viewport = n.height as number)
        if (this.loading) {
          LoadingProgress()
            .width(40)
            .height(40)
            .color(settings.primary())
        }
      }
      .layoutWeight(1)
      if (this.editorFocused && this.mentionQuery.length > 0) {
        this.mentionList()
      }
      Column() {
        Divider()
          .color($r('app.color.elementsColor'))
        if (this.formatting && this.editorFocused) {
          this.formattingToolbar()
        } else {
          this.mainToolbar()
        }
      }
      .backgroundColor($r('app.color.backgroundColor'))
      .padding({ bottom: this.keyboard > 0 || this.showExternalBanner() ? 0 : appState.bottomInset })
      if (this.showExternalBanner()) {
        this.externalBanner()
      }
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.content()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.close();
      return true;
    })
  }
}
