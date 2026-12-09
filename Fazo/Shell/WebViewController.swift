import Network
import UIKit
import WebKit

/// The whole app: one web view with the Fazo site, plus the native pieces a web page cannot do itself.
final class WebViewController: UIViewController {
    let config = FazoConfig.current
    let downloads = DownloadCoordinator()
    private(set) var webView: WKWebView!

    private var popups: [PopupController] = []
    private var splash: SplashView?
    private let offline = OfflineView()
    private let refresh = UIRefreshControl()
    private var refreshTimeout: DispatchWorkItem?

    /// The last Fazo page that committed: what a retry or a crash recovery loads.
    private var lastAppURL: URL?
    private var loadedOnce = false
    private var reloadWhenActive = false

    /// What the site last said about its own theme (`fazoDesktop.theme`), reset on every new document.
    private var pageTheme: Bridge.Theme?
    private var statusBarStyle: UIStatusBarStyle = .default
    private var observations: [NSKeyValueObservation] = []
    private let network = NWPathMonitor()

    override var preferredStatusBarStyle: UIStatusBarStyle { statusBarStyle }

    // MARK: Setup

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LaunchBackground")
        downloads.host = self
        DownloadCoordinator.cleanUp()

        webView = makeWebView()
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        // Inside the safe area: nothing under the notch / Dynamic Island or the home indicator (the site does not
        // use viewport-fit=cover and its bottom tab bar expects to be uncovered). The bottom follows the keyboard, so
        // a field at the bottom of the page (the chat composer) stays above it — the page simply gets shorter.
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])

        refresh.addAction(UIAction { [weak self] _ in self?.pullToRefresh() }, for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        offline.translatesAutoresizingMaskIntoConstraints = false
        offline.onRetry = { [weak self] in self?.retry() }

        let splash = SplashView()
        splash.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(splash)
        pin(splash)
        self.splash = splash
        // Never keep someone on the splash: after 12 s show whatever the page has.
        DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in self?.revealPage() }

        observations.append(webView.observe(\.underPageBackgroundColor, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateChrome() }
        })

        network.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            DispatchQueue.main.async { self?.networkReturned() }
        }
        network.start(queue: DispatchQueue(label: "uz.fazo.task.network"))

        load(config.startURL)
    }

    deinit {
        network.cancel()
    }

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // The persistent store: cookies and localStorage survive restarts and re-installs over the app.
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        // window.open after an await (Google sign-in) has no user gesture left; let it reach createWebViewWith.
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        // The normal user agent (…Mobile/15E148) plus " FazoMobile/<version>".
        let base = configuration.applicationNameForUserAgent ?? ""
        configuration.applicationNameForUserAgent = (base.isEmpty ? "" : base + " ") + "FazoMobile/\(config.version)"

        let content = configuration.userContentController
        content.addUserScript(Bridge.userScript(config: config))
        content.add(WeakScriptMessageHandler(self), contentWorld: .page, name: Bridge.handlerName)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.accessibilityIdentifier = "fazo.web"
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        #endif
        return webView
    }

    private func pin(_ child: UIView) {
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: view.topAnchor),
            child.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    // MARK: Loading

    private func load(_ url: URL) {
        webView.load(URLRequest(url: url))
    }

    private func pullToRefresh() {
        refreshTimeout?.cancel()
        let timeout = DispatchWorkItem { [weak self] in self?.refresh.endRefreshing() }
        refreshTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: timeout)
        if offline.superview != nil {
            refresh.endRefreshing()
            retry()
        } else if webView.url == nil || !config.isAppOrigin(webView.url) {
            load(lastAppURL ?? config.startURL)
        } else {
            webView.reload()
        }
    }

    private func retry() {
        offline.isRetrying = true
        load(lastAppURL ?? config.startURL)
    }

    private func networkReturned() {
        guard offline.superview != nil, !offline.isRetrying else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.offline.superview != nil, !self.offline.isRetrying else { return }
            self.retry()
        }
    }

    /// From SceneDelegate: back in the foreground.
    func sceneWillEnterForeground() {
        if reloadWhenActive {
            reloadWhenActive = false
            load(lastAppURL ?? config.startURL)
        } else if offline.superview != nil, !offline.isRetrying {
            retry()
        }
    }

    private func revealPage() {
        splash?.dismiss()
        splash = nil
    }

    private func showOffline() {
        revealPage()
        offline.isRetrying = false
        if offline.superview == nil {
            view.addSubview(offline)
            pin(offline)
            offline.alpha = 0
            UIView.animate(withDuration: 0.2) { self.offline.alpha = 1 }
            UIAccessibility.post(notification: .screenChanged, argument: offline)
        }
        updateChrome()
    }

    private func hideOffline() {
        offline.isRetrying = false
        guard offline.superview != nil else { return }
        UIView.animate(withDuration: 0.2, animations: { self.offline.alpha = 0 }, completion: { _ in
            self.offline.removeFromSuperview()
            self.updateChrome()
        })
    }

    private func failed(_ error: Error) {
        refresh.endRefreshing()
        if WebPolicy.isBenign(error) { return }
        let error = error as NSError
        if let url = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL, config.isAppOrigin(url) {
            lastAppURL = url
        }
        if error.domain == NSURLErrorDomain || !loadedOnce {
            showOffline()
        } else {
            offline.isRetrying = false
        }
    }

    // MARK: Status bar and the areas outside the page

    /// The strips above and below the page (status bar, home indicator, landscape sides) take the page's own
    /// background; the status bar text follows the theme the site reported, else the background's lightness.
    private func updateChrome() {
        guard isViewLoaded else { return }
        var dark: Bool
        var fill: UIColor
        let page = webView.underPageBackgroundColor?.resolvedColor(with: traitCollection)
        let pageOpaque = page.map { $0.alphaComponent > 0.5 } ?? false
        if offline.superview != nil {
            dark = traitCollection.userInterfaceStyle == .dark
            fill = .systemBackground
        } else if let theme = pageTheme {
            dark = theme == .dark
            if let page, pageOpaque, page.isDark == dark {
                fill = page.withAlphaComponent(1)
            } else {
                // The site has switched theme and the page has not repainted yet.
                fill = dark ? .black : .white
            }
        } else if let page, pageOpaque {
            dark = page.isDark
            fill = page.withAlphaComponent(1)
        } else {
            dark = traitCollection.userInterfaceStyle == .dark
            fill = UIColor(named: "LaunchBackground") ?? .systemBackground
        }
        if view.backgroundColor?.resolvedColor(with: traitCollection) != fill {
            UIView.animate(withDuration: 0.2) { self.view.backgroundColor = fill }
        }
        let style: UIStatusBarStyle = dark ? .lightContent : .darkContent
        if style != statusBarStyle {
            statusBarStyle = style
            UIView.animate(withDuration: 0.2) { self.setNeedsStatusBarAppearanceUpdate() }
        }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if traitCollection.userInterfaceStyle != previous?.userInterfaceStyle {
            updateChrome()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.updateChrome() }
        }
    }

    // MARK: In-app windows

    func popupFinished(_ popup: PopupController) {
        popups.removeAll { $0 === popup }
    }
}

