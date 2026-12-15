import { Res } from './Res';
import { appState } from '../state/AppState';

const cache: Map<string, ColorFilter> = new Map();

function argbOf(c: ResourceColor): number {
  if (typeof c === 'number') {
    return c as number;
  }
  if (typeof c === 'string') {
    let h = (c as string).replace('#', '');
    if (h.length === 6) {
      h = 'FF' + h;
    }
    return Number.parseInt(h, 16);
  }
  if (typeof c === 'object' && (c as Resource).id !== undefined) {
    try {
      return Res.ctx!.resourceManager.getColorSync((c as Resource).id);
    } catch (e) {
      return 0xFF000000;
    }
  }
  return 0xFF000000;
}

/**
 * Tints a monochrome image (SVG icons of the iOS asset catalog) while keeping its alpha, like a template image.
 * Image.fillColor fills closed paths of stroke-only SVGs, so a colour filter is used instead.
 */
export function tint(c: ResourceColor): ColorFilter {
  const key = `${typeof c === 'object' ? (c as Resource).id : c}_${appState.darkMode}`;
  const hit = cache.get(key);
  if (hit) {
    return hit;
  }
  const argb = argbOf(c);
  const a = ((argb >>> 24) & 255) / 255;
  const r = ((argb >>> 16) & 255) / 255;
  const g = ((argb >>> 8) & 255) / 255;
  const b = (argb & 255) / 255;
  const f = new ColorFilter([0, 0, 0, 0, r, 0, 0, 0, 0, g, 0, 0, 0, 0, b, 0, 0, 0, a, 0]);
  cache.set(key, f);
  return f;
}

/** SVG icons drawn with strokes: fillColor would fill their shapes. */
const STROKE_ICONS: Set<number> = new Set<number>([
  $r('app.media.ai_illustration').id,
  $r('app.media.alarm_clock_thick').id,
  $r('app.media.authorization_contact').id,
  $r('app.media.authorization_notification').id,
  $r('app.media.bin').id,
  $r('app.media.briefcase').id,
  $r('app.media.checklist').id,
  $r('app.media.circle_cross').id,
  $r('app.media.clock_thick').id,
  $r('app.media.cloud_slash').id,
  $r('app.media.color_blue').id,
  $r('app.media.color_pink').id,
  $r('app.media.contact_card_blue').id,
  $r('app.media.contact_card_pink').id,
  $r('app.media.create_account_blue').id,
  $r('app.media.create_account_pink').id,
  $r('app.media.document_signature_pencil_bulb_blue').id,
  $r('app.media.document_signature_pencil_bulb_pink').id,
  $r('app.media.document_stars_rocket').id,
  $r('app.media.double_arrows_synchronize').id,
  $r('app.media.email_action_share').id,
  $r('app.media.email_forward_filled').id,
  $r('app.media.empty_state_folder').id,
  $r('app.media.empty_state_inbox').id,
  $r('app.media.empty_state_no_network').id,
  $r('app.media.empty_state_search_blue').id,
  $r('app.media.empty_state_search_pink').id,
  $r('app.media.empty_state_thread').id,
  $r('app.media.empty_state_trash').id,
  $r('app.media.encrypt_envelop').id,
  $r('app.media.envelope').id,
  $r('app.media.envelope_open').id,
  $r('app.media.face_slightly_smiling_circle_plus').id,
  $r('app.media.folder_open').id,
  $r('app.media.folder_open_star').id,
  $r('app.media.info').id,
  $r('app.media.laboratory_flask').id,
  $r('app.media.lock').id,
  $r('app.media.logout').id,
  $r('app.media.mailbox_blue').id,
  $r('app.media.mailbox_error').id,
  $r('app.media.mailbox_pink').id,
  $r('app.media.moon').id,
  $r('app.media.password_generate').id,
  $r('app.media.pencil').id,
  $r('app.media.plus_circle').id,
  $r('app.media.smiley').id,
  $r('app.media.social_media').id,
  $r('app.media.spam').id,
  $r('app.media.sun_horizon').id,
  $r('app.media.sync_illustration').id,
  $r('app.media.theme_dark').id,
  $r('app.media.theme_light').id,
  $r('app.media.theme_tel').id,
  $r('app.media.translate').id,
  $r('app.media.update_required').id,
  $r('app.media.upgrade_mail_premium').id,
  $r('app.media.view_in_light').id
]);

/** Template-image tint for an icon: fillColor for filled SVGs, a colour filter for stroked ones. */
export class IconTint implements AttributeModifier<ImageAttribute> {
  res: ResourceStr | PixelMap | DrawableDescriptor | undefined;
  color: ResourceColor;

  constructor(res: ResourceStr | PixelMap | DrawableDescriptor | undefined, color: ResourceColor) {
    this.res = res;
    this.color = color;
  }

  applyNormalAttribute(a: ImageAttribute): void {
    const r = this.res as Resource;
    if (r && typeof r === 'object' && r.id !== undefined && STROKE_ICONS.has(r.id)) {
      a.colorFilter(tint(this.color));
    } else {
      a.fillColor(this.color);
    }
  }
}

export function iconTint(res: ResourceStr | PixelMap | DrawableDescriptor | undefined, color: ResourceColor): IconTint {
  return new IconTint(res, color);
}
