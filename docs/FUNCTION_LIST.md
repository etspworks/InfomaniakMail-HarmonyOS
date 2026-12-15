# Infomaniak Mail function list: iOS vs HarmonyOS

- **Source:** Infomaniak Mail for iOS 1.24.0 (upstream tag `Release-1.24.0-b174`, commit `1d8640f1b7`).
- **Target:** Infomaniak Mail for HarmonyOS (`etspworks/InfomaniakMail-HarmonyOS`).
- The list was built from the iOS source and the iOS app's screens: one row for each thing a person can do or see, by screen. 30 more rows exist only on iPad or Mac, behind a hardware keyboard, in a hidden debug menu or in iOS system screens; they are listed at the end and not counted.
- The **HarmonyOS** column comes from trying the rows by hand on a HarmonyOS phone with an Infomaniak mailbox: ✅ works as on iOS, ⚠️ differs because HarmonyOS works differently (the Notes say how), ❌ fails, 🔒 not checked.
- 410 rows: 207 ✅, 16 ⚠️, 0 ❌, 187 🔒.
- The same tables are in [FUNCTION_LIST.xlsx](FUNCTION_LIST.xlsx).

## Summary by category

| Category | Rows | ✅ | ⚠️ | ❌ | 🔒 |
|---|---:|---:|---:|---:|---:|
| Conversation list and side menu | 83 | 59 | 1 | 0 | 23 |
| Account and login | 57 | 30 | 1 | 0 | 26 |
| Settings | 74 | 48 | 12 | 0 | 14 |
| Composer | 88 | 30 | 0 | 0 | 58 |
| Thread view and actions | 108 | 40 | 2 | 0 | 66 |
| **Total** | **410** | **207** | **16** | **0** | **187** |

## Conversation list and side menu

| # | Screen | Function | HarmonyOS | Notes |
|---|---|---|:---:|---|
| FL-000 | Inbox thread list | Tap the Menu icon to open the Side drawer | ✅ |  |
| FL-001 | Inbox thread list | Tap the Search icon to open Search | ✅ |  |
| FL-002 | Inbox thread list | Tap the My account avatar to open the My account sheet | ✅ |  |
| FL-003 | Inbox thread list | Tap the unread filter pill to filter the list to unread threads or clear the filter | ✅ |  |
| FL-004 | Inbox thread list | Tap a thread row to open the thread in Thread view | ✅ |  |
| FL-005 | Inbox thread list | Long press a thread row to open the Thread context menu | ✅ |  |
| FL-006 | Inbox thread list | Tap a thread row avatar to enter Multi-select mode with that thread selected | ✅ |  |
| FL-007 | Inbox thread list | Tap New message to open a blank composer | ✅ |  |
| FL-008 | Inbox thread list | Tap the three-dot quick action revealed by swiping a row left to open the Thread action sheet | ✅ |  |
| FL-009 | Inbox thread list | Tap the Delete button revealed by swiping a row left to delete the thread | ✅ |  |
| FL-010 | Inbox thread list | Swipe a thread row fully left to delete the thread | ✅ |  |
| FL-011 | Inbox thread list | Tap the read/unread button revealed by swiping a row right to toggle the thread read state | ✅ |  |
| FL-012 | Inbox thread list | Swipe a thread row fully right to mark the thread as read | ✅ |  |
| FL-013 | Inbox thread list | Pull down the thread list to refresh the current folder | ✅ |  |
| FL-015 | Inbox thread list | Tap the Move swipe action to open the Move email sheet | 🔒 |  |
| FL-016 | Inbox thread list | Tap the Snooze swipe action to open the snooze options panel | 🔒 |  |
| FL-017 | Inbox thread list | Tap Load more conversations to load the next page of threads | 🔒 |  |
| FL-018 | Inbox thread list | Tap the Update available! banner to open the update alert | 🔒 |  |
| FL-025 | Thread context menu | Tap the Reply icon to reply to the thread | ✅ |  |
| FL-026 | Thread context menu | Tap the Reply all icon to reply to all recipients of the thread | ✅ |  |
| FL-027 | Thread context menu | Tap the Forward icon to forward the thread | ✅ |  |
| FL-028 | Thread context menu | Tap the Delete icon to delete the thread | ✅ |  |
| FL-029 | Thread context menu | Tap Select to enter Multi-select mode with this thread selected | ✅ |  |
| FL-030 | Thread context menu | Tap Snooze to open the snooze options panel | ✅ |  |
| FL-031 | Thread context menu | Tap Move to open the Move email folder picker sheet | ✅ |  |
| FL-032 | Thread context menu | Tap Mark as unread to toggle the thread read state | ✅ |  |
| FL-033 | Thread context menu | Tap Report spam to move the thread to Spam | 🔒 |  |
| FL-034 | Thread context menu | Tap Report phishing to open the Report a phishing attempt alert | ✅ |  |
| FL-035 | Thread context menu | Tap Block sender to open the Block a sender panel | ✅ |  |
| FL-036 | Thread context menu | Tap Share email to open the share sheet for the mail link | 🔒 |  |
| FL-037 | Thread context menu | Tap Archive to archive the thread | ✅ |  |
| FL-038 | Thread context menu | Tap Add to favorites to star the thread | ✅ |  |
| FL-039 | Thread context menu | Tap Save in kDrive to open the Save in kDrive confirmation | 🔒 |  |
| FL-040 | Multi-select mode | Tap Cancel to leave Multi-select mode | ✅ |  |
| FL-041 | Multi-select mode | Tap All to select all filtered threads | ✅ |  |
| FL-042 | Multi-select mode | Tap a thread row to select or deselect it | ✅ |  |
| FL-043 | Multi-select mode | Tap the read/unread icon in the bottom bar to toggle read state of the selected threads | ✅ |  |
| FL-044 | Multi-select mode | Tap the Archive icon in the bottom bar to archive the selected threads | ✅ |  |
| FL-045 | Multi-select mode | Tap the Favorite icon in the bottom bar to star the selected threads | 🔒 |  |
| FL-046 | Multi-select mode | Tap the Delete icon in the bottom bar to delete the selected threads | 🔒 |  |
| FL-047 | Multi-select mode | Tap the More button to open the Thread action sheet for the selected threads | ✅ |  |
| FL-048 | Multi-select mode | Tap the Move action in the bottom bar to open the Move email sheet | 🔒 |  |
| FL-049 | Search | Tap Close to close Search | ✅ |  |
| FL-050 | Search | Tap the Search an email field and type a query to list matching messages | ✅ |  |
| FL-051 | Search | Tap Clear text to clear the search query | ✅ |  |
| FL-052 | Search | Tap the All folders chip to open the Search folder picker | ✅ |  |
| FL-053 | Search | Tap the Read chip to filter results to read messages | ✅ |  |
| FL-054 | Search | Tap the Unread chip to filter results to unread messages | ✅ |  |
| FL-055 | Search | Tap the Favorites chip to filter results | 🔒 |  |
| FL-056 | Search | Tap the Attachments chip to filter results to messages with attachments | 🔒 |  |
| FL-057 | Search | Tap a search result row to open the thread in Thread view | ✅ |  |
| FL-058 | Search | Pull down the results list to refresh the search | 🔒 |  |
| FL-059 | Search | Perform the Escape accessibility action to close Search | 🔒 |  |
| FL-186 | Side drawer &gt; Drafts folder | Tap the Menu icon to open the Side drawer | ✅ |  |
| FL-187 | Side drawer &gt; Drafts folder | Tap the Search icon to open Search | ✅ |  |
| FL-188 | Side drawer &gt; Drafts folder | Tap the My account avatar to open the My account sheet | ✅ |  |
| FL-189 | Side drawer &gt; Drafts folder | Tap a draft row to open the draft in the composer | ✅ |  |
| FL-190 | Side drawer &gt; Drafts folder | Tap New message to open a blank composer | ✅ |  |
| FL-191 | Side drawer &gt; Spam folder | Tap the Menu icon to open the Side drawer | ✅ |  |
| FL-192 | Side drawer &gt; Spam folder | Tap the Search icon to open Search | ✅ |  |
| FL-193 | Side drawer &gt; Spam folder | Tap the My account avatar to open the My account sheet | ✅ |  |
| FL-194 | Side drawer &gt; Spam folder | Tap Empty spam to open the Empty spam confirmation | 🔒 |  |
| FL-195 | Side drawer &gt; Spam folder | Tap Empty the trash to open the Empty the trash confirmation | ✅ |  |
| FL-196 | Side drawer &gt; Spam folder | Tap a thread row to open the thread in Thread view | ✅ |  |
| FL-197 | Side drawer &gt; Spam folder | Tap New message to open a blank composer | ✅ |  |
| FL-198 | Side drawer &gt; Empty folder state | Tap the Menu icon to open the Side drawer | ✅ |  |
| FL-199 | Side drawer &gt; Empty folder state | Tap the Search icon to open Search | ✅ |  |
| FL-200 | Side drawer &gt; Empty folder state | Tap the My account avatar to open the My account sheet | ✅ |  |
| FL-201 | Side drawer &gt; Empty folder state | Tap New message to open a blank composer | ✅ |  |
| FL-202 | Thread context menu &gt; Block sender confirmation | Tap Block to block the sender and move future messages to the Junk Mail folder | 🔒 |  |
| FL-203 | Thread context menu &gt; Report phishing alert | Tap Confirm to report the thread as a phishing attempt | 🔒 |  |
| FL-204 | Thread context menu &gt; Save in kDrive confirmation | Tap Confirm to download the messages and save them in kDrive | ⚠️ | Opens the HarmonyOS share sheet with the .eml files (Save as, Email, ...): there is no kDrive app on HarmonyOS, and the login token has no kDrive scope for a direct upload. |
| FL-205 | Thread context menu &gt; Destructive action confirmation | Tap Confirm to permanently apply the destructive action to the thread | ✅ |  |
| FL-206 | Search &gt; Search folder picker | Tap Close to dismiss the Search folder picker | ✅ |  |
| FL-207 | Search &gt; Search folder picker | Tap Inbox to limit the search to the Inbox folder | ✅ |  |
| FL-208 | Search &gt; Search folder picker | Tap Sent messages to limit the search to the Sent messages folder | ✅ |  |
| FL-209 | Search &gt; Search folder picker | Tap Drafts to limit the search to the Drafts folder | 🔒 |  |
| FL-210 | Search &gt; Search folder picker | Tap Spam to limit the search to the Spam folder | 🔒 |  |
| FL-211 | Search &gt; Search folder picker | Tap Trash to limit the search to the Trash folder | 🔒 |  |
| FL-212 | Search &gt; Search folder picker | Tap Archived to limit the search to the Archived folder | 🔒 |  |
| FL-213 | Search &gt; Search folder picker | Tap a custom folder to limit the search to it | 🔒 |  |
| FL-329 | Side drawer &gt; Spam folder &gt; Empty spam confirmation | Tap Confirm to permanently delete all messages in the Spam folder | ✅ |  |
| FL-330 | Side drawer &gt; Spam folder &gt; Empty the trash confirmation | Tap Confirm to permanently delete all messages in the Trash folder | 🔒 |  |

