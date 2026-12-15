import { http } from '@kit.NetworkKit';
import { bundleManager } from '@kit.AbilityKit';
import { Prefs } from './Prefs';
import { API_HOST, userAgent } from '../api/Api';

export type VersionStatus = 'updateIsRequired' | 'canBeUpdated' | 'isUpToDate';

interface PublishedVersion {
  tag: string;
  tag_updated_at: string;
  type: string;
  build_version: string;
  build_min_os_version: string;
}

interface VersionBody {
  min_version: string;
  published_versions: PublishedVersion[];
}

interface VersionResponse {
  result: string;
  data?: VersionBody;
}

/** App id the Infomaniak version service knows the app by (its iOS store listing). */
const APP_IDENTIFIER = 'com.infomaniak.mail';
const KEY_LAST_REQUEST = 'lastRequestVersion';

/** String.compare(_, options: .numeric): compares digit runs as numbers. */
export function compareNumeric(a: string, b: string): number {
  const re = /(\d+)|(\D+)/g;
  const pa = a.match(re) ?? [];
  const pb = b.match(re) ?? [];
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    if (i >= pa.length) {
      return -1;
    }
    if (i >= pb.length) {
      return 1;
    }
    const x = pa[i];
    const y = pb[i];
    const nx = /^\d+$/.test(x);
    const ny = /^\d+$/.test(y);
    if (nx && ny) {
      const d = parseInt(x, 10) - parseInt(y, 10);
      if (d !== 0) {
        return d < 0 ? -1 : 1;
      }
    } else if (x !== y) {
      return x < y ? -1 : 1;
    }
  }
  return 0;
}

function versionFrom(tag: string, build: string): string {
  return `${tag} - ${build}`;
}

/** "yyyy-MM-dd HH:mm:ss" (Constants.dateFormatter, local time). */
function parseDate(s: string): Date {
  const m = /^(\d+)-(\d+)-(\d+) (\d+):(\d+):(\d+)/.exec(s);
  if (!m) {
    return new Date(s);
  }
  return new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10), parseInt(m[4], 10),
    parseInt(m[5], 10), parseInt(m[6], 10));
}

/** Calendar.numberOfDaysBetween(Date(), and: tagUpdatedAt) <= -7 */
function hasBeenPublishedLongEnough(p: PublishedVersion): boolean {
  const start = new Date();
  start.setHours(0, 0, 0, 0);
  const end = parseDate(p.tag_updated_at);
  end.setHours(0, 0, 0, 0);
  return Math.round((end.getTime() - start.getTime()) / 86400000) <= -7;
}

/** Infomaniak VersionChecker.checkAppVersionStatus. */
export class VersionChecker {
  static async checkAppVersionStatus(): Promise<VersionStatus> {
    const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
    const tag = info.versionName;
    const build = `${info.versionCode}`;
    const only = 'min_version,published_versions.tag,published_versions.tag_updated_at,published_versions.type,' +
      'published_versions.build_version,published_versions.build_min_os_version';
    const url = `${API_HOST}/1/app-information/versions/apple-store/ios/${APP_IDENTIFIER}?only=${encodeURIComponent(
      only
    )}`;
    const req = http.createHttp();
    try {
      const res = await req.request(url, {
        method: http.RequestMethod.GET,
        header: { 'User-Agent': userAgent() },
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 30000,
        readTimeout: 30000
      });
      const body = JSON.parse(res.result as string) as VersionResponse;
      const version = body.data;
      if (!version) {
        return 'isUpToDate';
      }
      const latest = version.published_versions.find((p) => p.type === 'production');
      if (!latest) {
        return 'isUpToDate';
      }
      // isOSSupported compares build_min_os_version with the iOS version: it has no meaning on HarmonyOS.
      // isAppOutdated
      if (compareNumeric(version.min_version, latest.tag) < 0 && compareNumeric(tag, version.min_version) < 0) {
        return 'updateIsRequired';
      }
      const current = versionFrom(tag, build);
      const latestVersion = versionFrom(latest.tag, latest.build_version);
      const canBeUpdated = compareNumeric(current, latestVersion) < 0;
      const counterValid = Prefs.num('appLaunchCounter', 0) % 10 === 0;
      const isDifferent = latestVersion !== Prefs.str(KEY_LAST_REQUEST, '') && hasBeenPublishedLongEnough(latest);
      if (canBeUpdated && (counterValid || isDifferent)) {
        Prefs.set(KEY_LAST_REQUEST, latestVersion);
        return 'canBeUpdated';
      }
      return 'isUpToDate';
    } finally {
      req.destroy();
    }
  }
}