// MARK: - Navigation

extension WebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // A new window: createWebViewWith decides.
        guard let frame = action.targetFrame else { return decisionHandler(.allow) }
        let (policy, handOff) = WebPolicy.decide(action, frame: frame, config: config)
        decisionHandler(policy)
        if let handOff { SystemOpener.open(handOff, from: view) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(WebPolicy.isDownload(response) ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        downloads.adopt(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        downloads.adopt(download)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if config.isAppOrigin(webView.url) { lastAppURL = webView.url }
        pageTheme = nil
        updateChrome()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadedOnce = true
        refresh.endRefreshing()
        hideOffline()
        revealPage()
        updateChrome()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refresh.endRefreshing()
        if !loadedOnce { failed(error) }
    }

    /// iOS ended the page's process (memory pressure, a crash): load the last Fazo page again.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if UIApplication.shared.applicationState == .background {
            reloadWhenActive = true
        } else {
            load(lastAppURL ?? config.startURL)
        }
    }
}

// MARK: - Windows, dialogs, permissions

extension WebViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.shouldPerformDownload {
            webView.startDownload(using: action.request) { [weak self] download in self?.downloads.adopt(download) }
            return nil
        }
        // window.open(url) / target=_blank to another site (Google sign-in, t.me…): iOS opens it, the page stays.
        if let url = action.request.url, !url.absoluteString.isEmpty {
            switch LinkPolicy.target(of: url, config: config) {
            case .system:
                SystemOpener.open(url, from: view)
                return nil
            case .refuse:
                return nil
            case .app, .blank:
                break
            }
        }
        // A Fazo page, or an empty window the site fills in later (`window.open("")` then `tab.location = url`).
        // The window stays invisible until it shows a Fazo page; a download or an outside link never shows it.
        let popup = PopupController(configuration: configuration, shell: self)
        popups.append(popup)
        return popup.webView
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        WebDialogs.alert(message, from: self, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        WebDialogs.confirm(message, from: self, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        WebDialogs.prompt(prompt, defaultText: defaultText, from: self, done: completionHandler)
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(WebPolicy.mediaDecision(origin: origin, frame: frame, config: config))
    }

    func webView(_ webView: WKWebView, requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }
}

// MARK: - Bridge messages

extension WebViewController: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        // Only the main web view's page sets the app's theme; in-app windows share the handler but not the chrome.
        guard message.webView === webView, let theme = Bridge.theme(from: message, config: config) else { return }
        pageTheme = theme
        updateChrome()
        // The page repaints with the new theme a moment later; pick up its real background then.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.updateChrome() }
    }
}

extension UIColor {
    var alphaComponent: CGFloat {
        var alpha: CGFloat = 0
        getRed(nil, green: nil, blue: nil, alpha: &alpha)
        return alpha
    }

    /// Relative luminance below the midpoint.
    var isDark: Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getRed(&r, green: &g, blue: &b, alpha: &a) else { return false }
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        return luminance < 0.18
    }
}
