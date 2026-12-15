<p align="center"><img src="assets/icon.png" width="132" alt="Infomaniak Mail"></p>
<h2 align="center"><b>Infomaniak Mail</b></h2>
<h4 align="center">Infomaniak's open-source iOS mail app, rebuilt natively for HarmonyOS.</h4>

<p align="center"><img src="assets/badges.svg" width="739" alt="HarmonyOS &#183; ArkTS / ArkUI, API 21 &#183; zero runtime dependencies &#183; GPL-3.0 &#183; unofficial port"></p>

> ### Please read this first
>
> This is an unofficial community port. It is not affiliated with, endorsed by, or supported by
> Infomaniak Network SA. If something here is broken, it is broken here. Do not open an issue upstream
> or contact Infomaniak support about it.
>
> The names Infomaniak, Infomaniak Mail, kSuite and Euria, and their logos, are trademarks of Infomaniak
> Network SA. The GPL covers the source code, not the names and not the logos. They are used here only
> to say what this is a port of, and they will change if Infomaniak would rather we did not use them.

<p align="center"><a href="#screenshots">Screenshots</a> &bull; <a href="#install">Install</a> &bull; <a href="#known-limits">Known limits</a> &bull; <a href="#function-list">Function list</a> &bull; <a href="#license">License</a></p>

<hr>

