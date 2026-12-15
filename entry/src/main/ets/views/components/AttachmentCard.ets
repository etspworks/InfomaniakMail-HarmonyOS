import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';

const EXT: Record<string, string> = {
  'pdf': 'pdf', 'ics': 'ics', 'ical': 'ics', 'vcf': 'vcard', 'vcard': 'vcard',
  'png': 'image', 'jpg': 'image', 'jpeg': 'image', 'gif': 'image', 'heic': 'image', 'webp': 'image', 'bmp': 'image',
  'svg': 'image', 'tif': 'image', 'tiff': 'image',
  'mp3': 'audio', 'wav': 'audio', 'm4a': 'audio', 'aac': 'audio', 'ogg': 'audio', 'flac': 'audio',
  'mp4': 'video', 'mov': 'video', 'avi': 'video', 'mkv': 'video', 'webm': 'video', 'm4v': 'video',
  'xls': 'grid', 'xlsx': 'grid', 'xlsm': 'grid', 'ods': 'grid', 'csv': 'grid', 'numbers': 'grid',
  'ppt': 'point', 'pptx': 'point', 'odp': 'point', 'key': 'point',
  'js': 'code', 'ts': 'code', 'html': 'code', 'htm': 'code', 'json': 'code', 'xml': 'code', 'swift': 'code',
  'c': 'code', 'cpp': 'code', 'h': 'code', 'java': 'code', 'py': 'code', 'css': 'code', 'sh': 'code', 'kt': 'code',
  'txt': 'doc', 'rtf': 'doc', 'doc': 'doc', 'docx': 'doc', 'docm': 'doc', 'odt': 'doc', 'pages': 'doc', 'md': 'doc',
  'zip': 'archive', 'rar': 'archive', '7z': 'archive', 'tar': 'archive', 'gz': 'archive', 'bz2': 'archive',
  'ttf': 'font', 'otf': 'font', 'woff': 'font', 'woff2': 'font'
};

/** AttachmentHelper.icon of the iOS app (by MIME type, then by file extension). */
export function attachmentIcon(mime: string, name: string): Resource {
  const m = (mime ?? '').toLowerCase();
  let kind = '';
  if (m.includes('pdf')) {
    kind = 'pdf';
  } else if (m.includes('calendar')) {
    kind = 'ics';
  } else if (m.includes('vcard')) {
    kind = 'vcard';
  } else if (m.startsWith('image/')) {
    kind = 'image';
  } else if (m.startsWith('audio/')) {
    kind = 'audio';
  } else if (m.startsWith('video/')) {
    kind = 'video';
  } else {
    const dot = name.lastIndexOf('.');
    kind = dot >= 0 ? (EXT[name.substring(dot + 1).toLowerCase()] ?? '') : '';
    if (!kind && m.startsWith('text/')) {
      kind = 'doc';
    }
  }
  switch (kind) {
    case 'pdf':
      return $r('app.media.pdf_file');
    case 'ics':
      return $r('app.media.ics_file');
    case 'vcard':
      return $r('app.media.vcard_file');
    case 'image':
      return $r('app.media.image_file');
    case 'audio':
      return $r('app.media.audio_file');
    case 'video':
      return $r('app.media.video_file');
    case 'grid':
      return $r('app.media.grid_file');
    case 'point':
      return $r('app.media.point_file');
    case 'code':
      return $r('app.media.code_file');
    case 'doc':
      return $r('app.media.doc_file');
    case 'archive':
      return $r('app.media.archive_file');
    case 'font':
      return $r('app.media.font_file');
    default:
      return $r('app.media.unknown_file');
  }
}

@Builder
  function noAccessory() {
}

/** AttachmentView of the iOS app: icon, name (middle-truncated), subtitle, optional accessory, thin rounded border. */
@ComponentV2
export struct AttachmentCard {
  @Param title: string = '';
  @Param subtitle: string = '';
  @Param mime: string = '';
  @Param progress: number = 1;
  @Param subtitleError: boolean = false;
  /** Download: a circular progress in place of the icon (AttachmentView); upload: a bar. */
  @Param circular: boolean = false;
  /** Width of the accessory (0: none), so the name column stops at the iOS 200 pt content width. */
  @Param accessoryWidth: number = 0;
  @BuilderParam accessory: () => void = noAccessory;

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Row({ space: Pad.mini }) {
        if (this.circular && this.progress >= 0 && this.progress < 1) {
          Progress({ value: Math.max(this.progress, 0.02) * 100, total: 100, type: ProgressType.Ring })
            .width(16)
            .height(16)
            .margin(4)
            .color(settings.primary())
            .backgroundColor('#1A808080')
            .style({ strokeWidth: 3 })
        } else {
          // Coloured file icons (original rendering of the iOS assets).
          Image(attachmentIcon(this.mime, this.title))
            .width(24)
            .height(24)
        }
        Column() {
          Text(this.title)
            .attributeModifier(TS.bodySmall)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .ellipsisMode(EllipsisMode.CENTER)
          Text(this.subtitle)
            .attributeModifier(this.subtitleError ? TS.labelError : TS.labelSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        // Hugs the name like the iOS HStack; .frame(maxWidth: 200) for icon + spacing + texts (+ accessory).
        .constraintSize({
          maxWidth: 200 - 24 - Pad.mini - (this.accessoryWidth > 0 ? this.accessoryWidth + Pad.mini : 0)
        })
        this.accessory()
      }
      .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
      if (!this.circular && this.progress < 1) {
        Progress({ value: this.progress * 100, total: 100, type: ProgressType.Linear })
          .width('100%')
          .height(2)
          .color($r('app.color.textSecondaryColor'))
      }
    }
    .borderWidth(1)
    .borderColor($r('app.color.elementsColor'))
    .borderRadius(6)
    .clip(true)
  }
}