## Account and login

| # | Screen | Function | HarmonyOS | Notes |
|---|---|---|:---:|---|
| FL-021 | Inbox thread list | Drag the My account avatar horizontally to switch to the next or previous account | 🔒 |  |
| FL-023 | Unavailable mailboxes screen | Tap Read FAQ to open the FAQ in the browser | 🔒 |  |
| FL-024 | Unavailable mailboxes screen | Tap Log out to log out of the account | 🔒 |  |
| FL-060 | Side drawer | Tap the dimmed backdrop to close the side drawer | ✅ |  |
| FL-061 | Side drawer | Drag the drawer left past half its width to close the side drawer | ✅ |  |
| FL-062 | Side drawer | Tap Settings icon to open the Settings page | ✅ |  |
| FL-063 | Side drawer | Tap the current mailbox row to expand or collapse the mailbox list | 🔒 |  |
| FL-064 | Side drawer | Tap another mailbox row to switch to that mailbox and close the drawer | 🔒 |  |
| FL-065 | Side drawer | Tap a locked mailbox row to open the mailbox blocked panel | 🔒 |  |
| FL-066 | Side drawer | Tap Inbox to open the Inbox folder thread list | ✅ |  |
| FL-067 | Side drawer | Tap Sent messages to open the Sent messages folder thread list | ✅ |  |
| FL-068 | Side drawer | Tap Drafts to open the Drafts folder | ✅ |  |
| FL-069 | Side drawer | Tap Spam to open the Spam folder | ✅ |  |
| FL-070 | Side drawer | Tap Trash to open the Trash folder | ✅ |  |
| FL-071 | Side drawer | Tap Archived to open the Archived folder thread list | ✅ |  |
| FL-072 | Side drawer | Tap Folders header chevron to collapse or expand the custom folder list | 🔒 |  |
| FL-073 | Side drawer | Tap New folder (+) to open the New folder dialog | ✅ |  |
| FL-074 | Side drawer | Tap a custom folder row to open that folder | ✅ |  |
| FL-075 | Side drawer | Tap the expand chevron on a folder with sub-folders to show or hide its sub-folders | 🔒 |  |
| FL-076 | Side drawer | Long press a custom folder row to open the folder options | ✅ |  |
| FL-077 | Side drawer | Tap Advanced actions header chevron to collapse or expand the advanced actions items | 🔒 |  |
| FL-078 | Side drawer | Tap Calendar and contact synchronization to start the calendar and contact sync flow | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-079 | Side drawer | Tap Import emails to open the email import page in Safari | 🔒 |  |
| FL-080 | Side drawer | Tap Restore emails to open the Restore your emails panel | 🔒 |  |
| FL-081 | Side drawer | Tap Feedback to open the feedback page in Safari | 🔒 |  |
| FL-082 | Side drawer | Tap Join the beta program to open the TestFlight page | 🔒 |  |
| FL-083 | Side drawer | Tap Help to open the Help sheet | ✅ |  |
| FL-085 | My account sheet | Tap a non-selected account row to switch to that account and dismiss the sheet | 🔒 |  |
| FL-086 | My account sheet | Tap the icon at the right end of the selected account row | 🔒 |  |
| FL-087 | My account sheet | Tap Add an account to open the add-account onboarding | 🔒 |  |
| FL-088 | My account sheet | Tap Log out to open the Log out confirmation dialog | 🔒 |  |
| FL-214 | Side drawer &gt; Locked mailbox panel | Tap I understand to dismiss the mailbox blocked panel | 🔒 |  |
| FL-215 | Side drawer &gt; Folder context menu | Tap New folder to open the New folder dialog for a sub-folder of the selected folder | 🔒 |  |
| FL-216 | Side drawer &gt; Folder context menu | Tap Rename to open the Rename the folder dialog | 🔒 |  |
| FL-217 | Side drawer &gt; Folder context menu | Tap Delete to open the delete folder confirmation | ✅ |  |
| FL-218 | Side drawer &gt; Restore emails panel | Tap Restore to confirm restoring the emails | 🔒 |  |
| FL-219 | Side drawer &gt; Help sheet | Tap Close to dismiss the Help sheet | ✅ |  |
| FL-220 | Side drawer &gt; Help sheet | Tap FAQ to open the FAQ page in the browser | ✅ |  |
| FL-221 | Side drawer &gt; Help sheet | Tap Chatbot to open the chatbot page in the browser | ✅ |  |
| FL-222 | Side drawer &gt; New folder dialog | Type a folder name in the Name of the folder field | ✅ |  |
| FL-223 | Side drawer &gt; New folder dialog | Tap Cancel to dismiss the New folder dialog | ✅ |  |
| FL-224 | Side drawer &gt; New folder dialog | Tap Create to create the folder with the entered name | ✅ |  |
| FL-225 | Side drawer &gt; New folder dialog | Tap Validate in the Rename the folder dialog to rename the folder | ✅ |  |
| FL-226 | Side drawer &gt; New folder dialog | Tap Create and move to create the folder and move the selected messages into it | ✅ |  |
| FL-227 | My account sheet &gt; Add-account onboarding | Tap X to close the add-account onboarding | 🔒 |  |
| FL-228 | My account sheet &gt; Add-account onboarding | Tap Login to start the web login | 🔒 |  |
| FL-229 | My account sheet &gt; Add-account onboarding | Tap Create an account to open the Create account sheet | 🔒 |  |
| FL-230 | My account sheet &gt; Log out confirmation dialog | Tap Cancel to dismiss the Log out confirmation dialog | ✅ |  |
| FL-231 | My account sheet &gt; Log out confirmation dialog | Tap Confirm to log out of the account | ✅ |  |
| FL-331 | Side drawer &gt; Folder context menu &gt; Delete folder alert | Tap Confirm to permanently delete the folder without moving it to the trash | ✅ |  |
| FL-332 | My account sheet &gt; Add-account onboarding &gt; Create account sheet | Tap Start to open the account registration page | 🔒 |  |
| FL-333 | My account sheet &gt; Add-account onboarding &gt; Create account sheet | Tap Close to dismiss the Create account sheet | 🔒 |  |
| FL-334 | My account sheet &gt; Log out confirmation dialog &gt; Onboarding (logged out) | Tap Pink to change the accent colour to pink | ✅ |  |
| FL-335 | My account sheet &gt; Log out confirmation dialog &gt; Onboarding (logged out) | Tap Blue to change the accent colour to blue | ✅ |  |
| FL-336 | My account sheet &gt; Log out confirmation dialog &gt; Onboarding (logged out) | Tap Next to advance to the next onboarding slide | ✅ |  |
| FL-337 | My account sheet &gt; Log out confirmation dialog &gt; Onboarding (logged out) | Tap Login on the last onboarding slide to start the web login | ✅ |  |
| FL-338 | My account sheet &gt; Log out confirmation dialog &gt; Onboarding (logged out) | Tap Create an account on the last onboarding slide to open the Create account sheet | ✅ |  |

