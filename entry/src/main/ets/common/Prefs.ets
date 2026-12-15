import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/** UserDefaults.shared equivalent: one preferences file with the iOS keys. */
export class Prefs {
  private static store: preferences.Preferences | undefined = undefined;

  static init(ctx: common.Context): void {
    Prefs.store = preferences.getPreferencesSync(ctx, { name: 'group.com.infomaniak' } as preferences.Options);
  }

  static has(key: string): boolean {
    return Prefs.store?.hasSync(key) ?? false;
  }

  static str(key: string, def: string): string {
    const v = Prefs.store?.getSync(key, def);
    return typeof v === 'string' ? v : def;
  }

  static num(key: string, def: number): number {
    const v = Prefs.store?.getSync(key, def);
    return typeof v === 'number' ? v : def;
  }

  static bool(key: string, def: boolean): boolean {
    const v = Prefs.store?.getSync(key, def);
    return typeof v === 'boolean' ? v : def;
  }

  static set(key: string, value: string | number | boolean): void {
    if (!Prefs.store) {
      return;
    }
    Prefs.store.putSync(key, value);
    Prefs.store.flush();
  }

  static remove(key: string): void {
    if (!Prefs.store) {
      return;
    }
    Prefs.store.deleteSync(key);
    Prefs.store.flush();
  }
}
