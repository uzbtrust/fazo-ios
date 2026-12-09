import XCTest

/// Smoke test in the simulator (CI: .github/workflows/ci.yml). The test page and the control endpoints come from
/// test/serve.py on the host; screenshots are taken by the host with `xcrun simctl io … screenshot`.
///
/// Facts are checked from the server's side wherever possible: which requests arrived, with which User-Agent and
/// cookie, and what the page reported (beacons). Screens are captured for a human to look at.
final class FazoUITests: XCTestCase {
    private var app: XCUIApplication!
    private let devURL = "http://localhost:3400/"
    private let version = "1.0.0"

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: Production site (no login: the sign-in page only)

    func test01_productionLight() {
        app.launch()
        XCTAssertTrue(waitForProductionPage(), "production page did not render")
        sleep(3)
        Lab.shot("01-production-login-light")
    }

    func test02_productionDark() {
        Lab.get("/simctl?appearance=dark")
        sleep(1)
        app.launch()
        XCTAssertTrue(waitForProductionPage(), "production page did not render")
        sleep(3)
        Lab.shot("02-production-login-dark")
        Lab.get("/simctl?appearance=light")
    }

    // MARK: Bridge, user agent, theme

    func test03_bridge() {
        launchTestPage()
        let load = Lab.waitForBeacon { $0["kind"] as? String == "load" }
        XCTAssertNotNil(load, "test page did not load")
        let data = load?["data"] as? [String: Any] ?? [:]
        let bridge = data["bridge"] as? [String: Any] ?? [:]
        XCTAssertEqual(bridge["platform"] as? String, "ios")
        XCTAssertEqual(bridge["version"] as? String, version)
        XCTAssertEqual(bridge["fullscreen"] as? Bool, false)
        XCTAssertEqual(bridge["frozen"] as? Bool, true)
        XCTAssertEqual(Set(bridge["keys"] as? [String] ?? []),
                       ["version", "platform", "fullscreen", "badge", "notify", "theme", "autostart", "setAutostart", "checkUpdate"])
        XCTAssertEqual((data["head"] as? [String: Any])?["bridge"] as? String, "object", "bridge must exist when head scripts run")
        XCTAssertEqual(data["events"] as? Int, 1, "fazo-desktop event must fire exactly once")
        XCTContext.runActivity(named: "page sees message handlers: \(String(describing: data["webkitHandlers"]))") { _ in }
        XCTAssertEqual(data["safeArea"] as? String, "0px 0px 0px 0px", "page must not be under the system areas")
        let ua = data["ua"] as? String ?? ""
        XCTAssertTrue(ua.hasSuffix(" FazoMobile/\(version)"), "UA: \(ua)")
        XCTAssertTrue(ua.contains("Mobile/"), "default UA kept: \(ua)")
        XCTAssertTrue(ua.contains("AppleWebKit/"), "default UA kept: \(ua)")
        XCTAssertTrue(Lab.requests().contains { ($0["ua"] as? String ?? "").hasSuffix("FazoMobile/\(version)") },
                      "HTTP requests carry the UA too")
        Lab.shot("03-bridge-page")

        tapWeb(button: "autostart()")
        tapWeb(button: "setAutostart(true)")
        tapWeb(button: "checkUpdate()")
        tapWeb(button: "badge(3)")
        tapWeb(button: "notify()")
        tapWeb(button: "invalid args")
        let autostart = Lab.waitForResult("autostart")
        XCTAssertEqual(autostart?["value"] as? Bool, false)
        XCTAssertEqual(Lab.waitForResult("setAutostart")?["value"] as? Bool, false)
        XCTAssertEqual((Lab.waitForResult("checkUpdate")?["value"] as? [String: Any])?["available"] as? Bool, false)
        let invalid = Lab.waitForResult("invalid")
        XCTAssertEqual((invalid?["threw"] as? [Any])?.count, 0, "bridge methods must not throw: \(String(describing: invalid))")
        XCTAssertEqual((invalid?["rejected"] as? [Any])?.count, 0, "bridge promises must not reject")
        XCTAssertEqual(invalid?["tampered"] as? Bool, false, "the page cannot replace the bridge")

        // The site's theme drives the status bar and the strips outside the page.
        tapWeb(button: "theme(dark)")
        sleep(2)
        Lab.shot("04-theme-dark")
        tapWeb(button: "theme(light)")
        sleep(1)

        // confirm() is answered natively.
        tapWeb(button: "confirm()")
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "confirm() must show a native alert")
        Lab.shot("05-confirm-dialog")
        alert.buttons["OK"].tap()
        XCTAssertEqual(Lab.waitForResult("confirm")?["value"] as? Bool, true)
    }

    // MARK: Links and windows

    func test04_links() {
        launchTestPage()
        XCTAssertNotNil(Lab.waitForBeacon { $0["kind"] as? String == "load" })
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")

        // A plain link to another origin: Safari, and the app's page stays where it was.
        tapWeb(link: "External link")
        expectOutside("link", safari: safari, screenshot: "06-external-link-in-safari")

        // window.open(url, "_blank", "noopener") after an await — the site's Google sign-in.
        tapWeb(button: "window.open after await")
        expectOutside("oauth", safari: safari)

        // target=_blank to another origin.
        tapWeb(link: "External _blank")
        expectOutside("blank", safari: safari)

        // window.open("") filled in later with another origin (the site's Telegram connect).
        tapWeb(button: "Empty window to external")
        expectOutside("catcher", safari: safari)

        // None of that touched the app's page: one load, no outside page inside the app.
        sleep(1)
        XCTAssertEqual(Lab.beacons().filter { $0["kind"] as? String == "load" }.count, 1, "the app page must not reload or navigate")
        XCTAssertFalse(Lab.requests().contains {
            ($0["path"] as? String)?.hasPrefix("/ext") == true && ($0["ua"] as? String ?? "").contains("FazoMobile")
        }, "an outside page loaded inside the app")
        XCTAssertTrue(app.webViews.staticTexts["Fazo bridge test"].exists)
        Lab.shot("07-page-untouched-after-links")

        // target=_blank to the Fazo origin stays in the app (a sheet over the page).
        tapWeb(link: "Fazo _blank")
        let second = Lab.waitForBeacon { $0["kind"] as? String == "second" }
        XCTAssertNotNil(second, "Fazo _blank did not open in the app")
        XCTAssertTrue(((second?["ua"] as? String) ?? "").contains("FazoMobile"))
        let close = app.buttons["fazo.popup.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10), "in-app window not shown")
        sleep(1)
        Lab.shot("08-fazo-blank-in-app")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))

        // window.open("") filled in later with a Fazo page.
        tapWeb(button: "Empty window to Fazo")
        XCTAssertNotNil(Lab.waitForBeacon { ($0["page"] as? String)?.contains("via=catcher") == true })
        XCTAssertTrue(close.waitForExistence(timeout: 10), "in-app window (catcher) not shown")
        // window.close() from the page closes the sheet.
        let closeButton = app.webViews.buttons["window.close()"].firstMatch
        XCTAssertTrue(closeButton.waitForExistence(timeout: 10), "window.close() button not shown")
        sleep(2)
        Lab.shot("09-empty-window-to-fazo")
        // XCTest misjudges hit-testing for web content inside a sheet; tap the element's centre directly.
        closeButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5), "window.close() must close the in-app window")

        // App links: whatever the simulator has for them, the page stays.
        for name in ["mailto", "tel", "tg"] {
            tapWeb(link: name)
            sleep(2)
            if name == "mailto" { Lab.shot("09b-mailto") }
            if app.state != .runningForeground { app.activate() }
        }
        XCTAssertEqual(Lab.beacons().filter { $0["kind"] as? String == "load" }.count, 1)
    }

    // MARK: Downloads and file input

    func test05_files() {
        launchTestPage()
        XCTAssertNotNil(Lab.waitForBeacon { $0["kind"] as? String == "load" })

        tapWeb(link: "Download file")
        let request = Lab.waitForRequest { ($0["path"] as? String)?.hasPrefix("/download") == true }
        XCTAssertTrue((request?["cookie"] as? String ?? "").contains("fazo_test=session"), "download must use the session")
        XCTAssertTrue(waitForPreview(), "Quick Look did not open the download")
        sleep(1)
        Lab.shot("10-download-quicklook")
        closePreview()

        tapWeb(button: "Blob download")
        XCTAssertTrue(waitForPreview(), "blob download did not open")
        sleep(1)
        Lab.shot("11-blob-download")
        closePreview()
        XCTAssertEqual(Lab.beacons().filter { $0["kind"] as? String == "load" }.count, 1, "a download must not navigate the page")

        // <input type=file>: WebKit's own menu (photo library, camera, files).
        let input = app.webViews.buttons["Choose files"].firstMatch
        if input.waitForExistence(timeout: 3) {
            input.tap()
        } else {
            app.webViews.otherElements["Choose files"].firstMatch.tap()
        }
        sleep(2)
        Lab.shot("12-file-input-menu")
        let library = app.buttons["Photo Library"].firstMatch
        if library.waitForExistence(timeout: 3) {
            library.tap()
            sleep(3)
            Lab.shot("13-photo-picker")
            let image = app.images.firstMatch
            if image.waitForExistence(timeout: 5) {
                image.tap()
                let add = app.buttons["Add"].firstMatch
                if add.waitForExistence(timeout: 3) { add.tap() }
                let files = Lab.waitForResult("files", timeout: 15)
                XCTContext.runActivity(named: "file input result: \(String(describing: files))") { _ in }
            } else {
                app.buttons["Cancel"].firstMatch.tap()
            }
        } else {
            app.tap()
        }
    }

    // MARK: Keyboard, rotation, dark mode, pull to refresh — the page must not reload

    func test06_layout() {
        launchTestPage()
        XCTAssertNotNil(Lab.waitForBeacon { $0["kind"] as? String == "load" })

        let message = app.webViews.textFields["Message"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        let keyboard = app.keyboards.firstMatch
        if keyboard.waitForExistence(timeout: 5) {
            sleep(1)
            XCTAssertLessThanOrEqual(message.frame.maxY, keyboard.frame.minY + 1, "the keyboard covers the bottom field")
            message.typeText("Salom")
        } else {
            XCTContext.runActivity(named: "no software keyboard (hardware keyboard connected)") { _ in }
        }
        let focus = Lab.waitForResult("focus")
        XCTContext.runActivity(named: "focus metrics: \(String(describing: focus))") { _ in }
        if let focus, let input = focus["input"] as? [String: Any], let bottom = input["bottom"] as? Double,
           let viewport = (focus["visualViewport"] as? [String: Any])?["h"] as? Double {
            XCTAssertLessThanOrEqual(bottom, viewport + 1, "focused field outside the visible viewport")
        }
        Lab.shot("14-keyboard")
        app.webViews.buttons["Send"].firstMatch.tap()
        sleep(1)
        if keyboard.exists { app.webViews.staticTexts["Fazo bridge test"].tap() }

        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        Lab.shot("15-landscape")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)

        Lab.get("/simctl?appearance=dark")
        XCTAssertNotNil(Lab.waitForResult("prefers-color-scheme"), "prefers-color-scheme must follow the system")
        sleep(1)
        Lab.shot("16-system-dark")
        Lab.get("/simctl?appearance=light")
        sleep(1)

        XCTAssertEqual(Lab.beacons().filter { $0["kind"] as? String == "load" }.count, 1,
                       "keyboard, rotation or dark mode reloaded the page")

        // Scrolling the long list down and part of the way back is ordinary scrolling, not a refresh.
        let web = app.webViews.firstMatch
        let loads = { Lab.beacons().filter { $0["kind"] as? String == "load" }.count }
        web.swipeUp()
        web.swipeUp()
        web.swipeUp()
        sleep(1)
        Lab.shot("17-scrolled-list")
        let middle = web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        middle.press(forDuration: 0.1, thenDragTo: web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
        sleep(2)
        XCTAssertEqual(loads(), 1, "scrolling up the list must not refresh")

        // Back at the very top, a slow pull down reloads.
        scrollWebToTop()
        let before = loads()
        let start = web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        let end = web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.3, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 1.0)
        let reloaded = Lab.waitFor(timeout: 15) { loads() > before }
        XCTAssertTrue(reloaded, "pull to refresh did not reload")
        sleep(1)
        Lab.shot("17b-after-pull-to-refresh")
    }

    // MARK: Microphone

    func test07_microphone() {
        Lab.get("/simctl?privacy=reset-microphone")
        launchTestPage()
        XCTAssertNotNil(Lab.waitForBeacon { $0["kind"] as? String == "load" })
        tapWeb(button: "Microphone")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let systemAlert = springboard.alerts.firstMatch
        if systemAlert.waitForExistence(timeout: 8) {
            sleep(1)
            Lab.shot("18-microphone-permission")
            let allow = systemAlert.buttons.matching(NSPredicate(format: "label IN {'Allow', 'OK'}")).firstMatch
            (allow.exists ? allow : systemAlert.buttons.element(boundBy: systemAlert.buttons.count - 1)).tap()
        } else {
            XCTContext.runActivity(named: "no system microphone alert") { _ in }
        }
        let first = Lab.waitForResult("mic", timeout: 15)
        XCTContext.runActivity(named: "mic #1: \(String(describing: first))") { _ in }
        XCTAssertFalse(app.alerts.firstMatch.exists, "WebKit must not ask for the microphone itself")

        // Second recording: no question at all.
        Lab.get("/reset")
        tapWeb(button: "Microphone")
        sleep(3)
        XCTAssertFalse(springboard.alerts.firstMatch.exists, "the system must not ask twice")
        XCTAssertFalse(app.alerts.firstMatch.exists, "WebKit must not ask on every recording")
        let second = Lab.waitForResult("mic", timeout: 15)
        XCTContext.runActivity(named: "mic #2: \(String(describing: second))") { _ in }
        XCTAssertNotNil(second)
    }

    // MARK: Offline screen and retry

    func test08_offline() {
        app.launchArguments = ["-FazoDevURL", "http://localhost:3401/"]
        app.launch()
        let retry = app.buttons["fazo.offline.retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 20), "offline screen not shown")
        XCTAssertTrue(app.staticTexts["Internetga ulanib bo‘lmadi"].exists)
        sleep(1)
        Lab.shot("19-offline")
        Lab.get("/listen?port=3401")
        XCTAssertNotNil(Lab.get("/", base: "http://localhost:3401"), "second test port did not come up")
        retry.tap()
        XCTAssertTrue(app.webViews.staticTexts["Fazo bridge test"].waitForExistence(timeout: 20), "retry did not load the page")
        XCTAssertFalse(retry.exists)
        Lab.shot("20-after-retry")
    }

    // MARK: Session survives a restart; content process crash recovery

    func test09_sessionAndCrash() {
        launchTestPage()
        XCTAssertNotNil(Lab.waitForBeacon { $0["kind"] as? String == "load" })
        app.terminate()
        Lab.get("/reset")
        app.launch()
        let load = Lab.waitForBeacon { $0["kind"] as? String == "load" }
        let prev = (load?["data"] as? [String: Any])?["prevStore"]
        XCTAssertNotNil(prev as? String, "localStorage did not survive a restart")
        let first = Lab.requests().first { ($0["path"] as? String) == "/" }
        XCTAssertTrue((first?["cookie"] as? String ?? "").contains("fazo_test=session"), "cookie did not survive a restart")

        Lab.get("/reset")
        let killed = Lab.json("/simctl?kill=webcontent")
        XCTContext.runActivity(named: "killed: \(String(describing: killed))") { _ in }
        let reloaded = Lab.waitForBeacon(timeout: 20) { $0["kind"] as? String == "load" }
        XCTAssertNotNil(reloaded, "the page did not come back after its process was killed")
        Lab.shot("21-after-content-process-kill")
    }

    // MARK: Helpers

    /// The link `/ext?id=<id>` must have left the app: the server saw it without the app's UA (Safari loaded it),
    /// or at least Safari came to the front. Then back to the app.
    private func expectOutside(_ id: String, safari: XCUIApplication, screenshot: String? = nil,
                               file: StaticString = #filePath, line: UInt = #line) {
        let request = Lab.waitForRequest(timeout: 20) { ($0["path"] as? String)?.hasPrefix("/ext?id=\(id)") == true }
        let inSafari = safari.state == .runningForeground
        XCTContext.runActivity(named: "\(id): server saw \(request != nil) (UA \(request?["ua"] ?? "-")), Safari in front \(inSafari)") { _ in }
        if let request {
            XCTAssertFalse((request["ua"] as? String ?? "").contains("FazoMobile"), "\(id) opened inside the app", file: file, line: line)
        } else {
            XCTAssertTrue(inSafari, "\(id): neither Safari nor the server saw the link", file: file, line: line)
        }
        if let screenshot {
            Lab.shot(screenshot)
        }
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), file: file, line: line)
    }

    private func launchTestPage() {
        Lab.get("/reset")
        app.launchArguments = ["-FazoDevURL", devURL]
        app.launch()
        XCTAssertTrue(app.webViews.staticTexts["Fazo bridge test"].waitForExistence(timeout: 30), "test page not shown")
    }

    private func waitForProductionPage() -> Bool {
        let web = app.webViews.firstMatch
        guard web.waitForExistence(timeout: 30) else { return false }
        let text = web.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Fazo' OR label CONTAINS[c] 'vazifa'")).firstMatch
        return text.waitForExistence(timeout: 45)
    }

    private func closePreview() {
        let close = app.buttons.matching(NSPredicate(format:
            "label IN {'Done', 'Close', 'Готово', 'Закрыть'} OR identifier IN {'QLOverlayDoneButtonAccessibilityIdentifier', 'Done', 'Close'}")).firstMatch
        if close.waitForExistence(timeout: 3) {
            close.tap()
        } else if let first = app.navigationBars.firstMatch.buttons.allElementsBoundByIndex.first {
            first.tap()
        }
        XCTAssertTrue(app.webViews.staticTexts["Fazo bridge test"].waitForExistence(timeout: 10), "preview did not close")
        sleep(1)
    }

    /// The page's own "Top" button (in the fixed bar) scrolls to the top without touching the scroll view.
    private func scrollWebToTop() {
        app.webViews.buttons["Top"].firstMatch.tap()
        sleep(2)
    }

    private func waitForPreview() -> Bool {
        let preview = app.otherElements["QLPreviewControllerView"].firstMatch
        let done = app.buttons["Done"].firstMatch
        return Lab.waitFor(timeout: 15) { preview.exists || done.exists || app.navigationBars.count > 0 }
    }

    private func tapWeb(button label: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.webViews.buttons[label].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "no button \(label)", file: file, line: line)
        element.tap()
    }

    private func tapWeb(link label: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.webViews.links[label].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "no link \(label)", file: file, line: line)
        element.tap()
    }
}

