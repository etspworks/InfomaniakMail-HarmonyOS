// HarmonyOS port: routes the iOS WKScriptMessageHandler calls (window.webkit.messageHandlers.<topic>.postMessage)
// to the ArkTS javaScriptProxy object `ikBridge`.
(function () {
    function handler(topic) {
        return { postMessage: function (payload) { try { ikBridge.post(topic, JSON.stringify(payload)); } catch (e) {} } };
    }
    window.webkit = { messageHandlers: {
        log: handler('log'), sizeChanged: handler('sizeChanged'), overScroll: handler('overScroll'),
        error: handler('error'), mentionClicked: handler('mentionClicked')
    } };
})();
const MESSAGE_SELECTOR = "#kmail-message-content";
