import { Prefs } from './Prefs';
import { Message, Recipient, Thread } from '../api/Models';
import { Res } from './Res';
import { i18n } from '@kit.LocalizationKit';

const DAY = 86400000;

function startOfDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

/** Monday-based start of the week (iOS uses the current calendar; most locales of the app start on Monday). */
function startOfWeek(d: Date): Date {
  const s = startOfDay(d);
  const dow = (s.getDay() + 6) % 7;
  return new Date(s.getTime() - dow * DAY);
}

export class Fmt {
  static parse(iso: string | undefined): Date {
    return iso ? new Date(iso) : new Date(0);
  }

  /**
   * Locale.current: the app language chosen in Settings > Language with the phone's region, else the phone's
   * locale (undefined).
   */
  static locale(): string | undefined {
    const lang = Prefs.str('appPreferredLanguage', 'default');
    if (lang === 'default') {
      return undefined;
    }
    try {
      const region = i18n.System.getSystemRegion();
      return region.length > 0 ? `${lang}-${region}` : lang;
    } catch (e) {
      return lang;
    }
  }

  /** time: .shortened, following the phone's 12/24-hour setting. */
  static is24h(): boolean {
    try {
      const v = i18n.System.is24HourClock();
      return v;
    } catch (e) {
      return false;
    }
  }

  /** Date options plus the time in the phone's 12/24-hour setting. */
  static withTime(o: Intl.DateTimeFormatOptions): Intl.DateTimeFormatOptions {
    o.hour = 'numeric';
    o.minute = '2-digit';
    if (Fmt.is24h()) {
      o.hourCycle = 'h23';
    } else {
      o.hour12 = true;
    }
    return o;
  }

  static time(d: Date): string {
    const h24 = Fmt.is24h();
    const opts: Intl.DateTimeFormatOptions = h24 ?
      { hour: 'numeric', minute: '2-digit', hourCycle: 'h23' } as Intl.DateTimeFormatOptions :
      { hour: 'numeric', minute: '2-digit', hour12: true } as Intl.DateTimeFormatOptions;
    return new Intl.DateTimeFormat(Fmt.locale(), opts).format(d);
  }

  static relative(value: number, unit: string, numeric: string = 'auto', style: string = 'long'): string {
    const opts: Intl.RelativeTimeFormatOptions = {
      numeric: numeric as 'always' | 'auto',
      style: style as 'long' | 'short' | 'narrow'
    };
    return new Intl.RelativeTimeFormat(Fmt.locale(), opts).format(value, unit as Intl.RelativeTimeFormatUnit);
  }

