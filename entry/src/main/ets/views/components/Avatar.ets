import { settings } from '../../common/Settings';
import { Res } from '../../common/Res';
import { Pad } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { fileIo as fs } from '@kit.CoreFileKit';
import { Bimi, Recipient, UserProfile } from '../../api/Models';
import { MAIL_HOST } from '../../api/Api';
import { Names } from '../../common/Format';
import { appState } from '../../state/AppState';
import { mailboxStore } from '../../data/MailboxStore';

/** Downloads authenticated avatar images (BIMI logos) once and keeps them in the cache dir. */
@ObservedV2
export class AvatarCache {
  @Trace ready: Record<string, string> = {};
  private pending: Set<string> = new Set();

  path(url: string): string | undefined {
    const p = this.ready[url];
    if (p) {
      return p;
    }
    if (!appState.ctx) {
      return undefined;
    }
    const file = `${appState.ctx.cacheDir}/avatar_${Names.hash(url)}`;
    if (this.pending.has(url)) {
      return undefined;
    }
    if (fs.accessSync(file)) {
      return 'file://' + file;
    }
    this.pending.add(url);
    mailboxStore.api().download(url, file).then(() => this.set(url, file)).catch(() => {
      this.pending.delete(url);
    });
    return undefined;
  }

  private set(url: string, file: string): void {
    const r: Record<string, string> = {};
    Object.keys(this.ready).forEach((k) => r[k] = this.ready[k]);
    r[url] = 'file://' + file;
    this.ready = r;
  }
}

export const avatarCache: AvatarCache = new AvatarCache();

/** What an avatar shows (ContactConfiguration of iOS). */
export class AvatarInfo {
  initials: string = '';
  color: ResourceColor = $r('app.color.yellowColor');
  imageUrl: string = '';
  authenticated: boolean = false;
  unknown: boolean = false;

  static forRecipient(r: Recipient | undefined, bimi?: Bimi): AvatarInfo {
    const a = new AvatarInfo();
    if (!r) {
      a.unknown = true;
      return a;
    }
    const me = mailboxStore.mailbox?.email ?? '';
    const full = Names.fullName(r, me);
    a.initials = Names.initials(full);
    a.color = Names.avatarColor(r.email);
    if (r.email.toLowerCase() === me.toLowerCase()) {
      const u = mailboxStore.user;
      if (u && u.email === r.email && u.avatar) {
        a.imageUrl = AvatarInfo.realAvatar(u.avatar);
      }
    } else if (bimi && bimi.is_certified && bimi.svg_content && bimi.svg_content.length > 0) {
      a.imageUrl = `${MAIL_HOST}${bimi.svg_content}`;
      a.authenticated = true;
    }
    return a;
  }

  /**
   * The generated avatar (welcome.infomaniak.com/api/components/avatar/..) is an SVG the iOS image loader can't
   * decode, so iOS shows its own coloured initials: do the same.
   */
  static realAvatar(url?: string): string {
    if (!url || url.includes('/api/components/avatar/')) {
      return '';
    }
    return url;
  }

  static forUser(u: UserProfile): AvatarInfo {
    const a = new AvatarInfo();
    a.initials = Names.initials(u.display_name);
    a.color = Names.avatarColor(u.id);
    a.imageUrl = AvatarInfo.realAvatar(u.avatar);
    return a;
  }
}

/** AvatarView / InitialsView. */
@ComponentV2
export struct AvatarView {
  @Param info: AvatarInfo = new AvatarInfo();
  @Param dim: number = 40;

  build() {
    Stack() {
      if (this.info.unknown) {
        Circle()
          .width(this.dim)
          .height(this.dim)
          .fill($r('app.color.backgroundSecondaryColor'))
        Image($r('app.media.user'))
          .width(this.dim / 2)
          .height(this.dim / 2)
          .attributeModifier(iconTint($r('app.media.user'), $r('app.color.textSecondaryColor')))
      } else {
        Circle()
          .width(this.dim)
          .height(this.dim)
          .fill(this.info.color)
        Text(this.info.initials)
          .fontSize(this.dim * 0.5)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.backgroundSecondaryColor'))
          .maxLines(1)
        if (this.info.imageUrl.length > 0) {
          if (this.info.authenticated) {
            if (avatarCache.path(this.info.imageUrl)) {
              Image(avatarCache.path(this.info.imageUrl))
                .width(this.dim)
                .height(this.dim)
                .borderRadius(this.dim / 2)
                .objectFit(ImageFit.Cover)
            }
          } else {
            Image(this.info.imageUrl)
              .width(this.dim)
              .height(this.dim)
              .borderRadius(this.dim / 2)
              .objectFit(ImageFit.Cover)
          }
        }
      }
    }
    .width(this.dim)
    .height(this.dim)
    .clip(true)
    .accessibilityGroup(true)
    .accessibilityText(Res.s('contentDescriptionUserAvatar'))
  }
}

/** IconAvatarView: an accent circle with an icon (unknown recipient, group, address book). */
@ComponentV2
export struct IconAvatar {
  @Param icon: Resource = $r('app.media.user');
  @Param dim: number = 40;

  build() {
    Stack() {
      Image(this.icon)
        .width(this.dim - 2 * Pad.mini)
        .height(this.dim - 2 * Pad.mini)
        .fillColor($r('app.color.backgroundColor'))
        .objectFit(ImageFit.Contain)
    }
    .width(this.dim)
    .height(this.dim)
    .borderRadius(this.dim / 2)
    .backgroundColor(settings.primary())
  }
}