## Settings

| # | Screen | Function | HarmonyOS | Notes |
|---|---|---|:---:|---|
| FL-232 | Side drawer &gt; Settings | Tap Cancel (X) to close Settings and return to the side drawer | ✅ |  |
| FL-233 | Side drawer &gt; Settings | Tap the mailbox row in the my kSuite section to open Mailbox settings | ✅ |  |
| FL-234 | Side drawer &gt; Settings | Tap My subscription to open the my kSuite dashboard | ✅ | Only the free my kSuite layout was checked; the my kSuite+ layout follows the iOS code. |
| FL-235 | Side drawer &gt; Settings | Tap a mailbox row under Email addresses to open Mailbox settings for that mailbox | 🔒 |  |
| FL-236 | Side drawer &gt; Settings | Tap the App lock toggle to enable or disable app lock | 🔒 |  |
| FL-237 | Side drawer &gt; Settings | Tap Notifications to open Notifications settings | ✅ |  |
| FL-238 | Side drawer &gt; Settings | Tap Calendar and contact synchronization to open the sync onboarding | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-239 | Side drawer &gt; Settings | Tap Auto advance to open the Auto advance picker | ✅ |  |
| FL-240 | Side drawer &gt; Settings | Tap Send cancellation period to open its option list | 🔒 |  |
| FL-241 | Side drawer &gt; Settings | Tap External content to open its option list | 🔒 |  |
| FL-242 | Side drawer &gt; Settings | Tap Thread list density to open the Thread list density picker | ✅ |  |
| FL-243 | Side drawer &gt; Settings | Tap Theme to open the Theme option picker | ✅ |  |
| FL-244 | Side drawer &gt; Settings | Tap Accent colour to open the Accent colour picker | ✅ |  |
| FL-245 | Side drawer &gt; Settings | Tap Swipe actions to open the Swipe actions settings | ✅ |  |
| FL-246 | Side drawer &gt; Settings | Tap Message display mode to open the Message display mode picker | ✅ |  |
| FL-247 | Side drawer &gt; Settings | Tap Data management to open Data management | ✅ |  |
| FL-248 | Side drawer &gt; Settings | Tap Account management to open Account management | ✅ |  |
| FL-339 | Side drawer &gt; Settings &gt; Auto advance picker | Tap Following thread to set it as the Auto advance behaviour | 🔒 |  |
| FL-340 | Side drawer &gt; Settings &gt; Auto advance picker | Tap List of threads to set it as the Auto advance behaviour | 🔒 |  |
| FL-341 | Side drawer &gt; Settings &gt; Auto advance picker | Tap Previous thread to set it as the Auto advance behaviour | 🔒 |  |
| FL-342 | Side drawer &gt; Settings &gt; Auto advance picker | Tap Repeat last action to set it as the Auto advance behaviour | 🔒 |  |
| FL-343 | Side drawer &gt; Settings &gt; Thread list density picker | Tap Compact to set the thread list density to Compact | ✅ |  |
| FL-344 | Side drawer &gt; Settings &gt; Thread list density picker | Tap Normal to set the thread list density to Normal | ✅ |  |
| FL-345 | Side drawer &gt; Settings &gt; Thread list density picker | Tap Large to set the thread list density to Large | ✅ |  |
| FL-346 | Side drawer &gt; Settings &gt; Accent colour picker | Tap Blue to set the accent colour to Blue | 🔒 |  |
| FL-347 | Side drawer &gt; Settings &gt; Accent colour picker | Tap Pink to set the accent colour to Pink | 🔒 |  |
| FL-348 | Side drawer &gt; Settings &gt; Accent colour picker | Tap System colour to use the system accent colour | 🔒 |  |
| FL-349 | Side drawer &gt; Settings &gt; Message display mode picker | Tap Discussions to set the message display mode to Discussions | 🔒 |  |
| FL-350 | Side drawer &gt; Settings &gt; Message display mode picker | Tap Messages to set the message display mode to Messages | 🔒 |  |
| FL-351 | Side drawer &gt; Settings &gt; Mailbox settings | Tap Back to return to Settings | ✅ |  |
| FL-352 | Side drawer &gt; Settings &gt; Mailbox settings | Tap Signature settings to open Signatures | ✅ |  |
| FL-353 | Side drawer &gt; Settings &gt; Mailbox settings | Tap the Read receipts toggle to turn read receipt requests on or off for sent messages | 🔒 |  |
| FL-354 | Side drawer &gt; Settings &gt; Notifications settings | Tap Back to return to Settings | ✅ |  |
| FL-355 | Side drawer &gt; Settings &gt; Notifications settings | Tap the Enable notifications toggle to turn notifications on or off | ✅ |  |
| FL-356 | Side drawer &gt; Settings &gt; Notifications settings | Tap the mailbox's toggle to turn notifications on or off for that mailbox | ✅ |  |
| FL-357 | Side drawer &gt; Settings &gt; Sync onboarding | Tap the X button to close the sync flow | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-358 | Side drawer &gt; Settings &gt; Sync onboarding | Tap Start to begin the sync tutorial at step 1 of 3 | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-359 | Side drawer &gt; Settings &gt; Option picker (Theme) | Tap Back to return to Settings | ✅ |  |
| FL-360 | Side drawer &gt; Settings &gt; Option picker (Theme) | Tap Light to apply the light theme | ✅ |  |
| FL-361 | Side drawer &gt; Settings &gt; Option picker (Theme) | Tap Dark to apply the dark theme | ✅ |  |
| FL-362 | Side drawer &gt; Settings &gt; Option picker (Theme) | Tap System to follow the system theme | ✅ |  |
| FL-363 | Side drawer &gt; Settings &gt; Option picker (Theme) | Tap the Show emails in dark mode toggle to turn dark rendering of email content on or off | ✅ |  |
| FL-364 | Side drawer &gt; Settings &gt; Swipe actions | Tap Back to return to Settings | ✅ |  |
| FL-365 | Side drawer &gt; Settings &gt; Swipe actions | Tap Short right swipe to open the Swipe action picker | ✅ |  |
| FL-366 | Side drawer &gt; Settings &gt; Swipe actions | Tap Long right swipe to open the Swipe action picker | ✅ |  |
| FL-367 | Side drawer &gt; Settings &gt; Swipe actions | Tap Short left swipe to open the Swipe action picker | ✅ |  |
| FL-368 | Side drawer &gt; Settings &gt; Swipe actions | Tap Long left swipe to open the Swipe action picker | ✅ |  |
| FL-369 | Side drawer &gt; Settings &gt; Data management | Tap Back to return to Settings | ✅ |  |
| FL-370 | Side drawer &gt; Settings &gt; Data management | Tap See source code link to open the source code page in Safari | ✅ | Opens github.com/etspworks/InfomaniakMail-HarmonyOS. |
| FL-371 | Side drawer &gt; Settings &gt; Data management | Tap the Matomo row | ⚠️ | Removed: the port has no Matomo or Sentry, so Data management shows no tracker rows. |
| FL-372 | Side drawer &gt; Settings &gt; Data management | Tap the Sentry row to open the Sentry tracker detail sheet | ⚠️ | Removed: the port has no Matomo or Sentry, so Data management shows no tracker rows. |
| FL-373 | Side drawer &gt; Settings &gt; Account management | Tap Back to return to Settings | ✅ |  |
| FL-374 | Side drawer &gt; Settings &gt; Account management | Tap Delete account to start deleting the account | ✅ |  |
| FL-375 | Side drawer &gt; Settings &gt; Account management | Tap Log out to open the log out confirmation | ✅ |  |
| FL-404 | Side drawer &gt; Settings &gt; Mailbox settings &gt; Signatures | Tap Back to return to Mailbox settings | ✅ |  |
| FL-405 | Side drawer &gt; Settings &gt; Mailbox settings &gt; Signatures | Tap No signature to open the my kSuite+ upsell sheet | ✅ |  |
| FL-406 | Side drawer &gt; Settings &gt; Mailbox settings &gt; Signatures | Tap a signature row to select it as the default signature | ✅ |  |
| FL-407 | Side drawer &gt; Settings &gt; Sync onboarding &gt; Sync tutorial step | Tap Back to return to the previous sync step | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-408 | Side drawer &gt; Settings &gt; Sync onboarding &gt; Sync tutorial step | Tap Download to download the configuration profile and open the Safari configuration sheet | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-409 | Side drawer &gt; Settings &gt; Sync onboarding &gt; Sync tutorial step | Tap Copy password to copy the validation password and continue to step 3 of 3 | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-410 | Side drawer &gt; Settings &gt; Sync onboarding &gt; Sync tutorial step | Tap Go to settings to open the iOS Settings app | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-411 | Side drawer &gt; Settings &gt; Sync onboarding &gt; Sync tutorial step | Tap I'm done to close the sync flow | ⚠️ | Not shown: on iOS it installs an Apple configuration profile, which HarmonyOS cannot install, and HarmonyOS apps cannot add CalDAV/CardDAV accounts to the system Calendar or Contacts. |
| FL-412 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Back to return to Swipe actions | ✅ |  |
| FL-413 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Delete to assign Delete to the selected swipe slot | ✅ |  |
| FL-414 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Archive to assign Archive to the selected swipe slot | ✅ |  |
| FL-415 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Move to assign Move to the selected swipe slot | ✅ |  |
| FL-416 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Add to favorites to assign Add to favorites to the selected swipe slot | ✅ |  |
| FL-417 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Snooze to assign Snooze to the selected swipe slot | ✅ |  |
| FL-418 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Report spam to assign Report spam to the selected swipe slot | ✅ |  |
| FL-419 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap Quick actions menu to assign the quick actions menu to the selected swipe slot | ✅ |  |
| FL-420 | Side drawer &gt; Settings &gt; Swipe actions &gt; Swipe action picker | Tap None to clear the action of the selected swipe slot | ✅ |  |
| FL-421 | Side drawer &gt; Settings &gt; Data management &gt; Tracker detail sheet (Sentry) | Tap Close (X) to dismiss the Sentry tracker detail sheet | ⚠️ | Removed: the port has no Matomo or Sentry, so Data management shows no tracker rows. |
| FL-422 | Side drawer &gt; Settings &gt; Data management &gt; Tracker detail sheet (Sentry) | Tap the Authorize tracking toggle to allow or disallow Sentry tracking | ⚠️ | Removed: the port has no Matomo or Sentry, so Data management shows no tracker rows. |
| FL-427 | Side drawer &gt; Settings &gt; Mailbox settings &gt; Signatures &gt; my kSuite+ upsell sheet | Tap Close to dismiss the my kSuite+ upsell sheet | ✅ |  |

