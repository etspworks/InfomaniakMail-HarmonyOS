import { userAuth } from '@kit.UserAuthenticationKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { settings } from './Settings';

/** AppLockHelper of the Infomaniak features package, on the User Authentication Kit (device PIN / biometrics). */
@ObservedV2
export class AppLock {
  @Trace locked: boolean = false;
  @Trace evaluating: boolean = false;
  private backgroundAt: number = 0;
  private static readonly LOCK_AFTER_MS = 60000; // AppLockConstants.lockAfterOneMinute

  /** LAContext.canEvaluatePolicy(.deviceOwnerAuthentication): the device has a screen lock. */
  isAvailable(): boolean {
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.PIN, userAuth.AuthTrustLevel.ATL1);
      return true;
    } catch (e) {
      return false;
    }
  }

  setTime(): void {
    this.backgroundAt = Date.now();
  }

  /** Cold start: locked when enabled. */
  onLaunch(): void {
    this.locked = settings.appLock && this.isAvailable();
  }

  /** isAppLocked when coming back after a minute. */
  onForeground(): void {
    if (settings.appLock && this.isAvailable() && this.backgroundAt > 0 &&
      Date.now() - this.backgroundAt > AppLock.LOCK_AFTER_MS) {
      this.locked = true;
    }
  }

  onBackground(): void {
    if (settings.appLock) {
      this.setTime();
    }
  }

  /** evaluatePolicy: the system authentication widget (PIN, face or fingerprint). */
  evaluate(reason: string): Promise<boolean> {
    return new Promise<boolean>((resolve) => {
      if (!this.isAvailable()) {
        resolve(false);
        return;
      }
      try {
        const challenge = cryptoFramework.createRandom().generateRandomSync(16).data;
        const auth = userAuth.getUserAuthInstance({
          challenge: challenge,
          authType: [userAuth.UserAuthType.PIN, userAuth.UserAuthType.FACE, userAuth.UserAuthType.FINGERPRINT],
          authTrustLevel: userAuth.AuthTrustLevel.ATL1
        }, { title: reason });
        auth.on('result', {
          onResult: (r: userAuth.UserAuthResult) => {
            const ok = r.result === userAuth.UserAuthResultCode.SUCCESS;
            if (ok) {
              this.setTime();
            }
            resolve(ok);
          }
        });
        auth.start();
      } catch (e) {
        resolve(false);
      }
    });
  }

  async unlock(reason: string): Promise<void> {
    if (this.evaluating) {
      return;
    }
    this.evaluating = true;
    const ok = await this.evaluate(reason);
    this.evaluating = false;
    if (ok) {
      this.locked = false;
    }
  }
}

export const appLock: AppLock = new AppLock();
