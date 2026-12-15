import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { Prefs } from './Prefs';

/** App-wide settings (UserDefaults.shared on iOS), observable by the UI. */
@ObservedV2
export class AppSettings {
  @Trace accentColor: string = 'pink';
  @Trace theme: string = 'system';
  @Trace threadDensity: string = 'large';
  @Trace externalContent: string = 'always';
  @Trace swipeLeading: string = 'none';
  @Trace swipeFullLeading: string = 'markAsRead';
  @Trace swipeTrailing: string = 'swipeQuickAction';
  @Trace swipeFullTrailing: string = 'delete';
  @Trace cancelDelay: number = 10;
  @Trace forwardMode: string = 'inline';
  @Trace includeOriginalInReply: boolean = false;
  @Trace acknowledgement: boolean = false;
  @Trace threadMode: string = 'conversation';
  @Trace autoAdvance: string = 'listOfThread';
  @Trace appLock: boolean = false;
  @Trace shouldAdaptMailToDarkMode: boolean = false;

  load(): void {
    this.accentColor = Prefs.str('accentColor', 'pink');
    this.theme = Prefs.str('theme', 'system');
    this.threadDensity = Prefs.str('threadDensity', 'large');
    this.externalContent = Prefs.str('externalContent', 'always');
    this.swipeLeading = Prefs.str('swipeShortRight', 'none');
    this.swipeFullLeading = Prefs.str('swipeLongRight', 'markAsRead');
    this.swipeTrailing = Prefs.str('swipeShortLeft', 'swipeQuickAction');
    this.swipeFullTrailing = Prefs.str('swipeLongLeft', 'delete');
    this.cancelDelay = Prefs.num('cancelDelay', 10);
    this.forwardMode = Prefs.str('forwardMode', 'inline');
    this.includeOriginalInReply = Prefs.bool('includeOriginalInReply', false);
    this.acknowledgement = Prefs.bool('acknowledgement', false);
    this.threadMode = Prefs.str('threadMode', 'conversation');
    this.autoAdvance = Prefs.str('autoAdvance', 'listOfThread');
    this.appLock = Prefs.bool('appLock', false);
    this.shouldAdaptMailToDarkMode = Prefs.bool('shouldAdaptMailToDarkMode', false);
  }

  /** Writes a setting (UserDefaults keys of the iOS app) and updates the observed value. */
  update(key: string, v: string | number | boolean): void {
    Prefs.set(key, v);
    switch (key) {
      case 'theme':
        this.theme = v as string;
        break;
      case 'threadDensity':
        this.threadDensity = v as string;
        break;
      case 'externalContent':
        this.externalContent = v as string;
        break;
      case 'swipeShortRight':
        this.swipeLeading = v as string;
        break;
      case 'swipeLongRight':
        this.swipeFullLeading = v as string;
        break;
      case 'swipeShortLeft':
        this.swipeTrailing = v as string;
        break;
      case 'swipeLongLeft':
        this.swipeFullTrailing = v as string;
        break;
      case 'cancelDelay':
        this.cancelDelay = v as number;
        break;
      case 'threadMode':
        this.threadMode = v as string;
        break;
      case 'autoAdvance':
        this.autoAdvance = v as string;
        break;
      case 'appLock':
        this.appLock = v as boolean;
        break;
      case 'acknowledgement':
        this.acknowledgement = v as boolean;
        break;
      case 'shouldAdaptMailToDarkMode':
        this.shouldAdaptMailToDarkMode = v as boolean;
        break;
      case 'accentColor':
        this.accentColor = v as string;
        break;
      default:
        break;
    }
  }

  /** Theme.interfaceStyle applied to the whole app. */
  applyTheme(ctx: common.UIAbilityContext | undefined): void {
    const mode = this.theme === 'light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT :
      (this.theme === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK :
        ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    try {
      ctx?.getApplicationContext().setColorMode(mode);
    } catch (e) {
    }
  }

  setAccent(v: string): void {
    this.accentColor = v;
    Prefs.set('accentColor', v);
  }

  isPink(): boolean {
    return this.accentColor !== 'blue';
  }

  primary(): ResourceColor {
    return this.isPink() ? $r('app.color.primaryPinkColor') : $r('app.color.primaryBlueColor');
  }

  secondary(): ResourceColor {
    return this.isPink() ? $r('app.color.secondaryPinkColor') : $r('app.color.secondaryBlueColor');
  }

  onAccent(): ResourceColor {
    return this.isPink() ? $r('app.color.onAccentPinkColor') : $r('app.color.onAccentBlueColor');
  }

  navBar(): ResourceColor {
    return this.isPink() ? $r('app.color.backgroundPinkNavBarColor') : $r('app.color.backgroundBlueNavBarColor');
  }

  snackbarAction(): ResourceColor {
    return this.isPink() ? $r('app.color.snackbarActionPinkColor') : $r('app.color.snackbarActionBlueColor');
  }
}

export const settings: AppSettings = new AppSettings();