## Composer

| # | Screen | Function | HarmonyOS | Notes |
|---|---|---|:---:|---|
| FL-089 | Composer | Tap Cancel (X) to save the draft and close the composer | ✅ |  |
| FL-090 | Composer | Tap Schedule sending to open the Schedule sending sheet | ✅ |  |
| FL-091 | Composer | Tap Send to send the message | ✅ |  |
| FL-092 | Composer | Tap From to open the signature menu | ✅ |  |
| FL-093 | Composer | Tap To field to enter recipients | ✅ |  |
| FL-094 | Composer | Tap the recipients chevron to expand or collapse the Cc and Bcc fields | ✅ |  |
| FL-095 | Composer | Tap Cc field to enter Cc recipients | 🔒 |  |
| FL-096 | Composer | Tap Bcc field to enter Bcc recipients | 🔒 |  |
| FL-097 | Composer | Tap Subject field to enter the message subject | ✅ |  |
| FL-098 | Composer | Tap a contact suggestion row to add that contact as a recipient | ✅ |  |
| FL-099 | Composer | Tap Add a recipient row to add the typed address as a recipient | 🔒 |  |
| FL-100 | Composer | Tap the clear (circled x) button to clear the typed recipient text | 🔒 |  |
| FL-101 | Composer | Tap an attachment chip to open the attachment preview | ✅ |  |
| FL-102 | Composer | Tap Remove attachment (x) to remove the attachment from the draft | ✅ |  |
| FL-103 | Composer | Tap the message body to write the message text | ✅ |  |
| FL-104 | Composer | Tap Edit text to open the formatting toolbar | ✅ |  |
| FL-105 | Composer | Tap Add an attachment to open the attachment source menu | ✅ |  |
| FL-106 | Composer | Tap the Euria button to open the my kSuite+ upsell sheet | 🔒 |  |
| FL-107 | Composer | Tap Encryption (lock) while encryption is off to show the encryption onboarding or enable encryption | 🔒 |  |
| FL-108 | Composer | Tap Encryption (lock) while encryption is on to open the encryption status sheet | 🔒 |  |
| FL-109 | Composer | Tap the info (i) button on the Unknown recipient banner to open the Unknown recipient alert | 🔒 |  |
| FL-110 | Composer | Tap Close banner (X) to dismiss the Unknown recipient banner | 🔒 |  |
| FL-111 | Composer | Tap Upgrade on the storage-full snackbar to open the upsell sheet for the mailbox pack | 🔒 |  |
| FL-112 | Composer | Tap Protect on the encryption-not-supported snackbar to open the password view | 🔒 |  |
| FL-249 | Composer &gt; Empty subject alert | Tap Continue to send the message without a subject | ✅ |  |
| FL-250 | Composer &gt; Missing attachment alert | Tap Send to send the message without an attachment | 🔒 |  |
| FL-251 | Composer &gt; Attachments upload in progress alert | Tap Close to close the composer and discard unfinished attachments | 🔒 |  |
| FL-252 | Composer &gt; Attachment error alert | Tap Close to dismiss the attachment error alert | 🔒 |  |
| FL-253 | Composer &gt; Sending address confirmation | Tap Continue to keep the displayed sending address | 🔒 |  |
| FL-254 | Composer &gt; Sending address confirmation | Tap Send with a different address to open the sending address list | 🔒 |  |
| FL-255 | Composer &gt; Sending address confirmation | Tap Close to dismiss the compose flow | 🔒 |  |
| FL-256 | Composer &gt; Signature menu (popup) | Tap No signature to send without a signature | ✅ |  |
| FL-257 | Composer &gt; Signature menu (popup) | Tap a signature to use it and its sending address | ✅ |  |
| FL-258 | Composer &gt; Attachment source menu (popup) | Tap Browse files to open the system document picker | ✅ |  |
| FL-259 | Composer &gt; Attachment source menu (popup) | Tap Photo and video gallery to open the system photo picker | ✅ |  |
| FL-260 | Composer &gt; Attachment source menu (popup) | Tap Camera to open the camera and attach the captured photo | ✅ |  |
| FL-261 | Composer &gt; Encryption onboarding | Tap More information to open the encryption FAQ in the browser | 🔒 |  |
| FL-262 | Composer &gt; Encryption onboarding | Tap Activate to enable encryption and close the onboarding | 🔒 |  |
| FL-263 | Composer &gt; Encryption onboarding | Tap Later to close the onboarding and leave encryption off | 🔒 |  |
| FL-264 | Composer &gt; Encryption status sheet | Tap Disable encryption to turn encryption off and close the sheet | 🔒 |  |
| FL-265 | Composer &gt; Encryption status sheet | Tap Protect with a password (Change password when one is set) to open the password protection sheet | 🔒 |  |
| FL-266 | Composer &gt; Schedule sending sheet | Tap This afternoon to schedule the send for 14:00 today | 🔒 |  |
| FL-267 | Composer &gt; Schedule sending sheet | Tap This evening to schedule the send for 18:00 today | 🔒 |  |
| FL-268 | Composer &gt; Schedule sending sheet | Tap Tomorrow morning to schedule the send for 08:00 tomorrow | 🔒 |  |
| FL-269 | Composer &gt; Schedule sending sheet | Tap Custom schedule to open the my kSuite+ upsell sheet | 🔒 |  |
| FL-270 | Composer &gt; Schedule sending sheet | Tap Custom schedule to open the custom date and time alert | 🔒 |  |
| FL-271 | Composer &gt; Schedule sending sheet | Tap Later this morning to schedule the send for 08:00 today | 🔒 |  |
| FL-272 | Composer &gt; Schedule sending sheet | Tap Next monday to schedule the send for 08:00 next Monday | 🔒 |  |
| FL-273 | Composer &gt; Schedule sending sheet | Tap Monday morning to schedule the send for 08:00 next Monday | 🔒 |  |
| FL-274 | Composer &gt; Schedule sending sheet | Tap Monday afternoon to schedule the send for 14:00 next Monday | 🔒 |  |
| FL-275 | Composer &gt; Schedule sending sheet | Tap Last selected schedule to reuse the previous custom date | 🔒 |  |
| FL-276 | Composer &gt; Composer formatting toolbar | Tap Close formatting (X) to hide the formatting toolbar | ✅ |  |
| FL-277 | Composer &gt; Composer formatting toolbar | Tap Bold to toggle bold on the selected text | ✅ |  |
| FL-278 | Composer &gt; Composer formatting toolbar | Tap Italic to toggle italic on the selected text | ✅ |  |
| FL-279 | Composer &gt; Composer formatting toolbar | Tap Underline to toggle underline on the selected text | ✅ |  |
| FL-280 | Composer &gt; Composer formatting toolbar | Tap Strikethrough to toggle strikethrough on the selected text | ✅ |  |
| FL-281 | Composer &gt; Composer formatting toolbar | Tap Unordered list to toggle a bulleted list | ✅ |  |
| FL-282 | Composer &gt; Composer formatting toolbar | Tap Link to open the Create a hyperlink dialog | ✅ |  |
| FL-376 | Side drawer &gt; Drafts folder &gt; Euria promo sheet | Tap Try to open the Euria prompt panel | 🔒 |  |
| FL-377 | Side drawer &gt; Drafts folder &gt; Euria promo sheet | Tap Later to dismiss the Euria promo sheet | 🔒 |  |
| FL-378 | Composer &gt; Sending address confirmation &gt; Select sending address | Tap Continue to confirm the chosen sending address | 🔒 |  |
| FL-388 | Composer &gt; Encryption status sheet &gt; Password protection sheet | Tap the regenerate icon to generate a new password | 🔒 |  |
| FL-389 | Composer &gt; Encryption status sheet &gt; Password protection sheet | Tap Share to share the password | 🔒 |  |
| FL-390 | Composer &gt; Encryption status sheet &gt; Password protection sheet | Tap More information to read about password protection | 🔒 |  |
| FL-391 | Composer &gt; Encryption status sheet &gt; Password protection sheet | Tap the close button to close the password protection sheet | 🔒 |  |
| FL-392 | Composer &gt; Schedule sending sheet &gt; Custom schedule alert | Tap the date picker to choose a date and time | 🔒 |  |
| FL-393 | Composer &gt; Schedule sending sheet &gt; Custom schedule alert | Tap Confirm to schedule the send for the chosen date and time | 🔒 |  |
| FL-394 | Composer &gt; Schedule sending sheet &gt; Custom schedule alert | Tap Cancel to close the custom schedule alert | 🔒 |  |
| FL-395 | Composer &gt; Composer formatting toolbar &gt; Create a hyperlink dialog | Tap Text to display field to enter the link text | ✅ |  |
| FL-396 | Composer &gt; Composer formatting toolbar &gt; Create a hyperlink dialog | Tap URL field to enter the link address | ✅ |  |
| FL-397 | Composer &gt; Composer formatting toolbar &gt; Create a hyperlink dialog | Tap Cancel to close the dialog without adding a link | ✅ |  |
| FL-398 | Composer &gt; Composer formatting toolbar &gt; Create a hyperlink dialog | Tap Validate to apply the hyperlink to the message text | ✅ |  |
| FL-423 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel | Tap Close (X) to close the Euria prompt panel and return to the composer | 🔒 |  |
| FL-424 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel | Tap the prompt text view to enter what Euria should write | 🔒 |  |
| FL-425 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel | Tap Generate to submit the prompt to Euria | 🔒 |  |
| FL-426 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel | Tap dismiss on the Euria error block to hide the error | 🔒 |  |
| FL-429 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet | Tap Insert to insert Euria's proposal into the message body | 🔒 |  |
| FL-430 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet | Tap Retry to reopen the prompt and generate again | 🔒 |  |
| FL-431 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet | Tap Refine to open the refine menu | 🔒 |  |
| FL-432 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Edit my request to edit the prompt | 🔒 |  |
| FL-433 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Regenerate a response to request a new proposal | 🔒 |  |
| FL-434 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Shorten to refine the proposal | 🔒 |  |
| FL-435 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Expand to refine the proposal | 🔒 |  |
| FL-436 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Serious writing to refine the proposal | 🔒 |  |
| FL-437 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Refine menu | Tap Friendly writing to refine the proposal | 🔒 |  |
| FL-438 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Replace subject alert | Tap Replace to replace the current subject with Euria's proposal | 🔒 |  |
| FL-439 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Replace subject alert | Tap No to keep the current subject | 🔒 |  |
| FL-440 | Side drawer &gt; Drafts folder &gt; Euria promo sheet &gt; Euria prompt panel &gt; Euria proposition sheet &gt; Replace content alert | Tap Replace to replace the existing body content with Euria's proposal | 🔒 |  |

