// HarmonyOS port of MessageBodyUtils.splitBodyAndQuote: hides quoted replies unless asked, reports if any exist.
const IK_QUOTE_DESCRIPTORS = ['#isForwardContent', '#isReplyContent', '#mailcontent:not(table)', '#origbody',
    '#oriMsgHtmlSeperator', '#reply139content', '[class*="gmail_extra"]', '[class*="gmail_quote"]',
    '[class*="ik_mail_quote"]', '[class*="moz-cite-prefix"]', '[class*="protonmail_quote"]', '[class*="yahoo_quoted"]',
    '[class*="zmail_extra"]', '[name="quote"]', 'blockquote[type="cite"]'];
function ikSplitQuotes(show) {
    let found = 0;
    for (const d of IK_QUOTE_DESCRIPTORS) {
        for (const el of document.querySelectorAll(d)) {
            found++;
            if (!show) { el.remove(); }
        }
    }
    try { ikBridge.post('quotes', JSON.stringify({ count: found })); } catch (e) {}
}
