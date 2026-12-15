// HarmonyOS port: WKWebView data detectors turn email addresses into mailto: links (dataDetectorTypes = .all);
// ArkWeb's data detector shows a system menu for them instead, so wrap them in mailto anchors here.
function ikLinkifyEmails() {
    const re = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g;
    const root = document.getElementById('kmail-message-content') || document.body;
    if (!root) return;
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
        acceptNode: function (n) {
            const p = n.parentElement;
            if (!p || p.closest('a, script, style, textarea, #printHeader')) return NodeFilter.FILTER_REJECT;
            re.lastIndex = 0;
            return re.test(n.nodeValue) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT;
        }
    });
    const nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    nodes.forEach(function (n) {
        const text = n.nodeValue;
        const frag = document.createDocumentFragment();
        let last = 0;
        re.lastIndex = 0;
        let m;
        while ((m = re.exec(text)) !== null) {
            if (m.index > last) frag.appendChild(document.createTextNode(text.substring(last, m.index)));
            const a = document.createElement('a');
            a.href = 'mailto:' + m[0];
            a.textContent = m[0];
            frag.appendChild(a);
            last = m.index + m[0].length;
        }
        if (last < text.length) frag.appendChild(document.createTextNode(text.substring(last)));
        n.parentNode.replaceChild(frag, n);
    });
}