## Thread view and actions

| # | Screen | Function | HarmonyOS | Notes |
|---|---|---|:---:|---|
| FL-022 | Global | Tap a thread to open it and mark its unseen messages as read automatically | ✅ |  |
| FL-113 | Thread view | Tap Back to return to the thread list | ✅ |  |
| FL-114 | Thread view | Tap the Add to favorites star to toggle the favorite flag on the thread messages | ✅ |  |
| FL-115 | Thread view | Tap the Unknown badge to open the Unknown expeditor alert | 🔒 |  |
| FL-116 | Thread view | Tap the sender avatar to open the contact menu | 🔒 |  |
| FL-117 | Thread view | Tap the sender name to open the contact menu | 🔒 |  |
| FL-118 | Thread view | Tap the recipients chevron to expand or collapse the From/To/date details | ✅ |  |
| FL-119 | Thread view | Tap the header Ask Euria icon | 🔒 |  |
| FL-120 | Thread view | Tap the header Reply icon | 🔒 |  |
| FL-121 | Thread view | Tap the header More icon | 🔒 |  |
| FL-122 | Thread view | Tap the From link in the expanded recipient details | 🔒 |  |
| FL-123 | Thread view | Tap the To link in the expanded recipient details | 🔒 |  |
| FL-124 | Thread view | Tap Close on the Message summary card to remove the summary | 🔒 |  |
| FL-125 | Thread view | Tap Retry on the Message summary card to request the summary again after an error | 🔒 |  |
| FL-126 | Thread view | Tap a link in the message body to open it | 🔒 |  |
| FL-127 | Thread view | Tap Reply in the bottom bar to start a reply | 🔒 |  |
| FL-128 | Thread view | Tap Forward in the bottom bar to start forwarding the message | 🔒 |  |
| FL-129 | Thread view | Tap Archive in the bottom bar to archive the thread | ✅ |  |
| FL-130 | Thread view | Tap Delete in the bottom bar to delete the thread | ✅ |  |
| FL-131 | Thread view | Tap More in the bottom bar to open the thread action sheet | ✅ |  |
| FL-132 | Thread view | Tap the Snoozed until banner to open the Snoozed until alert | 🔒 |  |
| FL-133 | Thread view | Tap See all to expand the collapsed older messages | 🔒 |  |
| FL-134 | Thread view | Tap Reschedule on the scheduled-send banner to open the scheduled-send panel | 🔒 |  |
| FL-135 | Thread view | Tap Modify on the scheduled-send banner to open the Edit Send alert | 🔒 |  |
| FL-136 | Thread view | Tap Show original message on the translated banner to revert the translation | 🔒 |  |
| FL-137 | Thread view | Tap Retry on the translated banner to request the translation again after an error | 🔒 |  |
| FL-138 | Thread view | Tap an attachment tile to download and open its preview | ✅ |  |
| FL-139 | Thread view | Tap Download all to download all attachments and open the export picker | 🔒 |  |
| FL-140 | Thread view | Tap Yes to accept the calendar invitation | 🔒 |  |
| FL-141 | Thread view | Tap Maybe to tentatively accept the calendar invitation | 🔒 |  |
| FL-142 | Thread view | Tap No to decline the calendar invitation | 🔒 |  |
| FL-143 | Thread view | Tap Open in my calendar to open the event in the calendar in the browser | 🔒 |  |
| FL-144 | Thread view | Tap the Attendees chevron to expand or collapse the attendee list | 🔒 |  |
| FL-145 | Thread view | Tap See to open the attendees panel | 🔒 |  |
| FL-146 | Thread view | Tap See relevant recipients on the encrypted banner to open the recipients with password panel | 🔒 |  |
| FL-147 | Thread view | Tap Display content to allow blocked remote content and reload the message body | 🔒 |  |
| FL-148 | Thread view | Tap Display the conversation or Hide the conversation to toggle the quoted text | 🔒 |  |
| FL-149 | Thread view | Tap an @mention in the message body to open the mention menu | 🔒 |  |
| FL-150 | Thread view | Tap an emoji reaction chip to add that reaction | ✅ |  |
| FL-151 | Thread view | Long press an emoji reaction chip to open the reactions details sheet | 🔒 |  |
| FL-152 | Thread view | Tap Add reaction to open the emoji picker | ✅ |  |
| FL-169 | Thread action sheet | Tap Reply to start a reply to the message | ✅ |  |
| FL-170 | Thread action sheet | Tap Reply all to reply to all recipients | ✅ |  |
| FL-171 | Thread action sheet | Tap Forward to forward the message | ✅ |  |
| FL-172 | Thread action sheet | Tap Delete to delete the thread | ✅ |  |
| FL-173 | Thread action sheet | Tap Snooze to open the Snooze sheet | ✅ |  |
| FL-174 | Thread action sheet | Tap Ask Euria to open the Ask Euria sheet | ✅ |  |
| FL-175 | Thread action sheet | Tap Move to open the Move folder picker | ✅ |  |
| FL-176 | Thread action sheet | Tap Mark as unread to mark the thread unread | ✅ |  |
| FL-177 | Thread action sheet | Tap Report spam to move the conversation to Spam | ✅ |  |
| FL-178 | Thread action sheet | Tap Report as not spam to move the conversation back to the Inbox | ✅ |  |
| FL-179 | Thread action sheet | Tap Report phishing to open the Report a phishing attempt alert | ✅ |  |
| FL-180 | Thread action sheet | Tap Block sender to open the Block a sender panel | ✅ | Confirming blocks every sender of the selection and shows "Sender successfully blacklisted", as on iOS. |
| FL-181 | Thread action sheet | Tap Share email to open the mail link share sheet | 🔒 |  |
| FL-182 | Thread action sheet | Tap Archive to archive the thread | ✅ |  |
| FL-183 | Thread action sheet | Tap Add to favorites to flag the thread as favorite | ✅ |  |
| FL-184 | Thread action sheet | Tap Save in kDrive to open the Save in kDrive confirmation | ✅ |  |
| FL-185 | Thread action sheet | Tap Cancel on the action result snackbar to undo the last action | ✅ |  |
| FL-284 | Thread view &gt; Snoozed until alert | Tap Modify to change the snooze date in the snooze sheet | 🔒 |  |
| FL-285 | Thread view &gt; Snoozed until alert | Tap Cancel reminder to cancel the snooze on the thread messages | 🔒 |  |
| FL-286 | Thread view &gt; Reply options panel | Tap Reply to reply to the sender only | 🔒 |  |
| FL-287 | Thread view &gt; Reply options panel | Tap Reply all to reply to all recipients | 🔒 |  |
| FL-288 | Thread view &gt; Edit Send alert | Tap Modify to move the scheduled message to drafts and open the composer | 🔒 |  |
| FL-289 | Thread view &gt; Edit Send alert | Tap Cancel to dismiss the Edit Send alert | 🔒 |  |
| FL-290 | Thread view &gt; Attachment preview | Tap Close to dismiss the attachment preview | 🔒 |  |
| FL-291 | Thread view &gt; Attachment preview | Tap Share to share the attachment | 🔒 |  |
| FL-292 | Thread view &gt; Attachment preview | Tap Open in kDrive to open the attachment in kDrive | ⚠️ | Opens kDrive on the web: there is no kDrive app on HarmonyOS to hand the file to. |
| FL-293 | Thread view &gt; Emoji picker | Tap the Search field to filter emoji | 🔒 |  |
| FL-294 | Thread view &gt; Emoji picker | Tap an emoji to add it as a reaction | ✅ |  |
| FL-295 | Thread view &gt; Reactions details sheet | Tap a tab (All or an emoji) to list the authors of that reaction | 🔒 |  |
| FL-296 | Thread action sheet &gt; Block sender alert | Tap Block to block the sender and move future messages to Junk Mail | ✅ |  |
| FL-297 | Thread action sheet &gt; Report phishing alert | Tap Confirm to report the message as a phishing attempt | ✅ |  |
| FL-298 | Thread action sheet &gt; Save in kDrive alert | Tap Confirm to download the messages and hand them to kDrive | ⚠️ | Opens the HarmonyOS share sheet with the .eml files (Save as, Email, ...): there is no kDrive app on HarmonyOS, and the login token has no kDrive scope for a direct upload. |
| FL-299 | Thread action sheet &gt; Destructive action confirmation | Tap Confirm to run the destructive action | ✅ |  |
| FL-300 | Thread action sheet &gt; Snooze sheet | Tap This afternoon to snooze the thread until 14:00 today | 🔒 |  |
| FL-301 | Thread action sheet &gt; Snooze sheet | Tap This evening to snooze the thread until 18:00 today | 🔒 |  |
| FL-302 | Thread action sheet &gt; Snooze sheet | Tap Tomorrow morning to snooze the thread until 08:00 tomorrow | 🔒 |  |
| FL-303 | Thread action sheet &gt; Snooze sheet | Tap Custom schedule to choose a custom snooze date | 🔒 |  |
| FL-304 | Thread action sheet &gt; Snooze sheet | Tap Later this morning to snooze the thread until 08:00 today | 🔒 |  |
| FL-305 | Thread action sheet &gt; Snooze sheet | Tap Next monday to snooze the thread until 08:00 next Monday | 🔒 |  |
| FL-306 | Thread action sheet &gt; Snooze sheet | Tap Monday morning to snooze the thread until 08:00 next Monday | 🔒 |  |
| FL-307 | Thread action sheet &gt; Snooze sheet | Tap Monday afternoon to snooze the thread until 14:00 next Monday | 🔒 |  |
| FL-308 | Thread action sheet &gt; Snooze sheet | Tap the last selected schedule to snooze the thread to the previously chosen custom date | 🔒 |  |
| FL-309 | Thread action sheet &gt; Move folder picker | Tap Cancel (X) to close the Move folder picker | 🔒 |  |
| FL-310 | Thread action sheet &gt; Move folder picker | Tap New folder to open the New folder dialog in move mode | 🔒 |  |
| FL-311 | Thread action sheet &gt; Move folder picker | Tap Inbox to move the conversation to the Inbox | ✅ |  |
| FL-312 | Thread action sheet &gt; Move folder picker | Tap Spam to move the conversation to Spam | ✅ |  |
| FL-313 | Thread action sheet &gt; Move folder picker | Tap Trash to move the conversation to Trash | ✅ |  |
| FL-314 | Thread action sheet &gt; Move folder picker | Tap Archived to move the conversation to Archived | ✅ |  |
| FL-315 | Thread action sheet &gt; Move folder picker | Tap a custom folder to move the conversation to it | ✅ |  |
| FL-316 | Thread action sheet &gt; Move folder picker | Tap the Search field and type to filter the folder list | ✅ |  |
| FL-317 | Thread action sheet &gt; Move folder picker | Tap Clear in the search field to remove the typed text | 🔒 |  |
| FL-318 | Thread action sheet &gt; Move folder picker | Tap the close X next to the search field | 🔒 |  |
| FL-319 | Thread action sheet &gt; Ask Euria sheet | Tap Summarize to show a message summary card on the thread | 🔒 |  |
| FL-320 | Thread action sheet &gt; Ask Euria sheet | Tap Reply to start a reply written with Euria | ✅ |  |
| FL-321 | Thread action sheet &gt; Ask Euria sheet | Tap Translate to translate the message | ✅ |  |
| FL-322 | Thread view &gt; Contact menu (popup) | Tap Write an email to compose a message to the contact | 🔒 |  |
| FL-323 | Thread view &gt; Contact menu (popup) | Tap Add to contacts to add the sender to contacts | 🔒 |  |
| FL-324 | Thread view &gt; Contact menu (popup) | Tap Copy email address to copy the address and close the menu | 🔒 |  |
| FL-325 | Composer &gt; Unknown sender/recipient alert | Tap I understand on the Unknown expeditor alert to dismiss it | 🔒 |  |
| FL-326 | Composer &gt; Unknown sender/recipient alert | Tap I understand on the Unknown recipient alert to dismiss it | 🔒 |  |
| FL-327 | Thread view &gt; No-reply warning alert | Tap Close to dismiss the no-reply warning | 🔒 |  |
| FL-328 | Thread view &gt; No-reply warning alert | Tap Continue to proceed to the reply composer | 🔒 |  |
| FL-399 | Thread action sheet &gt; Snooze sheet &gt; Custom schedule alert | Pick a date and time in the date picker to set the snooze time | 🔒 |  |
| FL-400 | Thread action sheet &gt; Snooze sheet &gt; Custom schedule alert | Tap Confirm to snooze the thread until the chosen date | 🔒 |  |
| FL-401 | Thread action sheet &gt; Snooze sheet &gt; Custom schedule alert | Tap Cancel to dismiss the custom schedule alert | 🔒 |  |
| FL-402 | Thread action sheet &gt; Move folder picker &gt; New folder dialog (move mode) | Type a folder name in the Name of the folder field | ✅ |  |
| FL-403 | Thread action sheet &gt; Move folder picker &gt; New folder dialog (move mode) | Tap Create and move to create the folder and move the conversation into it | ✅ |  |

