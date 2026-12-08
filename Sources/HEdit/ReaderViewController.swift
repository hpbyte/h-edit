import AppKit
import UniformTypeIdentifiers
import WebKit

private final class AppResourceSchemeHandler: NSObject, WKURLSchemeHandler {
    private let rootDirectory: URL

    init(rootDirectory: URL) {
        self.rootDirectory = rootDirectory.standardizedFileURL
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL))
            return
        }

        let relativePath = url.path.hasPrefix("/") ? String(url.path.dropFirst()) : url.path
        let fileURL = rootDirectory.appendingPathComponent(relativePath).standardizedFileURL
        guard fileURL.path.hasPrefix(rootDirectory.path),
              FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL) else {
            urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorFileDoesNotExist))
            return
        }

        let mimeType: String
        switch fileURL.pathExtension.lowercased() {
        case "html": mimeType = "text/html; charset=utf-8"
        case "css": mimeType = "text/css; charset=utf-8"
        case "js", "mjs": mimeType = "application/javascript; charset=utf-8"
        case "svg": mimeType = "image/svg+xml"
        case "json": mimeType = "application/json"
        default:
            mimeType = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }

        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: [
                "Content-Type": mimeType,
                "Content-Length": "\(data.count)",
                "Access-Control-Allow-Origin": "*"
            ]
        )!
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}

private final class LocalFileSchemeHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL))
            return
        }

        let path = url.path
        let fileURL = URL(fileURLWithPath: path).standardizedFileURL
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL) else {
            urlSchemeTask.didFailWithError(NSError(domain: NSURLErrorDomain, code: NSURLErrorFileDoesNotExist))
            return
        }

        let mimeType = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let response = URLResponse(
            url: url,
            mimeType: mimeType,
            expectedContentLength: data.count,
            textEncodingName: nil
        )
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

final class ReaderViewController: NSViewController, WKScriptMessageHandler, WKNavigationDelegate {
    var onActiveHeadingChange: ((String) -> Void)?
    var onOpenLink: ((String) -> Void)?

    private var webView: WKWebView!
    private var isReady = false
    private var pendingRender: (markdown: String, baseDir: String?, preserveScroll: Bool)?
    private var didInitialRender = false

    override func loadView() {
        let container = NSView()
        container.wantsLayer = true
        self.view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureWebView()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleFontSizeChange),
            name: .heditFontSizeChanged,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "hedit")
    }

    private func configureWebView() {
        let contentController = WKUserContentController()
        contentController.add(WeakScriptMessageHandler(self), name: "hedit")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.setURLSchemeHandler(LocalFileSchemeHandler(), forURLScheme: "hedit-file")
        if let webDir = Theme.webResourcesDirectory() {
            config.setURLSchemeHandler(AppResourceSchemeHandler(rootDirectory: webDir), forURLScheme: "hedit-app")
        }

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsMagnification = false
        webView.setValue(false, forKey: "drawsBackground")

        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        if let url = URL(string: "hedit-app://reader/reader.html") {
            webView.load(URLRequest(url: url))
        }
    }

    func render(markdown: String, baseDirectory: URL?, preserveScroll: Bool) {
        let baseDirPath = baseDirectory?.path
        if !isReady {
            pendingRender = (markdown, baseDirPath, preserveScroll)
            return
        }
        sendRender(markdown: markdown, baseDirPath: baseDirPath, preserveScroll: preserveScroll || didInitialRender)
        didInitialRender = true
    }

    func scrollToHeading(id: String) {
        guard isReady, let encoded = jsonString(id) else { return }
        webView.evaluateJavaScript("window.hedit.scrollToHeading(\(encoded));")
    }

    func openFind() {
        guard isReady else { return }
        view.window?.makeFirstResponder(webView)
        webView.evaluateJavaScript("window.hedit.openFind();")
    }

    func findNext() {
        guard isReady else { return }
        webView.evaluateJavaScript("window.hedit.findNext();")
    }

    func findPrevious() {
        guard isReady else { return }
        webView.evaluateJavaScript("window.hedit.findPrevious();")
    }

    func printReader(in window: NSWindow) {
        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.horizontalPagination = .fit
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = false
        let op = webView.printOperation(with: printInfo)
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        op.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    @objc private func handleFontSizeChange() {
        applyFontSize()
    }

    private func applyFontSize() {
        guard isReady else { return }
        webView.evaluateJavaScript("window.hedit.setFontSize(\(Int(Theme.fontSize)));")
    }

    private func sendRender(markdown: String, baseDirPath: String?, preserveScroll: Bool) {
        guard let mdJSON = jsonString(markdown),
              let dirJSON = jsonString(baseDirPath ?? "") else {
            return
        }
        let js = "window.hedit.render(\(mdJSON), \(dirJSON), \(preserveScroll ? "true" : "false"));"
        webView.evaluateJavaScript(js)
    }

    private func jsonString(_ value: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let arrayString = String(data: data, encoding: .utf8),
              arrayString.count >= 2 else {
            return nil
        }
        return String(arrayString.dropFirst().dropLast())
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            return
        }

        switch type {
        case "ready":
            isReady = true
            applyFontSize()
            if let pending = pendingRender {
                pendingRender = nil
                sendRender(markdown: pending.markdown, baseDirPath: pending.baseDir, preserveScroll: pending.preserveScroll)
                didInitialRender = true
            }
        case "activeHeading":
            if let id = body["id"] as? String {
                onActiveHeadingChange?(id)
            }
        case "openLink":
            if let href = body["href"] as? String {
                onOpenLink?(href)
            }
        case "copy":
            if let text = body["text"] as? String {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
        default:
            break
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
            onOpenLink?(url.absoluteString)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}
