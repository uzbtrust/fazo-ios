import UIKit
import WebKit

/// Decisions shared by the main web view and the in-app windows (PopupController).
enum WebPolicy {
    /// Navigation policy for a frame that already exists (`targetFrame != nil`).
    /// Returns the policy and, for a link that leaves the app, the URL to hand to iOS.
    static func decide(_ action: WKNavigationAction, frame: WKFrameInfo, config: FazoConfig) -> (WKNavigationActionPolicy, URL?) {
        if action.shouldPerformDownload { return (.download, nil) }
        guard let url = action.request.url else { return (.cancel, nil) }
        if !frame.isMainFrame {
            // Iframes may show web content inside the page; an app link tapped inside one goes to iOS.
            if LinkPolicy.allowsInFrame(url) { return (.allow, nil) }
            let handOff = action.navigationType == .linkActivated && LinkPolicy.target(of: url, config: config) == .system
            return (.cancel, handOff ? url : nil)
        }
        switch LinkPolicy.target(of: url, config: config) {
        case .app, .blank: return (.allow, nil)
        case .system: return (.cancel, url)
        case .refuse: return (.cancel, nil)
        }
    }

    /// `Content-Disposition: attachment` (any frame) or a type the main frame cannot show → download.
    static func isDownload(_ response: WKNavigationResponse) -> Bool {
        if let http = response.response as? HTTPURLResponse,
           let disposition = http.value(forHTTPHeaderField: "Content-Disposition"),
           disposition.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("attachment") {
            return true
        }
        return response.isForMainFrame && !response.canShowMIMEType
    }

    /// Microphone and camera only for the Fazo origin. Granting here replaces WebKit's own per-page prompt, so the
    /// only question people see is the system's one-time microphone/camera permission.
    static func mediaDecision(origin: WKSecurityOrigin, frame: WKFrameInfo, config: FazoConfig) -> WKPermissionDecision {
        config.isAppOrigin(origin) && config.isAppOrigin(frame.securityOrigin) ? .grant : .deny
    }

    /// Errors that only mean "this load became something else": a download, a link handed to iOS, a newer load.
    static func isBenign(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled { return true }
        // WebKitErrorFrameLoadInterruptedByPolicyChange (102), cannot show URL (101), plug-in handled load (204).
        if error.domain == "WebKitErrorDomain" && [101, 102, 204].contains(error.code) { return true }
        return false
    }
}

/// `alert()`, `confirm()` and `prompt()` as native alerts. WebKit does nothing for them unless the app shows them,
/// and an unanswered `confirm()` would silently return false.
enum WebDialogs {
    static func alert(_ message: String, from host: UIViewController?, done: @escaping () -> Void) {
        guard let presenter = presenter(host) else { return done() }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in done() })
        presenter.present(alert, animated: true)
    }

    static func confirm(_ message: String, from host: UIViewController?, done: @escaping (Bool) -> Void) {
        guard let presenter = presenter(host) else { return done(false) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Bekor qilish", style: .cancel) { _ in done(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in done(true) })
        presenter.present(alert, animated: true)
    }

    static func prompt(_ message: String, defaultText: String?, from host: UIViewController?, done: @escaping (String?) -> Void) {
        guard let presenter = presenter(host) else { return done(nil) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Bekor qilish", style: .cancel) { _ in done(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in done(alert?.textFields?.first?.text ?? "") })
        presenter.present(alert, animated: true)
    }

    private static func presenter(_ host: UIViewController?) -> UIViewController? {
        guard let host, host.viewIfLoaded?.window != nil else { return nil }
        let top = host.topPresented
        return top is UIAlertController ? nil : top
    }
}
