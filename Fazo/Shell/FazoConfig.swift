import Foundation
import WebKit

/// An origin as the web defines it: scheme, host and port (the default port spelled out).
struct WebOrigin: Equatable {
    let scheme: String
    let host: String
    let port: Int

    init?(url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host?.lowercased(), !host.isEmpty else { return nil }
        self.scheme = scheme
        self.host = host
        self.port = url.port ?? (scheme == "https" ? 443 : 80)
    }

    init?(_ origin: WKSecurityOrigin) {
        let scheme = origin.protocol.lowercased()
        guard scheme == "https" || scheme == "http", !origin.host.isEmpty else { return nil }
        self.scheme = scheme
        self.host = origin.host.lowercased()
        self.port = origin.port != 0 ? origin.port : (scheme == "https" ? 443 : 80)
    }

    /// `location.origin` in the page, e.g. "https://fazo-task.vercel.app".
    var serialized: String {
        let defaultPort = scheme == "https" ? 443 : 80
        return port == defaultPort ? "\(scheme)://\(host)" : "\(scheme)://\(host):\(port)"
    }
}

/// What the shell opens and which origin counts as Fazo.
struct FazoConfig {
    static let productionURL = URL(string: "https://fazo-task.vercel.app/")!

    let startURL: URL
    let appOrigin: WebOrigin
    let version: String
    let build: String

    static let current: FazoConfig = {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "0"
        let build = info["CFBundleVersion"] as? String ?? "0"
        var start = productionURL
        #if DEBUG
        // Debug builds only (the CI smoke test and local development): `-FazoDevURL http://localhost:3400/`
        // replaces the site, and that origin becomes the app origin. Release builds compile this out.
        if let value = UserDefaults.standard.string(forKey: "FazoDevURL"), let url = URL(string: value),
           WebOrigin(url: url) != nil {
            start = url
        }
        #endif
        return FazoConfig(startURL: start, appOrigin: WebOrigin(url: start)!, version: version, build: build)
    }()

    func isAppOrigin(_ url: URL?) -> Bool {
        guard let url, let origin = WebOrigin(url: url) else { return false }
        return origin == appOrigin
    }

    func isAppOrigin(_ origin: WKSecurityOrigin) -> Bool {
        WebOrigin(origin) == appOrigin
    }
}