  /** ThreadFormatStyle .list of the iOS app. */
  static listDate(d: Date): string {
    const now = new Date();
    const today = startOfDay(now).getTime();
    const day = startOfDay(d).getTime();
    if (day === today) {
      return Fmt.time(d);
    }
    if (d.getTime() > now.getTime()) {
      // DateFormatter short/short with doesRelativeDateFormatting
      const days = Math.round((day - today) / DAY);
      if (days === 1) {
        const r = Fmt.relative(1, 'day', 'auto', 'long');
        return `${r.charAt(0).toLocaleUpperCase()}${r.substring(1)}, ${Fmt.time(d)}`;
      }
      return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({ day: 'numeric', month: 'numeric', year: '2-digit' } as
        Intl.DateTimeFormatOptions)).format(d);
    }
    if (day === today - DAY) {
      return Fmt.relative(-1, 'day', 'auto', 'long');
    }
    if (today - day < 7 * DAY) {
      return new Intl.DateTimeFormat(Fmt.locale(), { weekday: 'long' } as Intl.DateTimeFormatOptions).format(d);
    }
    if (d.getFullYear() === now.getFullYear()) {
      return new Intl.DateTimeFormat(
        Fmt.locale(),
        { day: 'numeric', month: 'short' } as Intl.DateTimeFormatOptions
      ).format(
        d
      );
    }
    return new Intl.DateTimeFormat(
      Fmt.locale(),
      { day: '2-digit', month: '2-digit', year: 'numeric' } as Intl.DateTimeFormatOptions
    ).format(
      d
    );
  }

  /** ThreadFormatStyle .header */
  static headerDate(d: Date): string {
    const now = new Date();
    const today = startOfDay(now).getTime();
    const day = startOfDay(d).getTime();
    if (day === today) {
      return Fmt.time(d);
    }
    if (day === today - DAY) {
      return Fmt.relative(-1, 'day', 'auto', 'long');
    }
    if (d.getFullYear() === now.getFullYear()) {
      return new Intl.DateTimeFormat(
        Fmt.locale(),
        { day: 'numeric', month: 'short' } as Intl.DateTimeFormatOptions
      ).format(
        d
      );
    }
    const p = (n: number) => n < 10 ? `0${n}` : `${n}`;
    return `${p(d.getDate())}/${p(d.getMonth() + 1)}/${p(d.getFullYear() % 100)}`;
  }

  /** Full date and time ("messageDetails" style). */
  static full(d: Date): string {
    return new Intl.DateTimeFormat(Fmt.locale(), {
      day: 'numeric', month: 'long', year: 'numeric'
    } as Intl.DateTimeFormatOptions).format(d) + ' ' + Fmt.time(d);
  }

  static shortDateTime(d: Date): string {
    return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
      day: 'numeric', month: 'short'
    } as Intl.DateTimeFormatOptions)).format(d);
  }

  /** Date.FormatStyle.messageHeader: day, month, year, time. */
  static messageHeader(d: Date): string {
    return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
      day: 'numeric', month: 'short', year: 'numeric'
    } as Intl.DateTimeFormatOptions)).format(d);
  }

  /** Date.FormatStyle.scheduleOption: weekday abbreviated, day, month abbreviated, time. */
  static scheduleOption(d: Date): string {
    return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
      weekday: 'short', day: 'numeric', month: 'short'
    } as Intl.DateTimeFormatOptions)).format(d);
  }

  /** Date.FormatStyle.snoozeSnackbar: weekday wide, day, month, time. */
  static snoozeSnackbar(d: Date): string {
    return new Intl.DateTimeFormat(Fmt.locale(), Fmt.withTime({
      weekday: 'long', day: 'numeric', month: 'short'
    } as Intl.DateTimeFormatOptions)).format(d);
  }

  /** ThreadListViewModel section key: today, yesterday, thisWeek, lastWeek, thisMonth or start of month millis. */
  static sectionKey(d: Date): string {
    const now = new Date();
    const today = startOfDay(now).getTime();
    const t = d.getTime();
    if (t >= today && t < today + DAY) {
      return 'today';
    }
    if (t >= today - DAY && t < today) {
      return 'yesterday';
    }
    const wk = startOfWeek(now).getTime();
    if (t >= wk && t < wk + 7 * DAY) {
      return 'thisWeek';
    }
    if (t >= wk - 7 * DAY && t < wk) {
      return 'lastWeek';
    }
    const m = new Date(now.getFullYear(), now.getMonth(), 1).getTime();
    const nm = new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime();
    if (t >= m && t < nm) {
      return 'thisMonth';
    }
    return `${new Date(d.getFullYear(), d.getMonth(), 1).getTime()}`;
  }

  static sectionTitle(key: string): string {
    switch (key) {
      case 'today':
        return Res.s('threadListSectionToday');
      case 'yesterday':
        return Res.s('messageDetailsYesterday');
      case 'thisWeek':
        return Res.s('threadListSectionThisWeek');
      case 'lastWeek':
        return Res.s('threadListSectionLastWeek');
      case 'thisMonth':
        return Res.s('threadListSectionThisMonth');
      default:
        const d = new Date(Number.parseInt(key));
        const opts: Intl.DateTimeFormatOptions = d.getFullYear() === new Date().getFullYear() ?
          { month: 'long' } as Intl.DateTimeFormatOptions :
          { month: 'long', year: 'numeric' } as Intl.DateTimeFormatOptions;
        const s = new Intl.DateTimeFormat(Fmt.locale(), opts).format(d);
        return s.charAt(0).toUpperCase() + s.slice(1);
    }
  }

  /** "now", "2 minutes ago" (RelativeFormatStyle named, middle of sentence). */
  static lastUpdate(ms: number): string {
    const diff = Math.round((ms - Date.now()) / 1000);
    if (diff > -60) {
      return Fmt.relative(0, 'second');
    }
    const minutes = Math.round(diff / 60);
    if (minutes > -60) {
      return Fmt.relative(minutes, 'minute');
    }
    const hours = Math.round(diff / 3600);
    if (hours > -24) {
      return Fmt.relative(hours, 'hour');
    }
    return Fmt.relative(Math.round(diff / 86400), 'day');
  }

  static subject(s: string | undefined): string {
    if (!s) {
      return Res.s('noSubjectTitle');
    }
    // invisible, control and bidi characters -> space (the joiner U+200D stays, emoji need it)
    return s.normalize('NFKC').replace(/[\u0000-\u001F\u007F-\u009F\u200B\u200C\u200E\u200F\u202A-\u202E\u2060-\u2069\uFEFF]/g, ' ');
  }

  static preview(m: Message | undefined): string {
    if (!m) {
      return Res.s('noBodyDescription');
    }
    if (m.encrypted) {
      return Res.s('encryptedMessageHeader');
    }
    if (m.emoji_reaction && m.from.length > 0) {
      const f = m.from[0];
      return Res.s('previewReaction', f.name ? f.name : f.email, m.emoji_reaction);
    }
    return m.preview && m.preview.length > 0 ? m.preview : Res.s('noBodyDescription');
  }

  /** ByteCountFormatStyle(.binary) of iOS: 1024-based, "kB" without decimals, 1 for MB, 2 for GB and more. */
  static fileSize(bytes: number): string {
    if (bytes < 1024) {
      return `${bytes} bytes`;
    }
    const units = ['kB', 'MB', 'GB', 'TB'];
    let v = bytes / 1024;
    let i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    const digits = i === 0 ? 0 : (i === 1 ? 1 : 2);
    const n = new Intl.NumberFormat(Fmt.locale(), { maximumFractionDigits: digits, minimumFractionDigits: 0 }).format(
      v
    );
    return `${n} ${units[i]}`;
  }
}

