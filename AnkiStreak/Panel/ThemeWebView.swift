import AppKit
import WebKit
import AnkiStreakCore

/// Transparent WKWebView that renders a theme folder and feeds it `window.streak`.
final class ThemeWebView: WKWebView {
    /// When false, the view is invisible to mouse events so the hosting panel handles clicks/drags.
    var interactive: Bool

    private var currentIndexURL: URL?
    private var lastPayload: String = "{}"
    private var loaded = false
    private var pendingPayload: String?

    init(interactive: Bool) {
        self.interactive = interactive
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.setValue(true, forKey: "allowUniversalAccessFromFileURLs")
        config.userContentController = WKUserContentController()
        config.mediaTypesRequiringUserActionForPlayback = []
        super.init(frame: .zero, configuration: config)
        setValue(false, forKey: "drawsBackground")
        navigationDelegate = self
        allowsBackForwardNavigationGestures = false
        allowsMagnification = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { interactive ? super.hitTest(point) : nil }

    override var acceptsFirstResponder: Bool { interactive }

    /// Load (or reload) a theme's index.html with the given payload injected before any theme script runs.
    func load(theme: Theme?, payloadJSON: String) {
        lastPayload = payloadJSON
        let ucc = configuration.userContentController
        ucc.removeAllUserScripts()
        ucc.addUserScript(WKUserScript(source: ThemePayload.script(payloadJSON: payloadJSON),
                                       injectionTime: .atDocumentStart, forMainFrameOnly: true))
        loaded = false
        guard let theme else {
            loadHTMLString("<body style='margin:0;font:13px -apple-system;color:#888;padding:12px'>No theme selected</body>", baseURL: nil)
            return
        }
        currentIndexURL = theme.indexURL
        loadFileURL(theme.indexURL, allowingReadAccessTo: AppPaths.themesRoot)
    }

    /// Push new data into the already-loaded page.
    func update(payloadJSON: String) {
        lastPayload = payloadJSON
        configuration.userContentController.removeAllUserScripts()
        configuration.userContentController.addUserScript(WKUserScript(source: ThemePayload.script(payloadJSON: payloadJSON),
                                                                       injectionTime: .atDocumentStart, forMainFrameOnly: true))
        guard loaded else { pendingPayload = payloadJSON; return }
        evaluateJavaScript(ThemePayload.script(payloadJSON: payloadJSON), completionHandler: nil)
    }
}

extension ThemeWebView: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded = true
        if let p = pendingPayload { pendingPayload = nil; update(payloadJSON: p) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Themes may only navigate within the themes folder; external links open in the browser.
        if let url = navigationAction.request.url, url.isFileURL || url.absoluteString == "about:blank" {
            decisionHandler(.allow)
        } else if let url = navigationAction.request.url {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.cancel)
        }
    }
}
