import UIKit
import WebKit

/// A window the site opened (`target=_blank` or `window.open`) that stays in the app because it shows a Fazo page.
///
/// WebKit needs the new web view synchronously, before anyone knows what it will show. So the window starts
/// invisible: the first Fazo page it commits presents it as a sheet; if it turns into a download, a link that iOS
/// opens, or nothing at all, it is dropped without ever appearing. This also covers the site's
/// `window.open("")` + `tab.location.href = url` pattern (Telegram connect, Telegram sign-in).
final class PopupController: UIViewController {
    let webView: WKWebView
    private weak var shell: WebViewController?
    private var config: FazoConfig { shell?.config ?? .current }
    private var showsPage = false
    private var isPresentedAsSheet = false
    private var finished = false
    private var titleObservation: NSKeyValueObservation?

    init(configuration: WKWebViewConfiguration, shell: WebViewController) {
        webView = WKWebView(frame: .zero, configuration: configuration)
        self.shell = shell
        super.init(nibName: nil, bundle: nil)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.accessibilityIdentifier = "fazo.popup.web"
        // An empty window the site never filled in is released after a minute.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
            guard let self, !self.showsPage else { return }
            self.finish()
        }
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        let close = UIBarButtonItem(title: "Yopish", style: .done, target: self, action: #selector(closeTapped))
        close.accessibilityIdentifier = "fazo.popup.close"
        navigationItem.rightBarButtonItem = close
        navigationItem.title = webView.title
        titleObservation = webView.observe(\.title, options: [.new]) { [weak self] web, _ in
            DispatchQueue.main.async { self?.navigationItem.title = web.title }
        }
    }

    @objc private func closeTapped() {
        finish()
    }

    private func presentIfNeeded(attempt: Int = 0) {
        guard !isPresentedAsSheet, !finished, let shell, shell.viewIfLoaded?.window != nil else { return }
        // Another sheet may still be closing (UIKit refuses to present during a transition): try again shortly.
        let presenter = shell.topPresented
        if shell.presentedViewController?.isBeingDismissed == true || presenter.isBeingPresented
            || presenter.transitionCoordinator != nil {
            if attempt < 20 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.presentIfNeeded(attempt: attempt + 1) }
            }
            return
        }
        isPresentedAsSheet = true
        let navigation = UINavigationController(rootViewController: self)
        navigation.modalPresentationStyle = .pageSheet
        navigation.presentationController?.delegate = self
        presenter.present(navigation, animated: true)
    }

    /// Closes the window (if it was shown) and lets the shell release it.
    func finish() {
        guard !finished else { return }
        finished = true
        webView.stopLoading()
        if isPresentedAsSheet, let navigation = navigationController, navigation.presentingViewController != nil {
            navigation.dismiss(animated: true)
        }
        // Released on the next turn: WebKit may still be inside a delegate call of this web view.
        DispatchQueue.main.async { [shell] in shell?.popupFinished(self) }
    }
}

extension PopupController: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        finish()
    }
}

extension PopupController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let frame = action.targetFrame else { return decisionHandler(.allow) }
        let (policy, handOff) = WebPolicy.decide(action, frame: frame, config: config)
        decisionHandler(policy)
        if let handOff { SystemOpener.open(handOff, from: shell?.view) }
        if frame.isMainFrame, policy == .cancel, !showsPage { finish() }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(WebPolicy.isDownload(response) ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        shell?.downloads.adopt(download)
        if !showsPage { finish() }
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        shell?.downloads.adopt(download)
        if !showsPage { finish() }
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        // about:blank placeholders do not count; the first real Fazo page shows the window.
        guard config.isAppOrigin(webView.url) else { return }
        showsPage = true
        presentIfNeeded()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard !WebPolicy.isBenign(error) else { return }
        if showsPage {
            Toast.show("Sahifani ochib bo‘lmadi.", in: view.window)
        } else {
            Toast.show("Internetga ulanib bo‘lmadi.", in: shell?.view.window)
            finish()
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if showsPage { webView.reload() } else { finish() }
    }
}

extension PopupController: WKUIDelegate {
    /// A window opened from this window: outside links go to iOS, Fazo pages replace this window's page.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.shouldPerformDownload {
            webView.startDownload(using: action.request) { [weak self] download in self?.shell?.downloads.adopt(download) }
            return nil
        }
        guard let url = action.request.url else { return nil }
        switch LinkPolicy.target(of: url, config: config) {
        case .system: SystemOpener.open(url, from: shell?.view)
        case .app: webView.load(action.request)
        case .blank, .refuse: break
        }
        return nil
    }

    func webViewDidClose(_ webView: WKWebView) {
        finish()
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        WebDialogs.alert(message, from: isPresentedAsSheet ? self : shell, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        WebDialogs.confirm(message, from: isPresentedAsSheet ? self : shell, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        WebDialogs.prompt(prompt, defaultText: defaultText, from: isPresentedAsSheet ? self : shell, done: completionHandler)
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(WebPolicy.mediaDecision(origin: origin, frame: frame, config: config))
    }
}
