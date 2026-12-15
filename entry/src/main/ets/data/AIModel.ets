import { http } from '@kit.NetworkKit';
import { Message, Recipient, Signature } from '../api/Models';
import { MAIL_API, MailError } from '../api/Api';
import { Res } from '../common/Res';
import { Draft } from './Draft';
import { mailboxStore } from './MailboxStore';

export interface AIMessageVars {
  from?: Recipient;
  to?: Recipient[];
  cc?: Recipient[];
  bcc?: Recipient[];
  subject?: string;
}

export interface AIMessage {
  type: string; // user | context | assistant
  content: string;
  vars?: AIMessageVars;
}

interface AIConversationResponse {
  context_id?: string;
  content: string;
  action?: AIMessage;
}

interface AIConversationRequest {
  messages: AIMessage[];
  output: string;
}

/** AIShortcutAction */
export class AIShortcut {
  id: number;
  label: string;
  icon: Resource;
  apiName: string;

  constructor(id: number, label: string, icon: Resource, apiName: string) {
    this.id = id;
    this.label = label;
    this.icon = icon;
    this.apiName = apiName;
  }
}

export const AI_EDIT = new AIShortcut(1, 'aiMenuEditRequest', $r('app.media.pencil'), 'edit');
export const AI_REGENERATE = new AIShortcut(2, 'aiMenuRegenerate', $r('app.media.file_regenerate'), 'redraw');
export const AI_SHORTEN = new AIShortcut(3, 'aiMenuShorten', $r('app.media.shorten_paragraph'), 'shorten');
export const AI_EXPAND = new AIShortcut(4, 'aiMenuExpand', $r('app.media.expand_paragraph'), 'develop');
export const AI_SERIOUS = new AIShortcut(5, 'aiMenuSeriousWriting', $r('app.media.briefcase'), 'tune-professional');
export const AI_FRIENDLY = new AIShortcut(6, 'aiMenuFriendlyWriting', $r('app.media.smiley'), 'tune-friendly');
/** AIPropositionMenu.allShortcuts */
export const AI_SHORTCUT_GROUPS: AIShortcut[][] = [
  [AI_EDIT, AI_REGENERATE],
  [AI_SHORTEN, AI_EXPAND],
  [AI_SERIOUS, AI_FRIENDLY]
];

/** Constants.aiPromptExamples */
export const AI_PROMPT_EXAMPLES = ['aiPromptExample1', 'aiPromptExample2', 'aiPromptExample3', 'aiPromptExample4',
  'aiPromptExample5'];

/** AIError */
export type AIError = '' | 'maxSyntaxTokensReached' | 'contextMaxSyntaxTokensReached' | 'tooManyRequests' | 'unknownError';

export function aiErrorText(e: AIError): string {
  switch (e) {
    case 'maxSyntaxTokensReached':
      return Res.s('aiErrorMaxTokenReached');
    case 'contextMaxSyntaxTokensReached':
      return Res.s('aiErrorContextMaxTokenReached');
    case 'tooManyRequests':
      return Res.s('aiErrorTooManyRequests');
    case 'unknownError':
      return Res.s('aiErrorUnknown');
    default:
      return '';
  }
}

/** SelectableTextView.Style */
export type AIStyle = 'loading' | 'standard' | 'loadingError' | 'error';

/** Constants.aiDetectPartsRegex: "^[^:]+:(?<subject>.+?)\n\s*(?<content>.+)" with dotMatchesLineSeparators. */
const PARTS_REGEX = /^[^:]+:([\s\S]+?)\n\s*([\s\S]+)/;

/** MessageBodyUtils.splitBodyAndQuote + SwiftSoupUtils.extractText for the message replied to. */
function replyingText(m: Message): string | undefined {
  const body = m.body;
  if (!body?.value) {
    return undefined;
  }
  if (body.type === 'text/plain') {
    return body.value;
  }
  let html = body.value;
  const quoteStarts = [
    /<blockquote[\s>]/i,
    /<[a-z]+[^>]*id="(isForwardContent|isReplyContent|origbody|oriMsgHtmlSeperator|reply139content)"/i,
    /<[a-z]+[^>]*class="[^"]*(gmail_extra|gmail_quote|ik_mail_quote|moz-cite-prefix|protonmail_quote|yahoo_quoted|zmail_extra|divRplyFwdMsg)[^"]*"/i
  ];
  let cut = html.length;
  quoteStarts.forEach((re) => {
    const i = html.search(re);
    if (i >= 0 && i < cut) {
      cut = i;
    }
  });
  html = html.substring(0, cut);
  const text = html
    .replace(/<(script|style|head)[\s\S]*?<\/\1>/gi, '')
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/(p|div|li|tr|h[1-6])>/gi, '\n')
    .replace(/<[^>]+>/g, '')
    .replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
    .replace(/&#39;/g, '\'').replace(/&amp;/g, '&');
  return text.replace(/\n{3,}/g, '\n\n').trim();
}

/** AIModel of the iOS app: the Euria writer conversation of one draft. */
@ObservedV2
export class AIModel {
  @Trace conversation: AIMessage[] = [];
  @Trace isLoading: boolean = false;
  @Trace error: AIError = '';
  @Trace isShowingDiscovery: boolean = false;
  @Trace isShowingPrompt: boolean = false;
  @Trace isShowingProposition: boolean = false;
  keepConversationWhenPropositionIsDismissed: boolean = false;
  isReplying: boolean;
  replyingMessage: Message | undefined;
  private contextId: string = '';
  draft: Draft;
  signatures: Signature[] = [];

