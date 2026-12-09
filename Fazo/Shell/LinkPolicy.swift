import UIKit

/// Where a URL belongs: only the Fazo origin is shown inside the app, everything else goes to the system.
enum LinkTarget: Equatable {
    /// The Fazo origin: load in the app.
    case app
    /// `about:blank`, `about:srcdoc`: harmless placeholders.
    case blank
    /// Another web site or an app link (`mailto:`, `tel:`, `tg:`, `https://t.me/…`): hand to iOS.
    case system
    /// Never shown and never handed on (`file:`, `javascript:`, `data:` as a page, foreign `blob:`).
    case refuse
}

enum LinkPolicy {
    /// Schemes the shell never passes to iOS even on a tap: they are either page-internal or meaningless outside.
    private static let refused: Set<String> = ["file", "javascript", "data", "about", "blob", "webkit-fake-url", "x-apple-data-detectors"]

    static func target(of url: URL, config: FazoConfig = .current) -> LinkTarget {
        let scheme = url.scheme?.lowercased() ?? ""
        switch scheme {
        case "http", "https":
            return config.isAppOrigin(url) ? .app : .system
        case "about":
            return .blank
        case "blob":
            // blob:https://fazo-task.vercel.app/uuid belongs to the origin it was made in.
            let inner = URL(string: String(url.absoluteString.dropFirst("blob:".count)))
            return config.isAppOrigin(inner) ? .app : .refuse
        case "":
            return .refuse
        default:
            return refused.contains(scheme) ? .refuse : .system
        }
    }

    /// Subframes (iframes) may show any web content inside the page; app links from them go to iOS only on a tap.
    static func allowsInFrame(_ url: URL) -> Bool {
        ["http", "https", "about", "data", "blob"].contains(url.scheme?.lowercased() ?? "")
    }
}

/// Opens a URL with iOS: Safari for web pages, the owning app for universal links (t.me → Telegram) and schemes.
enum SystemOpener {
    static func open(_ url: URL, from view: UIView?) {
        UIApplication.shared.open(url, options: [:]) { opened in
            guard !opened else { return }
            let scheme = url.scheme?.lowercased() ?? ""
            let message = (scheme == "http" || scheme == "https")
                ? "Havolani ochib bo‘lmadi."
                : "Bu havolani ochadigan ilova topilmadi."
            Toast.show(message, in: view?.window)
        }
    }
}
