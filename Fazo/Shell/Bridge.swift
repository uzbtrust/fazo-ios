import WebKit

/// `window.fazoDesktop`: the contract shared with the desktop (fazo-desktop) and Android shells and the site.
///
/// Injected at document start into the main frame only, and only when the page's origin is the Fazo origin (the
/// script checks `location.origin`; the native side checks the sending frame again). Iframes and other origins get
/// nothing. Of the methods only `theme` reaches native code; the rest are answered in the page, so the message
/// handler accepts exactly one message shape.
enum Bridge {
    static let handlerName = "fazoBridge"
    static let readyEvent = "fazo-desktop"

    static func userScript(config: FazoConfig) -> WKUserScript {
        WKUserScript(source: source(origin: config.appOrigin.serialized, version: config.version),
                     injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    static func source(origin: String, version: String) -> String {
        """
        (function () {
          "use strict";
          try {
            if (window.top !== window || location.origin !== \(jsString(origin)) || "fazoDesktop" in window) return;
            var handlers = window.webkit && window.webkit.messageHandlers;
            var port = handlers && handlers[\(jsString(handlerName))];
            var send = function (message) {
              try { if (port) port.postMessage(message); } catch (e) {}
            };
            var bridge = Object.freeze({
              version: \(jsString(version)),
              platform: "ios",
              fullscreen: false,
              badge: function (count) {},
              notify: function (title, body) {},
              theme: function (mode) {
                if (mode === "light" || mode === "dark") send({ method: "theme", mode: mode });
              },
              autostart: function () { return Promise.resolve(false); },
              setAutostart: function (on) { return Promise.resolve(false); },
              checkUpdate: function () { return Promise.resolve({ available: false }); }
            });
            Object.defineProperty(window, "fazoDesktop", { value: bridge, enumerable: true, configurable: false, writable: false });
            var ready = function () {
              try { window.dispatchEvent(new Event(\(jsString(readyEvent)))); } catch (e) {}
            };
            if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", ready, { once: true });
            else ready();
          } catch (e) {}
        })();
        """
    }

    private static func jsString(_ value: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [value])
        let array = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
        return String(array.dropFirst().dropLast())
    }

    enum Theme: String {
        case light, dark
    }

    /// Validates a message from the page. Returns nil for anything that is not exactly the bridge's own message
    /// from the main frame of a Fazo page.
    static func theme(from message: WKScriptMessage, config: FazoConfig) -> Theme? {
        guard message.name == handlerName,
              message.frameInfo.isMainFrame,
              config.isAppOrigin(message.frameInfo.securityOrigin),
              let body = message.body as? [String: Any],
              body.count == 2,
              body["method"] as? String == "theme",
              let mode = body["mode"] as? String
        else { return nil }
        return Theme(rawValue: mode)
    }
}

/// WKUserContentController keeps its handlers alive; this breaks the cycle with the view controller.
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
