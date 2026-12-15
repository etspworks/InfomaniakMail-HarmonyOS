import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { webview } from '@kit.ArkWeb';
import { pdfService, pdfViewManager, PdfView } from '@kit.PDFKit';
import { Attachment } from '../../api/Models';
import { Fmt } from '../../common/Format';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { attachmentStore } from '../../data/AttachmentStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { attachmentIcon } from '../components/AttachmentCard';
import { TopBarButton } from '../main/ThreadListView';
import { SheetCard } from '../components/Sheet';

/** What the preview shows: a local file, or an attachment it downloads first. */
export class PreviewRequest {
  name: string = '';
  mime: string = '';
  path: string = '';
  owner: string = '';
  attachment: Attachment | undefined = undefined;

  static local(name: string, mime: string, path: string): PreviewRequest {
    const r = new PreviewRequest();
    r.name = name;
    r.mime = mime;
    r.path = path;
    return r;
  }

  static remote(owner: string, a: Attachment): PreviewRequest {
    const r = new PreviewRequest();
    r.name = a.name;
    r.mime = a.mime_type;
    r.owner = owner;
    r.attachment = a;
    return r;
  }
}

/** No kDrive app takes files on HarmonyOS (iOS hands them over through an App Group): open kDrive on the web. */
const KDRIVE_PAGE = 'https://kdrive.infomaniak.com';

/** AttachmentPreview: QuickLook-like page with its name as title, Share and Open in kDrive. */
@ComponentV2
export struct AttachmentPreview {
  @Param request: PreviewRequest = new PreviewRequest();
  @Local path: string = '';
  @Local zoom: number = 1;
  private pinchStart: number = 1;
  private web: webview.WebviewController = new webview.WebviewController();
  private pdf: pdfViewManager.PdfController = new pdfViewManager.PdfController();
  @Local pdfReady: boolean = false;

  private setPath(p: string): void {
    this.path = p;
    if (this.kind() === 'pdf') {
      this.pdf.loadDocument(p).then((r: pdfService.ParseResult) => {
        this.pdfReady = true;
        if (r !== pdfService.ParseResult.PARSE_SUCCESS) {
          appState.showSnack(Res.s('errorUnknown'));
        }
      }).catch(() => appState.showSnack(Res.s('errorUnknown')));
    }
  }

  aboutToAppear(): void {
    if (this.request.path) {
      this.setPath(this.request.path);
      return;
    }
    const a = this.request.attachment;
    if (!a) {
      return;
    }
    attachmentStore.fetch(this.request.owner, a).then((p: string) => this.setPath(p)).catch(() => {
      appState.showSnack(Res.s('errorUnknown'));
      mainState.stack.pop();
    });
  }

  private kind(): string {
    const mime = this.request.mime.toLowerCase();
    const ext = this.request.name.toLowerCase().split('.').pop() ?? '';
    if (mime.startsWith('image/') && !mime.includes('tiff') ||
      ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic'].includes(ext)) {
      return 'image';
    }
    if (mime === 'application/pdf' || ext === 'pdf') {
      return 'pdf';
    }
    if (mime.startsWith('text/') ||
      ['txt', 'html', 'htm', 'csv', 'json', 'xml', 'svg'].includes(ext)) {
      return 'web';
    }
    return 'other';
  }

  private share(): void {
    if (!this.path || !appState.ctx) {
      return;
    }
    const ext = this.path.includes('.') ? `.${this.path.split('.').pop()}` : '';
    let type = utd.UniformDataType.FILE as string;
    try {
      type = utd.getUniformDataTypeByFilenameExtension(ext) ?? type;
    } catch (e) {
    }
    const data = new systemShare.SharedData({
      utd: type,
      uri: fileUri.getUriFromPath(this.path),
      title: this.request.name
    });
    new systemShare.ShareController(data).show(appState.ctx, {
      previewMode: systemShare.SharePreviewMode.DETAIL,
      selectionMode: systemShare.SelectionMode.SINGLE
    }).catch(() => {
    });
  }

  /** Round icon-only toolbar button (iOS 26 bottom bar). */
  @Builder
  toolbarItem(label: string, action: () => void, symbol?: Resource, image?: Resource) {
    Button({ type: ButtonType.Circle }) {
      if (symbol) {
        SymbolGlyph(symbol)
          .fontSize(22)
          .fontColor([this.path ? $r('app.color.textPrimaryColor') : $r('app.color.textTertiaryColor')])
      } else if (image) {
        Image(image)
          .width(24)
          .height(24)
          .opacity(this.path ? 1 : 0.4)
      }
    }
    .width(44)
    .height(44)
    .backgroundColor($r('app.color.backgroundColor'))
    .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
    .enabled(this.path.length > 0)
    .accessibilityText(label)
    .onClick(action)
  }

  @Builder
  content() {
    if (!this.path) {
      LoadingProgress()
        .width(40)
        .height(40)
    } else if (this.kind() === 'image') {
      Image('file://' + this.path)
        .objectFit(ImageFit.Contain)
        .width('100%')
        .height('100%')
        .scale({ x: this.zoom, y: this.zoom })
        .gesture(GestureGroup(GestureMode.Exclusive,
          PinchGesture().onActionStart(() => this.pinchStart = this.zoom)
            .onActionUpdate((e: GestureEvent) => this.zoom = Math.min(5, Math.max(1, this.pinchStart * e.scale))),
          TapGesture({ count: 2 }).onAction(() => this.zoom = this.zoom > 1 ? 1 : 2.5)))
    } else if (this.kind() === 'pdf') {
      PdfView({ controller: this.pdf, pageFit: pdfService.PageFit.FIT_WIDTH, showScroll: true })
        .width('100%')
        .height('100%')
    } else if (this.kind() === 'web') {
      Web({ src: 'file://' + this.path, controller: this.web })
        .fileAccess(true)
        .javaScriptAccess(false)
        .domStorageAccess(false)
        .width('100%')
        .height('100%')
    } else {
      Column({ space: Pad.mini }) {
        Image(attachmentIcon(this.request.mime, this.request.name))
          .width(64)
          .height(64)
          .attributeModifier(
            iconTint(attachmentIcon(this.request.mime, this.request.name), $r('app.color.textSecondaryColor'))
          )
        Text(this.request.name)
          .attributeModifier(TS.bodyMedium)
          .textAlign(TextAlign.Center)
        Text(Fmt.fileSize(fs.statSync(this.path).size))
          .attributeModifier(TS.bodySmallSecondary)
      }
      .padding(Pad.large)
    }
  }

  @Builder
  page() {
    Column() {
      Row({ space: Pad.medium }) {
        TopBarButton({
          icon: $r('app.media.close'),
          dim: 18,
          label: Res.s('buttonClose'),
          action: () => mainState.stack.pop()
        })
        // Inline navigation title: centred, cut at the end when long.
        Text(this.request.name)
          .attributeModifier(TS.bodyMedium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .wordBreak(WordBreak.BREAK_ALL)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Blank()
          .width(44)
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })

      Stack() {
        this.content()
      }
      .layoutWeight(1)
      .width('100%')
      .clip(true)

      Row() {
        this.toolbarItem(Res.s('buttonShare'), () => this.share(), $r('sys.symbol.share'))
        Blank()
        this.toolbarItem(Res.s('buttonOpenKdrive'), () => appState.openLink(KDRIVE_PAGE), undefined,
          $r('app.media.kdrive_logo'))
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini + appState.bottomInset })
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.page()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
  }
}
