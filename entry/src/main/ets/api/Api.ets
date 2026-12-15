import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { ApiToken, TokenStore } from './TokenStore';
import { Auth, LoginError } from './Auth';
import { Res } from '../common/Res';

export const MAIL_HOST = 'https://mail.infomaniak.com';
export const API_HOST = 'https://api.infomaniak.com';
export const MAIL_API = `${MAIL_HOST}/api`;
const PATCH_METHOD: http.RequestMethod = 'PATCH' as http.RequestMethod;

const ERROR_STRINGS: Record<string, string> = {
  'mail__message_not_found': 'errorMessageNotFound',
  'max_token_reached': 'aiErrorMaxTokenReached',
  'too_many_request': 'aiErrorTooManyRequests',
  'send__server_rate_limit_exceeded': 'errorSendLimitExceeded',
  'mail__message_not_snoozed': 'errorMessageNotSnoozed',
  'emoji_reaction__folder_not_allowed_draft': 'errorEmojiReactionFolderNotAllowedDraft',
  'emoji_reaction__folder_not_allowed_scheduled_draft': 'errorEmojiReactionFolderNotAllowedScheduledDraft',
  'emoji_reaction__folder_not_allowed_spam': 'errorEmojiReactionFolderNotAllowedSpam',
  'emoji_reaction__folder_not_allowed_scheduled_trash': 'errorEmojiReactionFolderNotAllowedTrash',
  'emoji_reaction__message_in_reply_to_not_allowed': 'errorEmojiReactionMessageInReplyToNotAllowed',
  'emoji_reaction__message_in_reply_to_not_valid': 'errorEmojiReactionMessageInReplyToNotValid',
  'emoji_reaction__message_in_reply_to_encrypted': 'errorEmojiReactionMessageInReplyEncrypted',
  'emoji_reaction__max_recipient': 'errorEmojiReactionMaxRecipient',
  'emoji_reaction__recipient_not_allowed': 'errorEmojiReactionRecipientNotAllowed',
  'emoji_reaction__max_reaction_reached': 'errorEmojiReactionMaxReactionReached',
  'emoji_reaction__already_used': 'errorEmojiReactionAlreadyUsed',
  'translation__target_same_as_source': 'translationTargetSameAsSource',
  'folder__destination_already_exists': 'errorNewFolderAlreadyExists',
  'folder__not_exists': 'errorFolderNotFound',
  'draft__to_many_recipients': 'tooManyRecipients',
  'draft__need_at_least_one_recipient_to_be_sent': 'errorAtLeastOneRecipient',
  'draft__cannot_modify_scheduled_or_already_sent_message': 'errorEditScheduledMessage',
  'send__server_refused_all_recipients': 'errorRefusedRecipients',
  'message__cannot_send_message': 'snackbarAdminDisabledMessageSending',
  'mail__message_snooze_already_scheduled': 'errorMessageSnoozeAlreadyScheduled',
  'mail__message_max_number_of_scheduled_snooze_reached': 'errorMaxNumberOfScheduledSnoozeReached',
  'mail__message_cannot_be_snooze': 'errorMessageCannotBeSnoozed'
};

export class MailError extends Error {
  code: string;
  httpStatus: number;

  constructor(code: string, httpStatus: number = 0) {
    super(code);
    this.code = code;
    this.httpStatus = httpStatus;
  }

  localized(): string {
    if (this.code === 'noConnection') {
      return Res.s('noConnection');
    }
    const key = ERROR_STRINGS[this.code];
    return key ? Res.s(key) : Res.s('errorUnknown');
  }
}

export interface ApiErrorBody {
  code: string;
  description?: string;
}

export interface ApiResponse<T> {
  result: string;
  data?: T;
  error?: ApiErrorBody;
  total?: number;
  pages?: number;
  page?: number;
  has_more?: boolean;
  cursor?: string;
}

export interface TokenListener {
  onTokenRefreshed: (t: ApiToken) => void;
  onRefreshFailed: (t: ApiToken) => void;
}

export function userAgent(): string {
  return `com.infomaniak.mail/1.24.0-1 (${deviceInfo.productModel}; HarmonyOS ${deviceInfo.osFullName}; arm64)`;
}

/** MailApiFetcher equivalent: authenticated JSON requests with token refresh. */
export class Api {
  token: ApiToken;
  listener: TokenListener | undefined;
  private refreshing: Promise<ApiToken> | undefined = undefined;

  constructor(token: ApiToken, listener?: TokenListener) {
    this.token = token;
    this.listener = listener;
  }

  private async ensureFresh(): Promise<void> {
    const exp = this.token.expirationDate ?? 0;
    if (exp > 0 && exp - Date.now() < 60000 && this.token.refresh_token) {
      await this.doRefresh();
    }
  }

  private async doRefresh(): Promise<ApiToken> {
    if (!this.refreshing) {
      const old = this.token;
      this.refreshing = Auth.refresh(old).then((t: ApiToken) => {
        this.token = t;
        TokenStore.add(t);
        this.listener?.onTokenRefreshed(t);
        return t;
      }).catch((e: Error) => {
        hilog.error(0x0000, 'Api', 'refresh failed %{private}s', e.message);
        // ApiFetcher refreshToken: only a rejected refresh token (invalid_grant) disconnects the account, not a
        // network failure.
        if (e instanceof LoginError &&
          (e.code === '400' || e.code === '401') &&
          e.message.indexOf('invalid_grant') >= 0) {
          this.listener?.onRefreshFailed(old);
        }
        throw new MailError('noToken', 401);
      }).finally(() => {
        this.refreshing = undefined;
      });
    }
    return this.refreshing;
  }