/** NameFormatter of InfomaniakCore. */
export class Names {
  private static clean(s: string): string {
    const r = s.replace(/[!-\/:-@\[-`{-~]/g, '');
    return r.length > 0 ? r : s;
  }

  static initials(fullName: string): string {
    const parts = fullName.split(/\s+/);
    let out = '';
    [parts[0], parts.length > 1 ? parts[1] : undefined].forEach((p) => {
      if (p) {
        const c = Array.from(Names.clean(p));
        if (c.length > 0) {
          out += c[0];
        }
      }
    });
    return out.toUpperCase();
  }

  static isEmail(s: string): boolean {
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(s);
  }

  static shortName(fullName: string): string {
    if (Names.isEmail(fullName)) {
      return fullName.split('@')[0];
    }
    return Names.clean(fullName.split(/\s+/)[0]);
  }

  /** CommonContact.fullName for a recipient in the context of the current mailbox. */
  static fullName(r: Recipient, mailboxEmail: string): string {
    if (r.email.toLowerCase() === mailboxEmail.toLowerCase()) {
      return Res.s('contactMe');
    }
    return r.name && r.name.length > 0 ? r.name : r.email;
  }

  /** Stable string hash, used to name cached avatar files. */
  static hash(s: string): number {
    let h = 0;
    for (let i = 0; i < s.length; i++) {
      h = ((h << 5) - h + s.charCodeAt(i)) | 0;
    }
    return Math.abs(h);
  }

  /**
   * NSString.hash of the iOS app (CFStringHash over UTF-16 units, 64-bit wrap-around), as a signed value.
   */
  static nsHash(s: string): bigint {
    const M = (BigInt(1) << BigInt(64)) - BigInt(1);
    const n = s.length;
    let r = BigInt(n);
    const run = (from: number, to: number) => {
      let i = from;
      const end4 = from + ((to - from) & ~3);
      while (i < end4) {
        r = (r * BigInt(67503105) +
          BigInt(s.charCodeAt(i)) * BigInt(16974593) +
          BigInt(s.charCodeAt(i + 1)) * BigInt(66049) +
          BigInt(s.charCodeAt(i + 2)) * BigInt(257) +
          BigInt(s.charCodeAt(i + 3))) & M;
        i += 4;
      }
      while (i < to) {
        r = (r * BigInt(257) + BigInt(s.charCodeAt(i))) & M;
        i++;
      }
    };
    if (n <= 96) {
      run(0, n);
    } else {
      run(0, 32);
      run(Math.floor(n / 2) - 16, Math.floor(n / 2) + 16);
      run(n - 32, n);
    }
    r = (r + ((r << BigInt(n & 31)) & M)) & M;
    if (r >= (BigInt(1) << BigInt(63))) {
      r = r - (BigInt(1) << BigInt(64));
    }
    return r;
  }

  /** Color.backgroundColor(from: hash, with: UIConstants.avatarColors): strings use NSString.hash. */
  static avatarColor(key: string | number): Resource {
    const colors: Resource[] = [$r('app.color.yellowColor'), $r('app.color.coralColor'), $r('app.color.grassColor'),
    $r('app.color.fougereColor'), $r('app.color.cobaltColor'), $r('app.color.jeanColor'), $r('app.color.tropicalColor'),
    $r('app.color.mauveColor'), $r('app.color.princeColor')];
    let idx: number;
    if (typeof key === 'number') {
      idx = Math.abs(key % colors.length);
    } else {
      const h = Names.nsHash(key as string) % BigInt(colors.length);
      idx = Math.abs(Number(h));
    }
    return colors[idx];
  }

  /** Thread.FormatStyle .from / .to */
  static threadRecipients(t: Thread, mailboxEmail: string, to: boolean): string {
    if (to) {
      if (t.to.length === 0) {
        return Res.s('unknownRecipientTitle');
      }
      return Names.fullName(t.to[0], mailboxEmail);
    }
    const list: Recipient[] = [];
    t.from.forEach((r) => {
      if (!list.some((x) => x.email === r.email && (x.name === r.name || x.email === mailboxEmail))) {
        list.push(r);
      }
    });
    if (list.length === 0) {
      return Res.s('unknownRecipientTitle');
    }
    if (list.length === 1) {
      return Names.fullName(list[0], mailboxEmail);
    }
    return list.slice(0, 5).map((r) => Names.shortName(Names.fullName(r, mailboxEmail))).join(', ');
  }
}
