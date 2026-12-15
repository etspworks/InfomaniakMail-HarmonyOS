import { pushService } from '@kit.PushKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { UIAbility } from '@kit.AbilityKit';
import BuildProfile from 'BuildProfile';
import { Api, API_HOST } from '../api/Api';
import { TokenStore } from '../api/TokenStore';
import { Prefs } from './Prefs';

/**
 * Not active in this build: new-mail notifications need setup outside this repository.
 * New-mail notifications come from Infomaniak's notification server, which registers device tokens on
 * POST /1/devices/register (InfomaniakNotifications). On HarmonyOS the token is a Push Kit token:
 * - the app must be registered in AppGallery Connect with Push Kit enabled; put its client ID in
 *   entry/src/main/module.json5 (metadata "client_id", now PUSH_CLIENT_ID_PLACEHOLDER);
 * - Infomaniak's server must accept the device os below and send Push Kit extended notifications
 *   ("push-type: 2") whose extraData carries userId, mailboxId and messageUid, like the APNs payload.
 */
export const PUSH_DEVICE_OS: string = 'harmonyos';

/** Topic.twoFAPushChallenge */
export const TOPIC_TWO_FA: string = '2fa:push_challenge';

interface Subscription {
  token: string;
  topics: string[];
}

/** RegistrationInfos */
interface RegistrationInfos {
  os: string;
  token: string;
  model: string;
  name: string;
  is_sandboxed: boolean;
  topics: string[];
}

/** InfomaniakNotifications + UserSubscriptionStore (UserDefaults "registeredUsers"). */
export class PushNotifications {
  private static KEY = 'registeredUsers';

  private static all(): Record<string, Subscription> {
    try {
      return JSON.parse(Prefs.str(PushNotifications.KEY, '{}')) as Record<string, Subscription>;
    } catch (e) {
      return {};
    }
  }

  private static save(userId: number, s: Subscription | undefined): void {
    const all = PushNotifications.all();
    const next: Record<string, Subscription> = {};
    Object.keys(all).forEach((k) => {
      if (k !== `${userId}`) {
        next[k] = all[k];
      }
    });
    if (s) {
      next[`${userId}`] = s;
    }
    Prefs.set(PushNotifications.KEY, JSON.stringify(next));
  }

  static subscriptionForUser(userId: number): Subscription | undefined {
    return PushNotifications.all()[`${userId}`];
  }

  private static sameTopics(a: string[], b: string[]): boolean {
    const x = [...a].sort();
    const y = [...b].sort();
    return x.length === y.length && x.every((t, i) => t === y[i]);
  }

  private static async registerAndSave(userId: number, s: Subscription): Promise<void> {
    if (s.token.length === 0) {
      // The topics are sent when a Push Kit token is known.
      PushNotifications.save(userId, s);
      return;
    }
    const token = TokenStore.tokenFor(userId);
    if (!token) {
      return;
    }
    const infos: RegistrationInfos = {
      os: PUSH_DEVICE_OS,
      token: s.token,
      model: deviceInfo.productModel,
      name: deviceInfo.marketName,
      is_sandboxed: BuildProfile.DEBUG,
      topics: s.topics
    };
    try {
      const ok = await new Api(token).post<boolean>(`${API_HOST}/1/devices/register`, infos);
      if (ok) {
        PushNotifications.save(userId, s);
      }
    } catch (e) {
      // Fail silently, retried the next time.
      hilog.warn(0x0000, 'Push', 'register failed %{public}s', JSON.stringify(e));
    }
  }

  /** updateTopicsWithTwoFAIfNeeded */
  static async updateTopicsIfNeeded(userId: number, topics: string[]): Promise<void> {
    const unique = Array.from(new Set([TOPIC_TWO_FA].concat(topics)));
    const existing = PushNotifications.subscriptionForUser(userId);
    if (existing && PushNotifications.sameTopics(existing.topics, unique)) {
      return;
    }
    await PushNotifications.registerAndSave(userId, { token: existing?.token ?? '', topics: unique });
  }

  /** updateRemoteNotificationsToken(updatePolicy: .always) */
  static async updateRemoteNotificationsToken(userId: number, pushToken: string): Promise<void> {
    const existing = PushNotifications.subscriptionForUser(userId);
    await PushNotifications.registerAndSave(userId, { token: pushToken, topics: existing?.topics ?? [] });
  }

  /** removeStoredTokenFor (manual log out) */
  static removeStoredTokenFor(userId: number): void {
    PushNotifications.save(userId, undefined);
  }

  /**
   * AppDelegate registerForRemoteNotifications + didRegisterForRemoteNotificationsWithDeviceToken: the token is sent for
   * every account, 15 s later (backend issue right after creating or refreshing an API token).
   */
  static register(ability: UIAbility): void {
    const send = (pushToken: string): void => {
      TokenStore.all().forEach((t) => {
        setTimeout(() => {
          PushNotifications.updateRemoteNotificationsToken(t.user_id, pushToken);
        }, 15000);
      });
    };
    pushService.getToken().then((pushToken: string) => send(pushToken)).catch((e: Error) => {
      hilog.error(0x0000, 'Push', 'Failed registering for notifications: %{public}s', JSON.stringify(e));
    });
    try {
      pushService.on('tokenUpdate', ability, (pushToken: string) => send(pushToken));
    } catch (e) {
    }
  }

  /** RemoteNotificationRegistrer.unregister */
  static unregister(): void {
    pushService.deleteToken().catch(() => {
    });
  }
}
