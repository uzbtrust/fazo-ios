import QuickLook
import UIKit
import WebKit

/// Files the site sends as downloads (`Content-Disposition: attachment`, `<a download>`, blob downloads).
///
/// WKDownload fetches them with the web view's own session (cookies included) into a private temporary folder;
/// when done the file opens in Quick Look (its share button has «Save to Files», AirDrop, Telegram…), or in the
/// share sheet if Quick Look cannot show that type.
final class DownloadCoordinator: NSObject, WKDownloadDelegate, QLPreviewControllerDataSource {
    /// Presents previews; the main view controller.
    weak var host: UIViewController?

    private var destinations: [ObjectIdentifier: URL] = [:]
    private var toast: Toast?
    private var active = 0
    private var previewItem: URL?

    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Yuklanmalar", isDirectory: true)

    /// Leftovers from a previous run (the share sheet has copied anything the user kept).
    static func cleanUp() {
        try? FileManager.default.removeItem(at: folder)
    }

    func adopt(_ download: WKDownload) {
        download.delegate = self
        active += 1
        // Small files finish before a toast would be noticed; show it only if it takes a moment.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, self.active > 0, self.toast == nil else { return }
            self.toast = Toast.show("Yuklanmoqda…", in: self.host?.view.window, busy: true)
        }
    }

    // MARK: WKDownloadDelegate

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let folder = Self.folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            completionHandler(nil)
            return
        }
        let url = folder.appendingPathComponent(Self.safeName(suggestedFilename, response: response))
        destinations[ObjectIdentifier(download)] = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        finish()
        guard let url = destinations.removeValue(forKey: ObjectIdentifier(download)) else { return }
        present(url)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        finish()
        destinations.removeValue(forKey: ObjectIdentifier(download))
        Toast.show("Faylni yuklab bo‘lmadi.", in: host?.view.window)
    }

    private func finish() {
        active = max(0, active - 1)
        if active == 0 {
            toast?.hide()
            toast = nil
        }
    }

    // MARK: Presenting

    private func present(_ url: URL) {
        guard let presenter = host?.topPresented else { return }
        #if targetEnvironment(macCatalyst)
        let previewable = true
        #else
        let previewable = QLPreviewController.canPreview(url as NSURL)
        #endif
        if previewable {
            previewItem = url
            let preview = QLPreviewController()
            preview.dataSource = self
            presenter.present(preview, animated: true)
        } else {
            let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            if let popover = share.popoverPresentationController {
                popover.sourceView = presenter.view
                popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
                popover.permittedArrowDirections = []
            }
            presenter.present(share, animated: true)
        }
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        previewItem == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        (previewItem ?? Self.folder) as NSURL
    }

    /// The server's file name (WebKit already decoded `filename*=UTF-8''…`), made safe for the file system.
    static func safeName(_ suggested: String, response: URLResponse) -> String {
        var name = suggested.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        while name.hasPrefix(".") { name.removeFirst() }
        if name.isEmpty { name = response.suggestedFilename ?? "fayl" }
        if name.isEmpty || name == "Unknown" { name = "fayl" }
        if name.count > 180 {
            let ext = (name as NSString).pathExtension
            let base = (name as NSString).deletingPathExtension
            name = String(base.prefix(170)) + (ext.isEmpty ? "" : "." + String(ext.prefix(9)))
        }
        return name
    }
}

extension UIViewController {
    /// The view controller currently on top of this one's presentation stack.
    var topPresented: UIViewController {
        var top: UIViewController = self
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }
}
