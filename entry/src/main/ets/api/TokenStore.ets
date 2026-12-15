import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

export interface ApiToken {
  access_token: string;
  refresh_token?: string;
  scope: string;
  token_type: string;
  user_id: number;
  expires_in?: number;
  /** epoch ms */
  expirationDate?: number;
}

/** Keychain equivalent: the tokens of every account, kept in the Asset Store. */
export class TokenStore {
  private static ALIAS = 'com.infomaniak.mail.tokens';
  private static cache: ApiToken[] | undefined = undefined;

  private static enc(s: string): Uint8Array {
    return new util.TextEncoder().encodeInto(s);
  }

  private static dec(b: Uint8Array): string {
    return util.TextDecoder.create('utf-8').decodeToString(b);
  }

  static all(): ApiToken[] {
    if (TokenStore.cache) {
      return TokenStore.cache;
    }
    const q: asset.AssetMap = new Map();
    q.set(asset.Tag.ALIAS, TokenStore.enc(TokenStore.ALIAS));
    q.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const res = asset.querySync(q);
      if (res.length > 0) {
        const secret = res[0].get(asset.Tag.SECRET) as Uint8Array;
        TokenStore.cache = JSON.parse(TokenStore.dec(secret)) as ApiToken[];
        return TokenStore.cache;
      }
    } catch (e) {
      hilog.info(0x0000, 'TokenStore', 'no tokens: %{public}s', JSON.stringify(e));
    }
    TokenStore.cache = [];
    return TokenStore.cache;
  }

  private static save(tokens: ApiToken[]): void {
    TokenStore.cache = tokens;
    const secret = TokenStore.enc(JSON.stringify(tokens));
    const q: asset.AssetMap = new Map();
    q.set(asset.Tag.ALIAS, TokenStore.enc(TokenStore.ALIAS));
    try {
      const upd: asset.AssetMap = new Map();
      upd.set(asset.Tag.SECRET, secret);
      asset.updateSync(q, upd);
    } catch (e) {
      try {
        const a: asset.AssetMap = new Map();
        a.set(asset.Tag.ALIAS, TokenStore.enc(TokenStore.ALIAS));
        a.set(asset.Tag.SECRET, secret);
        a.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
        asset.addSync(a);
      } catch (e2) {
        hilog.error(0x0000, 'TokenStore', 'save failed %{public}s', JSON.stringify(e2));
      }
    }
  }

  static tokenFor(userId: number): ApiToken | undefined {
    return TokenStore.all().find((t) => t.user_id === userId);
  }

  static add(token: ApiToken): void {
    const list = TokenStore.all().filter((t) => t.user_id !== token.user_id);
    list.push(token);
    TokenStore.save(list);
  }

  static remove(userId: number): void {
    TokenStore.save(TokenStore.all().filter((t) => t.user_id !== userId));
  }
}
