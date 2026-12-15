import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

/** Access to the app's string resources by their iOS key (Localizable.strings names). */
export class Res {
  static ctx: common.UIAbilityContext | undefined = undefined;

  static mgr(): resourceManager.ResourceManager | undefined {
    return Res.ctx?.resourceManager;
  }

  /** Text content of a rawfile (UTF-8). */
  static raw(path: string): string {
    try {
      const data = Res.mgr()?.getRawFileContentSync(path);
      return data ? Res.decoder.decodeToString(data) : '';
    } catch (e) {
      return '';
    }
  }

  private static decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  /** #RRGGBB of a colour resource for the current theme. */
  static hex(c: ResourceColor): string {
    try {
      const v = Res.mgr()?.getColorSync((c as Resource).id) ?? 0;
      return '#' + (v & 0xFFFFFF).toString(16).padStart(6, '0');
    } catch (e) {
      return '#000000';
    }
  }

  /** Localized string for an iOS key, with optional %s / %d / %1$s arguments. */
  static s(key: string, ...args: (string | number)[]): string {
    const m = Res.mgr();
    if (!m) {
      return key;
    }
    try {
      let v = m.getStringByNameSync(key.replace(/[^A-Za-z0-9_]/g, '_'));
      if (args.length > 0) {
        v = Res.format(v, args);
      }
      return v;
    } catch (e) {
      hilog.warn(0x0000, 'Res', 'missing string %{public}s', key);
      return key;
    }
  }

  static p(key: string, count: number, ...args: (string | number)[]): string {
    const m = Res.mgr();
    if (!m) {
      return key;
    }
    try {
      let v = m.getIntPluralStringByNameSync(key.replace(/[^A-Za-z0-9_]/g, '_'), count);
      const all: (string | number)[] = [count];
      args.forEach((a) => all.push(a));
      return Res.format(v, all);
    } catch (e) {
      return key;
    }
  }

  static format(v: string, args: (string | number)[]): string {
    let i = 0;
    return v.replace(/%(\d+\$)?([sd@])/g, (_m: string, pos: string | undefined) => {
      let idx = i;
      if (pos) {
        idx = Number.parseInt(pos) - 1;
      } else {
        i++;
      }
      const a = args[idx];
      return a === undefined ? '' : `${a}`;
    }).replace(/%%/g, '%');
  }
}
