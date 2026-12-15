import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { http } from '@kit.NetworkKit';
import { ApiToken } from './TokenStore';

export const CLIENT_ID = 'E90BC22D-67A8-452C-BE93-28DA33588CA4';
export const LOGIN_URL = 'https://login.infomaniak.com';
export const REDIRECT_URI = 'com.infomaniak.mail://oauth2redirect';

export class LoginError extends Error {
  code: string;

  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

/** InfomaniakLogin equivalent: PKCE authorization-code flow against login.infomaniak.com. */
export class Auth {
  static verifier: string = '';

  private static b64url(bytes: Uint8Array): string {
    return new util.Base64Helper().encodeToStringSync(bytes)
      .replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '').trim();
  }

  static authorizeUrl(): string {
    const rnd = cryptoFramework.createRandom().generateRandomSync(32);
    Auth.verifier = Auth.b64url(rnd.data);
    const md = cryptoFramework.createMd('SHA256');
    md.updateSync({ data: new util.TextEncoder().encodeInto(Auth.verifier) });
    const challenge = Auth.b64url(md.digestSync().data);
    const q = [
      ['response_type', 'code'],
      ['client_id', CLIENT_ID],
      ['redirect_uri', REDIRECT_URI],
      ['code_challenge_method', 'S256'],
      ['code_challenge', challenge],
      ['hide_create_account', '']
    ];
    return `${LOGIN_URL}/authorize?` + q.map((kv) => `${kv[0]}=${encodeURIComponent(kv[1])}`).join('&');
  }

  private static form(params: string[][]): string {
    return params.map((kv) => `${encodeURIComponent(kv[0])}=${encodeURIComponent(kv[1])}`).join('&');
  }

  private static async tokenRequest(body: string): Promise<ApiToken> {
    const req = http.createHttp();
    try {
      const res = await req.request(`${LOGIN_URL}/token`, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/x-www-form-urlencoded' } as Record<string, string>,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 30000,
        readTimeout: 30000
      });
      const text = res.result as string;
      if (res.responseCode < 200 || res.responseCode >= 300) {
        throw new LoginError(`${res.responseCode}`, text);
      }
      const t = JSON.parse(text) as ApiToken;
      if (typeof t.user_id === 'string') {
        t.user_id = Number.parseInt(t.user_id as string);
      }
      if (t.expires_in) {
        t.expirationDate = Date.now() + t.expires_in * 1000;
      }
      return t;
    } finally {
      req.destroy();
    }
  }

  static exchange(code: string): Promise<ApiToken> {
    return Auth.tokenRequest(Auth.form([
      ['grant_type', 'authorization_code'],
      ['client_id', CLIENT_ID],
      ['code', code],
      ['code_verifier', Auth.verifier],
      ['redirect_uri', REDIRECT_URI]
    ]));
  }

  static refresh(token: ApiToken): Promise<ApiToken> {
    return Auth.tokenRequest(Auth.form([
      ['grant_type', 'refresh_token'],
      ['client_id', CLIENT_ID],
      ['refresh_token', token.refresh_token ?? ''],
      ['duration', 'infinite']
    ]));
  }

  static async logout(token: ApiToken): Promise<void> {
    const req = http.createHttp();
    try {
      await req.request(`${LOGIN_URL}/token`, {
        method: http.RequestMethod.DELETE,
        header: { 'Authorization': `Bearer ${token.access_token}` } as Record<string, string>
      });
    } catch (e) {
      // ignored like on iOS
    } finally {
      req.destroy();
    }
  }
}