/// The host-side test server (test/serve.py).
enum Lab {
    static let base = "http://localhost:3400"

    @discardableResult
    static func get(_ path: String, base: String = Lab.base, timeout: TimeInterval = 30) -> Data? {
        guard let url = URL(string: base + path) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let done = DispatchSemaphore(value: 0)
        var result: Data?
        URLSession.shared.dataTask(with: request) { data, _, _ in
            result = data
            done.signal()
        }.resume()
        _ = done.wait(timeout: .now() + timeout + 5)
        return result
    }

    static func json(_ path: String) -> [String: Any] {
        get(path).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }

    static func shot(_ name: String) {
        get("/shot?name=\(name)", timeout: 200)
    }

    static func beacons() -> [[String: Any]] { json("/results")["beacons"] as? [[String: Any]] ?? [] }
    static func requests() -> [[String: Any]] { json("/results")["requests"] as? [[String: Any]] ?? [] }

    static func waitFor(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date() < deadline
        return condition()
    }

    static func waitForBeacon(timeout: TimeInterval = 20, _ match: ([String: Any]) -> Bool) -> [String: Any]? {
        var found: [String: Any]?
        _ = waitFor(timeout: timeout) {
            found = beacons().last(where: match)
            return found != nil
        }
        return found
    }

    static func waitForRequest(timeout: TimeInterval = 25, _ match: ([String: Any]) -> Bool) -> [String: Any]? {
        var found: [String: Any]?
        _ = waitFor(timeout: timeout) {
            found = requests().last(where: match)
            return found != nil
        }
        return found
    }

    /// The `data` of the last `result` beacon with this name.
    static func waitForResult(_ name: String, timeout: TimeInterval = 10) -> [String: Any]? {
        let beacon = waitForBeacon(timeout: timeout) {
            $0["kind"] as? String == "result" && ($0["data"] as? [String: Any])?["name"] as? String == name
        }
        return beacon?["data"] as? [String: Any]
    }
}
