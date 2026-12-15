import { inputMethod } from '@kit.IMEKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { webview } from '@kit.ArkWeb';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { appState } from '../../state/AppState';
import { mentionCss } from '../../common/MentionCss';

const EDITOR_SCRIPTS: string[] = ['editor/ohosEditorBridge.js', 'editor/captureLog.js', 'editor/utils.js',
  'editor/javascriptBridge.js', 'editor/commands.js', 'editor/text-attributes.js', 'editor/links.js', 'editor/focus.js',
  'editor/selection.js', 'editor/observer.js', 'editor/main.js'];
/** ComposeMessageBodyView.activateMentions (feature flag mail-composer-uses-mentions). */
const MENTION_SCRIPTS: string[] = ['editor/editorMentionPointerEventHandler.js', 'editor/mentionCommon.js',
  'editor/observeMention.js', 'editor/observeMentionDeletion.js', 'editor/insertMention.js'];

/** RichHTMLEditor index.html with the editor CSS of the Mail app (MessageWebViewUtils.loadCSS(.editor)). */
function editorPage(mentions: boolean): string {
  const vars = `:root { --kmail-primary-color: ${Res.hex(settings.primary())}; }`;
  const css = [
    Res.raw('editor/style.css'),
    Res.raw('web/darkModeBackground.css'),
    (vars + mentionCss(true, false) + Res.raw('web/style.css')).replace(/\n/g, ''),
    Res.raw('web/improveRendering.css'),
    Res.raw('web/editor.css')
  ];
  const js = EDITOR_SCRIPTS.concat(mentions ? MENTION_SCRIPTS : []).map((f) => Res.raw(f)).join('\n;\n');
  return '<!DOCTYPE html><html><head><meta charset="UTF-8">' +
    '<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">' +
    css.map((c) => `<style>${c}</style>`).join('') + `<script>${js}</script></head>` +
    '<body><div id="swift-rich-html-editor" contenteditable="true" spellcheck="true"></div></body></html>';
}

/** TextAttributes of the RichHTMLEditor. */
@ObservedV2
export class TextAttributes {
  @Trace hasBold: boolean = false;
  @Trace hasItalic: boolean = false;
  @Trace hasUnderline: boolean = false;
  @Trace hasStrikeThrough: boolean = false;
  @Trace hasUnorderedList: boolean = false;
  @Trace hasLink: boolean = false;
}

interface RawAttributes {
  hasBold?: boolean;
  hasItalic?: boolean;
  hasUnderline?: boolean;
  hasStrikeThrough?: boolean;
  hasUnorderedList?: boolean;
  hasLink?: boolean;
}

export interface DraftInfo {
  html: string;
  userText: string;
  hasSignature: boolean;
  signatureText: string;
  savedSignatureText: string | null;
  quoteText: string | null;
}

class EditorBridge {
  onLoad: () => void = () => {
  };
  onContent: (html: string) => void = () => {
  };
  onHeight: (h: number) => void = () => {
  };
  onAttributes: (a: RawAttributes) => void = () => {
  };
  onCaret: (y: number, h: number) => void = () => {
  };
  onSelection: (s: string) => void = () => {
  };
  onMentionQuery: (q: string) => void = () => {
  };
  onMentionsDeleted: (refs: string[]) => void = () => {
  };

  post(topic: string, payload: string): void {
    try {
      if (topic === 'editorDidLoad') {
        this.onLoad();
      } else if (topic === 'contentDidChange') {
        this.onContent(JSON.parse(payload) as string);
      } else if (topic === 'contentHeightDidChange') {
        this.onHeight(JSON.parse(payload) as number);
      } else if (topic === 'selectedTextAttributesDidChange') {
        this.onAttributes(JSON.parse(JSON.parse(payload) as string) as RawAttributes);
      } else if (topic === 'caretPositionDidChange') {
        const r = JSON.parse(payload) as number[];
        this.onCaret(r[1], r[3]);
      } else if (topic === 'selectionDidChange') {
        this.onSelection(JSON.parse(payload) as string);
      } else if (topic === 'mentionQueryDidChange') {
        this.onMentionQuery(JSON.parse(payload) as string);
      } else if (topic === 'mentionsDelete') {
        this.onMentionsDeleted(JSON.parse(JSON.parse(payload) as string) as string[]);
      } else if (topic === 'scriptLog') {
        hilog.warn(0x0000, 'Editor', 'js %{private}s', payload);
      }
    } catch (e) {
      hilog.warn(0x0000, 'Editor', 'bridge %{public}s %{public}s', topic, JSON.stringify(e));
    }
  }
}