  async raw(url: string, method: http.RequestMethod, body?: string | Object | ArrayBuffer,
    extraHeaders?: Record<string, string>, retry: boolean = true, timeout: number = 60000): Promise<http.HttpResponse> {
    await this.ensureFresh();
    const req = http.createHttp();
    const header: Record<string, string> = {
      'Authorization': `Bearer ${this.token.access_token}`,
      'User-Agent': userAgent(),
      'X-Date-Format': 'iso-8601'
    };
    if (body !== undefined && !(body instanceof ArrayBuffer)) {
      header['Content-Type'] = 'application/json';
    }
    if (extraHeaders) {
      Object.keys(extraHeaders).forEach((k) => header[k] = extraHeaders[k]);
    }
    let res: http.HttpResponse;
    try {
      res = await req.request(url, {
        method: method,
        header: header,
        extraData: body === undefined ?
          undefined :
          (typeof body === 'string' || body instanceof ArrayBuffer ? body : JSON.stringify(body)),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 30000,
        readTimeout: timeout,
        usingCache: false
      });
    } catch (e) {
      hilog.error(0x0000, 'Api', 'network %{private}s %{public}s', url, JSON.stringify(e));
      throw new MailError('noConnection');
    } finally {
      req.destroy();
    }
    if (res.responseCode === 401 && retry && this.token.refresh_token) {
      await this.doRefresh();
      return this.raw(url, method, body, extraHeaders, false, timeout);
    }
    return res;
  }

  async full<T>(url: string, method: http.RequestMethod = http.RequestMethod.GET, body?: string | Object | ArrayBuffer,
    extraHeaders?: Record<string, string>, timeout: number = 60000): Promise<ApiResponse<T>> {
    const res = await this.raw(url, method, body, extraHeaders, true, timeout);
    const text = res.result as string;
    let parsed: ApiResponse<T> | undefined = undefined;
    try {
      parsed = JSON.parse(text) as ApiResponse<T>;
    } catch (e) {
      parsed = undefined;
    }
    if (!parsed || parsed.result !== 'success') {
      const code = parsed?.error?.code ?? (res.responseCode >= 500 ? 'unexpected_error' : 'unknownError');
      hilog.error(0x0000, 'Api', '%{private}s %{public}d %{private}s', url, res.responseCode, text.substring(0, 400));
      throw new MailError(code, res.responseCode);
    }
    return parsed;
  }

  async get<T>(url: string): Promise<T> {
    return (await this.full<T>(url)).data as T;
  }

  async post<T>(url: string, body?: Object | string): Promise<T> {
    return (await this.full<T>(url, http.RequestMethod.POST, body ?? '{}')).data as T;
  }

  async put<T>(url: string, body?: Object | string): Promise<T> {
    return (await this.full<T>(url, http.RequestMethod.PUT, body ?? '{}')).data as T;
  }

  async patch<T>(url: string, body?: Object | string): Promise<T> {
    return (await this.full<T>(url, PATCH_METHOD, body ?? '{}')).data as T;
  }

  async del<T>(url: string): Promise<T> {
    return (await this.full<T>(url, http.RequestMethod.DELETE)).data as T;
  }

  /**
   * Streams a resource to a file with its progress (0..1); the file only appears once complete.
   * Returns the file name the server suggests (content-disposition), or ''.
   */
  async downloadStream(url: string, path: string, onProgress?: (p: number) => void): Promise<string> {
    await this.ensureFresh();
    const req = http.createHttp();
    const part = `${path}.part`;
    const f = fs.openSync(part, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    let open = true;
    let suggested = '';
    try {
      req.on('dataReceive', (data: ArrayBuffer) => {
        fs.writeSync(f.fd, data);
      });
      req.on('dataReceiveProgress', (info: http.DataReceiveProgressInfo) => {
        if (onProgress && info.totalSize > 0) {
          onProgress(Math.min(1, info.receiveSize / info.totalSize));
        }
      });
      req.on('headersReceive', (h: Object) => {
        const rec = h as Record<string, string>;
        const cd = rec['content-disposition'] ?? rec['Content-Disposition'] ?? '';
        const m = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(cd);
        if (m) {
          try {
            suggested = decodeURIComponent(m[1]);
          } catch (e) {
            suggested = m[1];
          }
        }
      });
      const code = await req.requestInStream(url, {
        method: http.RequestMethod.GET,
        header: {
          'Authorization': `Bearer ${this.token.access_token}`,
          'User-Agent': userAgent()
        } as Record<string, string>,
        readTimeout: 120000,
        connectTimeout: 30000
      });
      fs.closeSync(f);
      open = false;
      if (code < 200 || code >= 300) {
        throw new MailError('download', code);
      }
      fs.renameSync(part, path);
      return suggested;
    } catch (e) {
      if (open) {
        fs.closeSync(f);
      }
      try {
        fs.unlinkSync(part);
      } catch (e2) {
      }
      throw e as Error;
    } finally {
      req.off('dataReceive');
      req.off('dataReceiveProgress');
      req.off('headersReceive');
      req.destroy();
    }
  }

  /** Downloads a binary resource to a file path. */
  async download(url: string, path: string): Promise<void> {
    await this.ensureFresh();
    const req = http.createHttp();
    try {
      await req.request(url, {
        method: http.RequestMethod.GET,
        header: {
          'Authorization': `Bearer ${this.token.access_token}`,
          'User-Agent': userAgent()
        } as Record<string, string>,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        readTimeout: 120000,
        connectTimeout: 30000
      }).then((res: http.HttpResponse) => {
        if (res.responseCode < 200 || res.responseCode >= 300) {
          throw new MailError('download', res.responseCode);
        }
        const f = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
        fs.writeSync(f.fd, res.result as ArrayBuffer);
        fs.closeSync(f);
      });
    } finally {
      req.destroy();
    }
  }
}
