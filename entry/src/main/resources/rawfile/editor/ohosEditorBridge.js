// HarmonyOS port: the iOS editor posts to window.webkit.messageHandlers.<topic>; route them to the ArkTS proxy `ikEditor`.
(function () {
    function handler(topic) {
        return { postMessage: function (payload) { try { ikEditor.post(topic, JSON.stringify(payload === undefined ? null : payload)); } catch (e) {} } };
    }
    var topics = ['editorDidLoad', 'contentDidChange', 'contentHeightDidChange', 'selectedTextAttributesDidChange',
        'caretPositionDidChange', 'selectionDidChange', 'scriptLog', 'log', 'mentionQueryDidChange', 'mentionsDelete'];
    var h = {};
    topics.forEach(function (t) { h[t] = handler(t); });
    window.webkit = { messageHandlers: h };
})();

// Draft state for DraftContentDiffHelper / the attachment reminder (SwiftSoup work of the iOS app done in the page).
function ikNormalize(s) {
    return (s || '').replace(/\s+/g, ' ').trim();
}

function ikTextOf(html) {
    const d = document.createElement('div');
    d.innerHTML = html || '';
    return ikNormalize(d.textContent);
}

function ikDraftInfo(savedSignature) {
    const editor = getEditor();
    const clone = editor.cloneNode(true);
    const sig = clone.querySelector('.editorUserSignature');
    const quote = clone.querySelector('.ik_mail_quote > blockquote');
    ['editorUserSignature', 'forwardContentMessage', 'ik_mail_quote'].forEach(function (c) {
        clone.querySelectorAll('div.' + c).forEach(function (e) { e.remove(); });
    });
    return JSON.stringify({
        html: editor.innerHTML,
        userText: ikNormalize(clone.textContent),
        hasSignature: !!sig,
        signatureText: sig ? ikNormalize(sig.textContent) : '',
        savedSignatureText: savedSignature === null ? null : ikTextOf(savedSignature),
        quoteText: quote ? ikNormalize(quote.textContent) : null
    });
}

/** DraftContentManager.updateSignature: replace, remove or append the signature block. */
function ikSetSignature(content) {
    const editor = getEditor();
    const sig = editor.querySelector('.editorUserSignature');
    if (sig) {
        if (content === null) {
            sig.remove();
        } else {
            sig.innerHTML = content;
        }
    } else if (content !== null) {
        const div = document.createElement('div');
        div.className = 'editorUserSignature';
        div.innerHTML = content;
        editor.appendChild(div);
    }
}

function ikInsertText(text) {
    document.execCommand('insertText', false, text);
}

// The link dialog takes the focus (and the selection) away from the web view: keep the range and put it back.
var ikSavedRange = null;
function ikSaveSelection() {
    const s = document.getSelection();
    ikSavedRange = s && s.rangeCount > 0 ? s.getRangeAt(0).cloneRange() : null;
}
function ikRestoreSelection() {
    const editor = document.getElementById("swift-rich-html-editor");
    if (editor) {
        editor.focus();
    }
    if (ikSavedRange === null) {
        return;
    }
    const s = document.getSelection();
    s.removeAllRanges();
    s.addRange(ikSavedRange);
    ikSavedRange = null;
}

/** DraftContentManager.replaceContent: "<p>body with <br></p>" + the signature, forward and reply blocks. */
function ikReplaceContent(text) {
    const editor = getEditor();
    let kept = '';
    ['editorUserSignature', 'forwardContentMessage', 'ik_mail_quote'].forEach(function (c) {
        editor.querySelectorAll('.' + c).forEach(function (e) { kept += e.outerHTML; });
    });
    setContent('<p>' + text.split('\n').join('<br>') + '</p>' + kept);
}