/** Commands sent to the editor page (RichHTMLEditorView / TextAttributes of the iOS library). */
export class EditorHandle {
  controller: webview.WebviewController = new webview.WebviewController();
  ready: boolean = false;
  html: string = '';
  selection: string = '';

  private run(js: string): void {
    if (!this.ready) {
      return;
    }
    this.controller.runJavaScript(js).catch((e: Object) => {
      hilog.warn(0x0000, 'Editor', 'js failed %{public}s', JSON.stringify(e));
    });
  }

  setContent(html: string): void {
    this.html = html;
    this.run(`setContent(${JSON.stringify(html)});`);
  }

  exec(command: string, arg?: string): void {
    this.run(`execCommand(${JSON.stringify(command)}, ${arg === undefined ? 'null' : JSON.stringify(arg)});`);
  }

  bold(): void {
    this.exec('bold');
  }

  italic(): void {
    this.exec('italic');
  }

  underline(): void {
    this.exec('underline');
  }

  strikethrough(): void {
    this.exec('strikeThrough');
  }

  unorderedList(): void {
    this.exec('insertUnorderedList');
  }

  addLink(url: string, text: string): void {
    this.run(`ikRestoreSelection(); createLink(${JSON.stringify(url)}, ${JSON.stringify(text)});`);
  }

  saveSelection(): void {
    this.run('ikSaveSelection();');
  }

  unlink(): void {
    this.run('unlink();');
  }

  focus(): void {
    if (this.ready) {
      try {
        // Focus the web component too, or the caret moves without a keyboard.
        this.controller.requestFocus();
      } catch (e) {
      }
    }
    // After the web view takes the focus (a submitted text field closes the keyboard first).
    setTimeout(() => {
      if (!this.ready) {
        return;
      }
      this.controller.runJavaScript('focus(); setCaretAtBeginningOfDocument();').then(() => {
        // A script focus doesn't open the keyboard by itself (ArkWeb "Automatically Displaying the Soft Keyboard").
        setTimeout(() => inputMethod.getController().showTextInput().catch(() => {
        }), 10);
      }).catch(() => {
      });
    }, 150);
  }

  blur(): void {
    this.run('blur();');
  }

  setSignature(content: string | null): void {
    this.run(`ikSetSignature(${content === null ? 'null' : JSON.stringify(content)});`);
  }

  insertMention(email: string, name: string, query: string): void {
    this.run(`insertMention(${JSON.stringify(email)}, ${JSON.stringify(name)}, ${JSON.stringify(query)});`);
  }

  /** DraftContentManager.replaceContent: the text in a paragraph, signature and quotes kept. */
  replaceContent(text: string): void {
    this.run(`ikReplaceContent(${JSON.stringify(text)});`);
  }

  insertText(text: string): void {
    this.run(`focus(); ikInsertText(${JSON.stringify(text)});`);
  }

  async info(savedSignature: string | undefined): Promise<DraftInfo | undefined> {
    if (!this.ready) {
      return undefined;
    }
    try {
      const arg = savedSignature === undefined ? 'null' : JSON.stringify(savedSignature);
      const r = await this.controller.runJavaScript(`ikDraftInfo(${arg})`);
      const json = JSON.parse(r) as string;
      const info = JSON.parse(json) as DraftInfo;
      this.html = info.html;
      return info;
    } catch (e) {
      hilog.warn(0x0000, 'Editor', 'info failed %{public}s', JSON.stringify(e));
      return undefined;
    }
  }
}