  constructor(draft: Draft, isReplying: boolean, replyingMessage: Message | undefined) {
    this.draft = draft;
    this.isReplying = isReplying;
    this.replyingMessage = replyingMessage;
  }

  get lastMessage(): string {
    return this.conversation.length > 0 ? this.conversation[this.conversation.length - 1].content : '';
  }

  assistantHasProposedAnswers(): boolean {
    return this.conversation.some((m) => m.type === 'assistant');
  }

  currentStyle(): AIStyle {
    if (this.error !== '') {
      return this.assistantHasProposedAnswers() ? 'error' : 'loadingError';
    } else if (this.isLoading) {
      return 'loading';
    }
    return 'standard';
  }

  private makeFrom(): Recipient {
    const sig = this.signatures.find((s) => `${s.id}` === this.draft.identityId);
    if (sig) {
      const email = sig.sender ? sig.sender : (mailboxStore.mailbox?.email ?? '');
      return { email: email, name: sig.full_name };
    }
    return { email: mailboxStore.mailbox?.email ?? '', name: '' };
  }

  private vars(): AIMessageVars {
    const strip = (l: Recipient[]): Recipient[] => l.map((r) => {
      const c: Recipient = { email: r.email, name: r.name };
      return c;
    });
    return {
      from: this.makeFrom(),
      to: strip(this.draft.to),
      cc: strip(this.draft.cc),
      bcc: strip(this.draft.bcc),
      subject: this.draft.subject
    };
  }

  addInitialPrompt(prompt: string): void {
    this.conversation = [...this.conversation, { type: 'user', content: prompt, vars: this.vars() }];
    this.isLoading = true;
  }

  private url(path: string): string {
    return `${MAIL_API}/ai${path}?mailbox_uuid=${mailboxStore.mailbox?.uuid ?? ''}`;
  }

  private async perform(url: string, method: http.RequestMethod, body?: Object): Promise<AIConversationResponse> {
    const res = await mailboxStore.api().full<AIConversationResponse>(url, method, body ?? '{}', undefined, 120000);
    return res.data as AIConversationResponse;
  }

  async createConversation(): Promise<void> {
    try {
      if (this.isReplying) {
        this.insertReplyingMessageInContext();
      }
      const req: AIConversationRequest = { messages: this.conversation, output: 'mail' };
      const response = await this.perform(this.url(''), http.RequestMethod.POST, req);
      this.handleResponse(response, false);
    } catch (e) {
      this.handleError(e);
    }
  }

  resetConversation(): void {
    this.keepConversationWhenPropositionIsDismissed = false;
    this.conversation = [];
    this.isLoading = false;
    this.error = '';
  }

  /** Runs an AI shortcut; Edit shows the prompt again. */
  async executeShortcut(shortcut: AIShortcut): Promise<void> {
    if (shortcut.id === AI_EDIT.id) {
      this.keepConversationWhenPropositionIsDismissed = true;
      this.isShowingProposition = false;
      setTimeout(() => this.isShowingPrompt = true, 0);
      return;
    }
    if (!this.contextId) {
      return;
    }
    this.isLoading = true;
    try {
      const r = await this.perform(
        this.url(`/mobile/${this.contextId}/${shortcut.apiName}`),
        'PATCH' as http.RequestMethod
      );
      this.handleResponse(r, true);
    } catch (e) {
      if (e instanceof MailError && e.code === 'object_not_found') {
        await this.executeShortcutAndRecreateConversation(shortcut);
      } else {
        this.handleError(e);
      }
    }
  }

  private async executeShortcutAndRecreateConversation(shortcut: AIShortcut): Promise<void> {
    try {
      const req: AIConversationRequest = { messages: this.conversation, output: 'mail' };
      const r = await this.perform(this.url(`/mobile/${shortcut.apiName}`), http.RequestMethod.POST, req);
      this.handleResponse(r, true);
    } catch (e) {
      this.handleError(e);
    }
  }

  private insertReplyingMessageInContext(): void {
    if (!this.replyingMessage) {
      return;
    }
    const text = replyingText(this.replyingMessage);
    if (text === undefined) {
      return;
    }
    this.conversation = [{ type: 'context', content: text, vars: this.vars() }, ...this.conversation];
  }

  private handleResponse(r: AIConversationResponse, shortcut: boolean): void {
    if (r.context_id) {
      this.contextId = r.context_id;
    }
    const next = [...this.conversation];
    if (shortcut && r.action) {
      next.push(r.action);
    }
    next.push({ type: 'assistant', content: r.content });
    this.conversation = next;
    this.error = '';
    this.isLoading = false;
  }

  private handleError(e: Object): void {
    this.isLoading = false;
    this.error = this.transformError(e);
    if (this.error === 'contextMaxSyntaxTokensReached') {
      this.isReplying = false;
    }
  }

  private transformError(e: Object): AIError {
    if (!(e instanceof MailError)) {
      return 'unknownError';
    }
    if (e.code === 'max_token_reached') {
      return this.isReplying && !this.assistantHasProposedAnswers() ? 'contextMaxSyntaxTokensReached' :
        'maxSyntaxTokensReached';
    }
    if (e.code === 'too_many_request') {
      return 'tooManyRequests';
    }
    return 'unknownError';
  }

  /** splitSubjectAndBody */
  splitSubjectAndBody(): string[] {
    const last = this.lastMessage;
    const m = PARTS_REGEX.exec(last);
    if (!m) {
      return ['', last];
    }
    return [m[1].trim(), m[2]];
  }
}
