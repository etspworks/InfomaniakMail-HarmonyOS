import { i18n } from '@kit.LocalizationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Want } from '@kit.AbilityKit';
import { Prefs } from './Prefs';
import { appState } from '../state/AppState';

const KEY = 'appPreferredLanguage';

/**
 * The app's own language (iOS: Settings app > Infomaniak Mail > Language, which relaunches the app).
 * 'default' follows the system language; an unsupported system language falls back to the base (English) texts.
 */
export class AppLanguage {
  /** The localizations of the app (Mail/Localizable/*.lproj), English first. */
  static readonly TAGS: string[] = ['en', 'da', 'de', 'el', 'es', 'fi', 'fr', 'it', 'nb', 'nl', 'pl', 'pt', 'sv'];

  static current(): string {
    return Prefs.str(KEY, 'default');
  }

  /** The language's own name (as the iOS language list shows it). */
  static nameOf(tag: string): string {
    try {
      const n = i18n.System.getDisplayLanguage(tag, tag, true);
      return n.length > 0 ? n.charAt(0).toLocaleUpperCase(tag) + n.substring(1) : tag;
    } catch (e) {
      return tag;
    }
  }

  static apply(tag: string): void {
    if (tag === AppLanguage.current()) {
      return;
    }
    try {
      i18n.System.setAppPreferredLanguage(tag);
    } catch (e) {
      hilog.error(0x0000, 'AppLanguage', 'setAppPreferredLanguage failed %{public}s', JSON.stringify(e));
      return;
    }
    Prefs.set(KEY, tag);
    // Like iOS, the app starts again in the new language.
    const ctx = appState.ctx;
    if (!ctx) {
      return;
    }
    const want: Want = { bundleName: ctx.abilityInfo.bundleName, abilityName: 'EntryAbility' };
    setTimeout(() => {
      try {
        ctx.getApplicationContext().restartApp(want);
      } catch (e) {
        hilog.error(0x0000, 'AppLanguage', 'restartApp failed %{public}s', JSON.stringify(e as BusinessError));
      }
    }, 300);
  }
}
