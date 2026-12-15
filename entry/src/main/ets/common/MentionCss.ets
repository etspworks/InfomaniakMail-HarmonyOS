import { mailboxStore } from '../data/MailboxStore';
import { settings } from './Settings';

/** Light and dark values of the accent colours (primary/secondary colour resources). */
const ACCENT_LIGHT: Record<string, string[]> = { 'pink': ['#BC0055', '#F7E8EF'], 'blue': ['#0098FF', '#F4F6FD'] };
const ACCENT_DARK: Record<string, string[]> = { 'pink': ['#EF8BA4', '#5D0F2B'], 'blue': ['#4CB7FF', '#0F3256'] };

/** The light value of the accent primary colour (iOS `accentColor.primary.swiftUIColor.hexRepresentation`). */
export function lightPrimaryHex(): string {
  return ACCENT_LIGHT[settings.isPink() ? 'pink' : 'blue'][0];
}

/** The mailbox addresses (Mailbox.aliases and its email). */
export function mailboxAliases(): string[] {
  const mb = mailboxStore.mailbox;
  const list = (mb?.aliases ?? []).slice();
  if (mb?.email && !list.includes(mb.email)) {
    list.push(mb.email);
  }
  return list;
}

function selector(mail: string): string {
  return `a[data-ik-mention-ref='${mail.replace(/\\/g, '\\\\').replace(/'/g, "\\'")}']`;
}

/** MessageWebViewUtils.generateDarkMentionCSS + generateLightMentionCSS + the print rule: own mentions in the accent. */
export function mentionCss(darkAware: boolean, forceLight: boolean): string {
  const key = settings.isPink() ? 'pink' : 'blue';
  const light = ACCENT_LIGHT[key];
  const dark = ACCENT_DARK[key];
  let css = '@media print { a[data-ik-mention-ref] { --mail-content-mention-text-color: #333 !important; ' +
    '--mail-content-mention-background-color: #f1f1f1 !important; } }';
  mailboxAliases().forEach((mail) => {
    const sel = selector(mail);
    if (darkAware) {
      css +=
        `${sel} { --mail-content-mention-text-color: ${dark[0]}; --mail-content-mention-background-color: ${dark[1]}; ` +
        '--mail-content-mention-font-weight: 500; }';
    }
    const lightRule = `${sel} { --mail-content-mention-text-color: ${light[0]}!important; ` +
      `--mail-content-mention-background-color: ${light[1]}!important; --mail-content-mention-font-weight: 500; }`;
    css += forceLight ? lightRule : `@media (prefers-color-scheme: light) { ${lightRule} }`;
    css += `@media print { ${sel} { --mail-content-mention-text-color: ${light[0]}!important; ` +
      `--mail-content-mention-background-color: ${light[1]}!important; } }`;
  });
  return css;
}