/** RichHTMLEditor of the iOS app: the same contenteditable page and JS, in an ArkWeb view sized to its content. */
@ComponentV2
export struct HtmlEditor {
  @Param handle: EditorHandle = new EditorHandle();
  @Param attributes: TextAttributes = new TextAttributes();
  @Param initialHtml: string = '';
  @Param minHeight: number = 300;
  @Param blockRemote: boolean = false;
  @Param mentions: boolean = false;
  @Event onMentionQuery: (q: string) => void = () => {
  };
  @Event onMentionsDeleted: (refs: string[]) => void = () => {
  };
  @Event onFocusChange: (focused: boolean) => void = () => {
  };
  @Event onCaret: (y: number, h: number) => void = () => {
  };
  @Event onChange: () => void = () => {
  };
  @Local webHeight: number = 300;
  private bridge: EditorBridge = new EditorBridge();
  private pageLoaded: boolean = false;
  private contentSet: string | undefined = undefined;

  aboutToAppear(): void {
    this.webHeight = this.minHeight;
    this.bridge.onLoad = () => {
      this.handle.ready = true;
      this.applyContent();
    };
    this.bridge.onContent = (html: string) => {
      this.handle.html = html;
      this.onChange();
    };
    this.bridge.onHeight = (h: number) => {
      if (h > 0) {
        this.webHeight = Math.max(h, this.minHeight);
      }
    };
    this.bridge.onAttributes = (a: RawAttributes) => {
      this.attributes.hasBold = a.hasBold ?? false;
      this.attributes.hasItalic = a.hasItalic ?? false;
      this.attributes.hasUnderline = a.hasUnderline ?? false;
      this.attributes.hasStrikeThrough = a.hasStrikeThrough ?? false;
      this.attributes.hasUnorderedList = a.hasUnorderedList ?? false;
      this.attributes.hasLink = a.hasLink ?? false;
    };
    this.bridge.onCaret = (y: number, h: number) => this.onCaret(y, h);
    this.bridge.onSelection = (s: string) => this.handle.selection = s;
    this.bridge.onMentionQuery = (q: string) => this.onMentionQuery(q);
    this.bridge.onMentionsDeleted = (refs: string[]) => this.onMentionsDeleted(refs);
  }

  @Monitor('initialHtml')
  onInitial(): void {
    this.applyContent();
  }

  @Monitor('minHeight')
  onMinHeight(): void {
    this.webHeight = Math.max(this.webHeight, this.minHeight);
  }

  private applyContent(): void {
    if (!this.handle.ready || this.contentSet === this.initialHtml) {
      return;
    }
    this.contentSet = this.initialHtml;
    this.handle.setContent(this.initialHtml);
  }

  build() {
    Web({ src: 'about:blank', controller: this.handle.controller })
      .width('100%')
      .height(this.webHeight)
      .javaScriptAccess(true)
      .domStorageAccess(false)
      .fileAccess(false)
      .imageAccess(true)
      .onlineImageAccess(!this.blockRemote)
      .darkMode(WebDarkMode.Auto)
      .forceDarkAccess(false)
      .overScrollMode(OverScrollMode.NEVER)
      .verticalScrollBarAccess(false)
      .horizontalScrollBarAccess(false)
      .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.PARENT_FIRST })
      .javaScriptProxy({
        object: this.bridge,
        name: 'ikEditor',
        methodList: ['post'],
        controller: this.handle.controller
      })
      .onPageEnd((ev) => {
        if (!this.pageLoaded && (ev?.url ?? '').startsWith('about:blank')) {
          this.pageLoaded = true;
          try {
            this.handle.controller.loadData(
              editorPage(this.mentions),
              'text/html',
              'UTF-8',
              'https://mail.infomaniak.com/ik-editor/',
              ' '
            );
          } catch (e) {
            hilog.error(0x0000, 'Editor', 'loadData failed %{public}s', JSON.stringify(e));
          }
        }
      })
      .onFocus(() => this.onFocusChange(true))
      .onBlur(() => this.onFocusChange(false))
      .onConsole((ev) => {
        hilog.warn(0x0000, 'Editor', 'console %{private}s', ev?.message.getMessage() ?? '');
        return false;
      })
      .onLoadIntercept((event) => {
        const url = event.data.getRequestUrl();
        if (event.data.isMainFrame() &&
          url.startsWith('http') &&
          !url.startsWith('https://mail.infomaniak.com/ik-editor/')) {
          appState.openLink(url);
          return true;
        }
        return false;
      })
  }
}