## Not in scope

iPad and Mac layouts, hardware keyboard shortcuts, hidden debug tools and iOS system screens. The port was built and tried on a phone.

| # | Function | Why |
|---|---|---|
| FL-014 | Double-tap a thread row to open the thread in a separate window | Opens a separate window: iPad and Mac only. |
| FL-019 | Press the Refresh keyboard shortcut to reload the current folder | Hardware keyboard only. |
| FL-084 | Tap the app version label five times to reveal the local database export share link | Hidden debug feature for developers. |
| FL-153 | Tap Reply in the regular-width toolbar to reply | Wide toolbar: iPad and Mac only. |
| FL-154 | Tap Reply all in the regular-width toolbar to reply to all recipients | Wide toolbar: iPad and Mac only. |
| FL-155 | Tap Forward in the regular-width toolbar to forward | Wide toolbar: iPad and Mac only. |
| FL-156 | Tap Snooze in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-157 | Tap Archive in the regular-width toolbar to archive the thread | Wide toolbar: iPad and Mac only. |
| FL-158 | Tap Move in the regular-width toolbar to open the move folder picker | Wide toolbar: iPad and Mac only. |
| FL-159 | Tap Delete in the regular-width toolbar to delete the thread | Wide toolbar: iPad and Mac only. |
| FL-160 | Tap Block sender in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-161 | Tap Report spam or Not spam in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-162 | Tap Report phishing in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-163 | Tap Mark as read or Mark as unread in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-164 | Tap Share email link in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-165 | Tap Favorites in the regular-width toolbar to toggle the favorite flag | Wide toolbar: iPad and Mac only. |
| FL-166 | Tap Ask Euria in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-167 | Tap Save in kDrive in the regular-width toolbar | Wide toolbar: iPad and Mac only. |
| FL-168 | Tap Delete in the regular-width toolbar for a scheduled-draft-only thread | Wide toolbar: iPad and Mac only. |
| FL-283 | Press Cmd+Shift+B on a hardware keyboard to toggle bold | Hardware keyboard only. |
| FL-379 | Tap a photo thumbnail to select it for attaching | System photo picker. |
| FL-380 | Tap X (close) to close the photo picker | System photo picker. |
| FL-381 | Tap Photos tab to show the photo grid | System photo picker. |
| FL-382 | Tap Collections tab to show photo collections | System photo picker. |
| FL-383 | Tap the confirm checkmark to attach the selected items | System photo picker. |
| FL-384 | Tap Dismiss banner (X) to hide the Private Access banner | System photo picker. |
| FL-385 | Tap Learn More... on the Private Access banner | System photo picker. |
| FL-386 | Tap the more options (...) button in the photo picker | System photo picker. |
| FL-387 | Tap the search magnifier in the photo picker | System photo picker. |
| FL-428 | Dismiss the Safari configuration sheet to continue to step 2 of 3 | System Safari sheet of the iOS configuration profile setup. |