Infomaniak Mail is the mail client of [Infomaniak](https://www.infomaniak.com/), a Swiss hosting company.
Infomaniak publishes the iOS app's source as [Infomaniak/ios-kMail](https://github.com/Infomaniak/ios-kMail).
This repository is that app rewritten for HarmonyOS in ArkTS, against ArkUI. It has the same onboarding and
web login, the conversation list with its swipe actions, filters and multi-select, the side menu with
folders, the thread view with its reactions, attachments and banners, the rich-text composer with
attachments, scheduled send and the Euria writer, search, snooze, the share sheet, settings and the
account panel, and it talks to the same Infomaniak Mail API. It ships in English, Danish, German, Greek,
Spanish, Finnish, French, Italian, Norwegian Bokmål, Dutch, Polish, Portuguese and Swedish.

This port is based on Infomaniak Mail for iOS 1.24.0 (upstream tag
[`Release-1.24.0-b174`](https://github.com/Infomaniak/ios-kMail/tree/Release-1.24.0-b174)).
If you are on an iPhone, use the official app instead. This port exists for people whose phone runs
HarmonyOS and who want an Infomaniak mailbox on it.

## Screenshots

<p align="center">
<img src="assets/screenshots/1.jpeg" width="150">
<img src="assets/screenshots/2.jpeg" width="150">
<img src="assets/screenshots/3.jpeg" width="150">
<img src="assets/screenshots/4.jpeg" width="150">
<img src="assets/screenshots/5.jpeg" width="150">
</p>

The mails in the screenshots were sent by the mailbox to itself. Addresses are hidden.

## Install

There is no prebuilt package here. You build it and sign it yourself, which also means the package
carries your certificate and your device list rather than someone else's.

You need DevEco Studio 6.x with the HarmonyOS SDK 6.0.1 (API 21) or later, a HarmonyOS developer
account (AppGallery Connect), a phone running HarmonyOS, and an Infomaniak account with a mailbox.

1. Clone this repository and open the folder in DevEco Studio.
2. Go to **File > Project Structure > Signing Configs**. Sign in, connect the device, and let
   DevEco generate a signature. The bundle name is `com.etspworks.InfomaniakMail.hmos`.
3. Build it: **Build > Build Hap(s)/APP(s) > Build Hap(s)**. The package lands in
   `entry/build/default/outputs/default/`.
4. Install and launch it:

```bash
hdc install -r entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.etspworks.InfomaniakMail.hmos
```

A generated debug signature only installs on the devices registered to it, and it expires. When it
does, open the same dialog and generate it again.

## Known limits

- **No push notifications.** New-mail and two-factor notifications come from Infomaniak's notification
  server, which registers Apple and Firebase tokens only. The port registers a HarmonyOS Push Kit token
  (`entry/src/main/ets/common/PushNotifications.ets`), but nothing arrives until the app is registered in
  AppGallery Connect with Push Kit (its client ID replaces `PUSH_CLIENT_ID_PLACEHOLDER` in
  `entry/src/main/module.json5`) and Infomaniak's server accepts HarmonyOS tokens. The notification
  settings are kept on the phone only.
- HarmonyOS does not let normal apps read the phone's contacts, so the contacts permission slide has no
  system dialog behind it. Address suggestions come from your Infomaniak contacts only.
- **Calendar and contact synchronization** is not shown. On iOS it installs an Apple configuration
  profile, which HarmonyOS cannot install.
- Logging in with an account already used in another Infomaniak app (kDrive, kChat) is not possible. iOS
  shares those accounts through Apple's keychain group and App Attest; log in with your password instead.
- **Join the beta program** (TestFlight), the iOS Focus filter, Spotlight indexing, Siri and Shortcuts
  actions and Apple Wallet passes have no HarmonyOS counterpart here. A `.pkpass` attachment opens in the
  normal preview.
- **Open in kDrive** opens kDrive on the web, because there is no kDrive app on HarmonyOS to hand the file
  to. **Save in kDrive** opens the HarmonyOS share sheet with the mail as an `.eml` file, for the same reason.
- There is no crash reporting or analytics: the Matomo and Sentry trackers of the iOS app are not part of the
  port.
- Euria (the AI writer) and custom scheduled-send times need a paid my kSuite+ or kSuite mailbox, as on
  iOS.
- It was built and tried on a phone. Tablets are declared but have not been tried, so the iPad layouts
  (wide toolbar, conversations in their own window, drag to a folder) have not been checked.

## Function list

The function list was built from the source and screens of Infomaniak Mail for iOS 1.24.0: one row for each
thing a person can do or see, 410 rows by screen (30 more exist only on iPad or Mac, behind a hardware keyboard,
in a debug menu or in iOS system screens, and are not counted). The rows were tried by hand on a HarmonyOS phone
with an Infomaniak mailbox: ✅ works as on iOS, ⚠️ differs because HarmonyOS works differently, ❌ fails,
🔒 not checked.

| Category | Rows | ✅ | ⚠️ | ❌ | 🔒 |
|---|---:|---:|---:|---:|---:|
| Conversation list and side menu | 83 | 59 (71%) | 1 | 0 | 23 |
| Account and login | 57 | 30 (53%) | 1 | 0 | 26 |
| Settings | 74 | 48 (65%) | 12 | 0 | 14 |
| Composer | 88 | 30 (34%) | 0 | 0 | 58 |
| Thread view and actions | 108 | 40 (37%) | 2 | 0 | 66 |
| **Total** | **410** | **207 (50%)** | **16** | **0** | **187** |

The ⚠️ rows are calendar and contact synchronization, the Matomo and Sentry rows of Data management, and the
two kDrive hand-offs (see [Known limits](#known-limits)). The full list, one row per function with a note
wherever the port differs, is in [docs/FUNCTION_LIST.md](docs/FUNCTION_LIST.md), and as a spreadsheet in
[docs/FUNCTION_LIST.xlsx](docs/FUNCTION_LIST.xlsx).

## License

GPL-3.0-or-later, the same as upstream. `LICENSE` is the upstream file, unchanged. Upstream's source files
carry:

```
Infomaniak Mail - iOS App
Copyright (C) 2022 Infomaniak Network SA
```

Everything written for HarmonyOS is released under those same terms. `NOTICE` lists what came over from
upstream (strings and translations, illustrations, animations, icons and the mail and editor scripts),
the third-party code that ships inside the app (Infomaniak RichHTMLEditor, Apache-2.0; Elegant Emoji
Picker data, MIT), and which upstream libraries are not part of this port.

More about the upstream app: [github.com/Infomaniak/ios-kMail](https://github.com/Infomaniak/ios-kMail)
