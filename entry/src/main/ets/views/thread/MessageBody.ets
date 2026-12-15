import { hilog } from '@kit.PerformanceAnalysisKit';
import { webview } from '@kit.ArkWeb';
import { print } from '@kit.BasicServicesKit';

import { Message, Recipient } from '../../api/Models';
import { util } from '@kit.ArkTS';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { ShimmerView } from '../components/ShimmerView';
import { lightPrimaryHex, mentionCss } from '../../common/MentionCss';

/** printNotification of the iOS app: the message bodies on screen, by message uid. */
export const messagePrinters: Map<string, () => void> = new Map();

const SCRIPT_FILES: string[] = [
  'web/ohosBridge.js',
  'web/javaScriptBridge.js',
  'web/mungeEmail.js',
  'web/fixEmailStyle.js',
  'web/sizeHandler.js',
  'web/ohosQuotes.js',
  'web/mentionCommon.js',
  'web/observeMentionClick.js',
  'web/ohosLinkify.js'
];
let scriptCache: string = '';

function scripts(): string {
  if (!scriptCache) {
    scriptCache = SCRIPT_FILES.map((f) => Res.raw(f)).join('\n;\n');
  }
  return scriptCache;
}

function escapeHtml(s: string): string {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

/** SwiftSoup clean of the iOS app: no scripts, event handlers, javascript: links, iframes, objects or embeds. */
export function sanitize(html: string): string {
  return html
    .replace(/<script[\s\S]*?<\/script\s*>/gi, '')
    .replace(/<script[^>]*>/gi, '')
    .replace(/\son[a-z]+\s*=\s*("[^"]*"|'[^']*'|[^\s>]+)/gi, '')
    .replace(/(href|src)\s*=\s*(["']?)\s*javascript:[^"'>\s]*/gi, '$1=$2#')
    .replace(/<(iframe|object|embed)[\s\S]*?(<\/\1>|\/?>)/gi, '');
}

/** ContentBlocker.allowedHosts: never blocked. */
const ALLOWED_HOSTS: string[] = ['infomaniak.com', 'infomaniak.ch', 'infomaniak.statslive.info'];

function hostOf(url: string): string | undefined {
  const m = url.trim().match(/^(?:[a-z][a-z0-9+.-]*:)?\/\/([^/?#:]+)/i);
  return m ? m[1] : undefined;
}

export function isHostAllowed(host: string): boolean {
  const h = host.toLowerCase().replace(/^\.+|\.+$/g, '');
  return ALLOWED_HOSTS.some((a) => h === a || h.endsWith(`.${a}`));
}

/** ContentBlocker.documentHasRemoteContent: img/svg sources and CSS urls on hosts that are not allowed. */
export function hasRemoteContent(html: string): boolean {
  const urls: string[] = [];
  const src = /<(?:img|svg)\b[^>]*?\ssrc\s*=\s*(["']?)([^"'\s>]+)\1/gi;
  let m: RegExpExecArray | null = src.exec(html);
  while (m) {
    urls.push(m[2]);
    m = src.exec(html);
  }
  const css = /url\(\s*(['"]?)(.*?)\1\s*\)|@import\s*(['"])(.*?)\3/gi;
  let c: RegExpExecArray | null = css.exec(html);
  while (c) {
    urls.push(c[2] ?? c[4] ?? '');
    c = css.exec(html);
  }
  return urls.some((u) => {
    const h = hostOf(u.replace(/&amp;/g, '&'));
    return h !== undefined && !isHostAllowed(h);
  });
}

/** WKContentRuleList "blockRemoteContent": an empty answer for a blocked request. */
function blockedResponse(): WebResourceResponse {
  const r = new WebResourceResponse();
  r.setResponseCode(403);
  r.setReasonMessage('Blocked');
  r.setResponseData('');
  r.setResponseMimeType('text/plain');
  r.setResponseEncoding('utf-8');
  r.setResponseIsReady(true);
  return r;
}

/** MessageWebViewUtils.loadAndFormatCSS(.message) */
function css(forceLight: boolean): string {
  let vars = `:root { --kmail-primary-color: ${lightPrimaryHex()}; }`;
  vars += `:root { color-scheme: ${forceLight ? 'light' : 'light dark'}; }`;
  const out: string[] = [];
  if (!forceLight) {
    out.push(Res.raw('web/darkModeBackground.css'));
  }
  out.push((vars + mentionCss(!forceLight, forceLight) + Res.raw('web/style.css')).replace(/\n/g, ''));
  out.push(Res.raw('web/improveRendering.css'));
  return out.map((c) => `<style>${c}</style>`).join('');
}

let logoData: string | undefined = undefined;

function logoSrc(): string {
  if (logoData === undefined) {
    try {
      const bytes = Res.ctx!.resourceManager.getMediaContentSync($r('app.media.logo_text').id);
      logoData = `data:image/svg+xml;base64,${new util.Base64Helper().encodeToStringSync(bytes)}`;
    } catch (e) {
      logoData = '';
    }
  }
  return logoData;
}

function printField(prefix: string, value: string): string {
  return `<div><b>${escapeHtml(prefix)}</b><text>${escapeHtml(value)}</text></div>`;
}

function printRecipients(r: Recipient[]): string {
  return r.map((x) => x.name ? `${x.name} <${x.email}>` : `<${x.email}>`).join(', ');
}

/** MessageBodyUtils.createPrintHeader: shown only when printing (style.css hides #printHeader on screen). */
function printHeader(m: Message): string {
  let details = '';
  const d = Fmt.parse(m.date);
  details += printField(Res.s('dateTitle'), new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
    day: 'numeric', month: 'long', year: 'numeric'
  } as Intl.DateTimeFormatOptions)).format(d));
  if (m.from.length > 0) {
    details += printField(Res.s('fromTitle'), printRecipients(m.from));
  }
  if (m.to.length > 0) {
    details += printField(Res.s('toTitle'), printRecipients(m.to));
  }
  if (m.cc.length > 0) {
    details += printField(Res.s('ccTitle'), printRecipients(m.cc));
  }
  return `<div id="printHeader"><img src="${logoSrc()}" style="width: 150px;"><hr style="color: black">` +
    (m.subject ? `<b>${escapeHtml(m.subject)}</b>` : '') +
    `<hr style="color: LightGray"><div style="margin-bottom: 40px">${details}</div></div>`;
}

export function messageHtml(m: Message, forceLight: boolean, bodyOverride: string = ''): string {
  // MessagesWorker.presentableBody(isShowingTranslated:): the translated body keeps the original body type.
  let body = bodyOverride.length > 0 ? bodyOverride : (m.body?.value ?? '');
  if (m.body?.type === 'text/plain') {
    body = `<pre>${escapeHtml(body)}</pre>`;
  }
  const subs = bodyOverride.length > 0 ?
    [] as string[] :
    (m.body?.sub_body ?? []).filter((s) => s.body?.value).map((s) => `<blockquote>${s.body.value}</blockquote>`);
  if (subs.length > 0) {
    body += subs.join('<br/>');
  }
  body = sanitize(body);
  // Move the email's own <head> styles into the document; keep its body content in the wrapper (wrapBody).
  let head = '';
  const headMatch = body.match(/<head[^>]*>([\s\S]*?)<\/head>/i);
  if (headMatch) {
    head = headMatch[1].replace(/<meta[^>]*name=["']?viewport[^>]*>/gi, '');
  }
  const bodyMatch = body.match(/<body[^>]*>([\s\S]*?)<\/body>/i);
  if (bodyMatch) {
    body = bodyMatch[1];
  } else {
    body = body.replace(/<\/?(html|head|body)[^>]*>/gi, '');
  }
  return `<!DOCTYPE html><html><head><meta charset="utf-8">` +
    `<meta name="viewport" content="width=device-width, initial-scale=1.0">${css(forceLight)}${head}</head>` +
    `<body><div id="kmail-message-content">${printHeader(m)}${body}</div></body></html>`;
}

class Bridge {
  onSize: (h: number) => void = () => {
  };
  onQuotes: (n: number) => void = () => {
  };
  onMention: (m: MentionTap) => void = () => {
  };

  post(topic: string, payload: string): void {
    try {
      const o = JSON.parse(payload) as Record<string, Object>;
      if (topic === 'sizeChanged') {
        this.onSize(o['height'] as number);
      } else if (topic === 'quotes') {
        this.onQuotes(o['count'] as number);
      } else if (topic === 'mentionClicked') {
        const inner = JSON.parse(o as Object as string) as Record<string, Object>;
        const t = new MentionTap();
        t.email = (inner['email'] as string) ?? '';
        t.name = (inner['name'] as string) ?? '';
        t.x = (inner['x'] as number) ?? 0;
        t.y = (inner['y'] as number) ?? 0;
        t.width = (inner['width'] as number) ?? 0;
        t.height = (inner['height'] as number) ?? 0;
        this.onMention(t);
      }
    } catch (e) {
    }
  }
}

/** A tapped mention: who, and where in the web view (observeMentionClick.js). */
export class MentionTap {
  email: string = '';
  name: string = '';
  x: number = 0;
  y: number = 0;
  width: number = 0;
  height: number = 0;
}

/** MessageBodyContentView + WebView of the iOS app. */
@ComponentV2
export struct MessageBody {
  @Param message: Message | undefined = undefined;
  @Param showQuotes: boolean = false;
  @Param blockRemote: boolean = false;
  @Param forceLight: boolean = false;
  /** The translated body (Message.translatedBody when isShowingTranslated), '' for the original. */
  @Param bodyOverride: string = '';
  /** false when the parent shows its own ShimmerView until onRendered. */
  @Param showLoading: boolean = true;
  @Event onRendered: () => void = () => {
  };
  @Event onQuotesFound: (n: number) => void = () => {
  };
  @Event onMention: (m: MentionTap) => void = () => {
  };
  @Local webHeight: number = 1;
  @Local loading: boolean = true;
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: Bridge = new Bridge();
  private loaded: boolean = false;
  private loadedKey: string = '';
  private pageDone: boolean = false;

  aboutToAppear(): void {
    this.bridge.onSize = (h: number) => {
      if (h > 0) {
        this.webHeight = h;
        if (this.pageDone && this.loading) {
          // The size measured after the message page is laid out (onPageEnd), not the start page's; the web view
          // gets a moment to paint it before the placeholder goes.
          setTimeout(() => {
            this.loading = false;
            this.onRendered();
          }, 100);
        }
      }
    };
    this.bridge.onQuotes = (n: number) => this.onQuotesFound(n);
    this.bridge.onMention = (m: MentionTap) => this.onMention(m);
    if (this.message) {
      messagePrinters.set(this.message.uid, () => this.printMessage());
    }
  }

  aboutToDisappear(): void {
    if (this.message) {
      messagePrinters.delete(this.message.uid);
    }
  }

  /** MessageBodyContentView.printMessage: the system print dialog with the web view content. */
  printMessage(): void {
    try {
      const name = this.message?.subject ? this.message.subject : 'Infomaniak Mail';
      const adapter = this.controller.createWebPrintDocumentAdapter(`${name}.pdf`);
      print.print(name, adapter, null, this.getUIContext().getHostContext()).catch((e: Error) => {
        appState.showSnack(e.message ? e.message : Res.s('errorUnknown'));
      });
    } catch (e) {
      appState.showSnack(Res.s('errorUnknown'));
    }
  }

  contentKey(): string {
    return `${this.message?.uid}_${this.showQuotes}_${this.blockRemote}_${this.forceLight}_${settings.accentColor}_${this.bodyOverride.length}`;
  }

  load(): void {
    if (!this.message || !this.loaded) {
      return;
    }
    const k = this.contentKey();
    if (k === this.loadedKey) {
      return;
    }
    this.loadedKey = k;
    try {
      this.controller.loadData(messageHtml(this.message, this.forceLight, this.bodyOverride), 'text/html', 'UTF-8',
        'https://mail.infomaniak.com/ik-message/', ' ');
    } catch (e) {
      hilog.error(0x0000, 'MsgBody', 'loadData failed %{public}s', JSON.stringify(e));
    }
  }

  @Monitor('message', 'showQuotes', 'blockRemote', 'forceLight', 'bodyOverride')
  onChange(): void {
    this.load();
  }

  build() {
    Stack() {
      Web({ src: 'about:blank', controller: this.controller })
        .width('100%')
        .height(this.webHeight)
        .opacity(this.loading ? 0 : 1) // MessageBodyContentView: .opacity(initialContentLoading ? 0 : 1)
        .javaScriptAccess(true)
        .domStorageAccess(false)
        .fileAccess(true)
        .imageAccess(true)
        .onlineImageAccess(true)
        .onInterceptRequest((ev) => {
          // ContentBlocker: everything remote is blocked except the allowed hosts.
          if (!this.blockRemote || !ev) {
            return null;
          }
          const url = ev.request.getRequestUrl();
          const host = hostOf(url);
          if (url.startsWith('http') && host !== undefined && !isHostAllowed(host)) {
            return blockedResponse();
          }
          return null;
        })
        .darkMode(this.forceLight ? WebDarkMode.Off : WebDarkMode.Auto)
        .forceDarkAccess(false)
        .overScrollMode(OverScrollMode.NEVER)
        .verticalScrollBarAccess(false)
        .horizontalScrollBarAccess(false)
        .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.PARENT_FIRST })
        // WKWebViewConfiguration.dataDetectorTypes = .all: phone numbers, emails, addresses, dates become links.
        .enableDataDetector(true)
        .dataDetectorConfig({
          types: [TextDataDetectorType.PHONE_NUMBER, TextDataDetectorType.URL,
          TextDataDetectorType.ADDRESS],
          color: settings.primary()
        })
        .javaScriptProxy({ object: this.bridge, name: 'ikBridge', methodList: ['post'], controller: this.controller })
        .javaScriptOnDocumentStart([{ script: scripts(), scriptRules: ['*'] }])

        .onPageEnd((ev) => {
          if ((ev?.url ?? '').startsWith('about:blank')) {
            // The message is loaded once the blank start page is done; loading earlier gets cancelled by it.
            this.loaded = true;
            this.load();
            return;
          }
          this.pageDone = true;
          const w = appState.windowWidth;
          this.controller.runJavaScript(
            `ikLinkifyEmails(); ikSplitQuotes(${this.showQuotes}); removeAllProperties(); ` +
            `setContentSize(16); normalizeMessageWidth(${w}, '${this.message?.uid ?? ''}'); ` +
            `window.webkit.messageHandlers.sizeChanged.postMessage({ height: computeMessageContentHeight() });`
          )
            .catch((e: Object) => {
              hilog.error(0x0000, 'MsgBody', 'js failed %{public}s', JSON.stringify(e));
            });
        })
        .onConsole((ev) => {
          hilog.warn(0x0000, 'MsgBody', 'console %{private}s', ev?.message.getMessage() ?? '');
          return false;
        })
        .onLoadIntercept((event) => {
          const url = event.data.getRequestUrl();
          if (url.startsWith('mailto:')) {
            mainState.push('compose', url);
            return true;
          }
          if (url.startsWith('http') &&
            !url.startsWith('https://mail.infomaniak.com/ik-message/') &&
            event.data.isMainFrame()) {
            appState.openLink(url);
            return true;
          }
          return false;
        })
      if (this.loading && this.showLoading) {
        ShimmerView() // MessageBodyContentView: initialContentLoading
      }
    }
    .width('100%')
    .alignContent(Alignment.Top)
  }
}
