import { localPack } from '../views/upsale/UpSalePanel';
import { mailboxStore } from '../data/MailboxStore';

/** EasterEgg of the iOS app: a Lottie animation over the app after sending (individual packs or staff only). */
export class EasterEgg {
  // We only display for individual users not the business ones
  private static readonly ALLOWED_PACKS: string[] = ['myKSuiteFree', 'myKSuitePlus', 'starterPack'];

  private static allowed(): boolean {
    return EasterEgg.ALLOWED_PACKS.includes(localPack()) || mailboxStore.user?.is_staff === true;
  }

  /** christmas: December 1-25, with a chance growing to 100 % on the 25th. */
  private static christmas(now: Date): boolean {
    const month = now.getMonth() + 1;
    const day = now.getDate();
    if (!(month === 12 && day <= 25) || !EasterEgg.allowed()) {
      return false;
    }
    return Math.random() < day / 25;
  }

  /** newYear: December 31 and January 1. */
  private static newYear(now: Date): boolean {
    const month = now.getMonth() + 1;
    const day = now.getDate();
    return ((month === 12 && day === 31) || (month === 1 && day === 1)) && EasterEgg.allowed();
  }

  /** determineEasterEgg: the Lottie file name, or '' for none. */
  static determine(): string {
    const now = new Date();
    if (EasterEgg.christmas(now)) {
      return 'easter_egg_xmas';
    }
    if (EasterEgg.newYear(now)) {
      return 'easter_egg_newyear';
    }
    return '';
  }
}
