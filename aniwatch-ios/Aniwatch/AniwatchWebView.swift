import SwiftUI
import UIKit
import WebKit

@MainActor
final class WebViewStore: NSObject, ObservableObject {
    @Published var isLoading: Bool = true
    @Published var loadError: String?
    @Published var externalSheetURL: URL?
    @Published var currentPath: String = "/"

    let webView: WKWebView
    private var initialURL: URL?
    private let refreshControl = UIRefreshControl()
    private var urlObservation: NSKeyValueObservation?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.websiteDataStore = .default()
        configuration.applicationNameForUserAgent = "Aniwatch/iOS"

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        let darkBg = UIColor(red: 12.0 / 255.0, green: 12.0 / 255.0, blue: 12.0 / 255.0, alpha: 1.0)
        webView.backgroundColor = darkBg
        webView.scrollView.backgroundColor = darkBg
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = true
        webView.accessibilityIdentifier = "aniwatch.webview"
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        self.webView = webView
        super.init()

        refreshControl.tintColor = UIColor(red: 159.0 / 255.0, green: 146.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        webView.navigationDelegate = self
        webView.uiDelegate = self

        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] view, _ in
            let path = view.url?.path ?? "/"
            Task { @MainActor [weak self] in
                self?.currentPath = path.isEmpty ? "/" : path
            }
        }
    }

    @objc private func handlePullToRefresh() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        reload()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.refreshControl.endRefreshing()
        }
    }

    func loadIfNeeded(_ url: URL) {
        initialURL = url
        if webView.url == nil || webView.url?.absoluteString == "about:blank" {
            loadError = nil
            isLoading = true
            webView.load(URLRequest(url: url))
        }
    }

    func navigate(toPath path: String) {
        guard let base = initialURL else { return }
        let normalized = path.hasPrefix("/") ? path : "/\(path)"
        if currentPath == normalized {
            // Tapping the active tab scrolls to top smoothly
            webView.scrollView.setContentOffset(.zero, animated: true)
            return
        }
        guard let target = URL(string: normalized, relativeTo: base)?.absoluteURL else { return }
        loadError = nil
        currentPath = normalized
        webView.load(URLRequest(url: target))
    }

    func reload() {
        loadError = nil
        if let current = webView.url, current.absoluteString != "about:blank" {
            webView.reload()
        } else if let initialURL {
            webView.load(URLRequest(url: initialURL))
        }
    }

    func goHome() {
        navigate(toPath: "/")
    }

    func clearCacheAndReload() {
        let types: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeFetchCache,
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) { [weak self] in
            Task { @MainActor in
                self?.reload()
            }
        }
    }

    func handleDidBecomeActive(serverURL: URL) {
        if initialURL == nil {
            return
        }
        if webView.url == nil || webView.url?.absoluteString == "about:blank" {
            webView.load(URLRequest(url: serverURL))
        }
    }

    private func isLocalServerURL(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "127.0.0.1" || host == "localhost"
    }

    private func isWebScheme(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    private func openExternally(_ url: URL) {
        if isWebScheme(url) {
            externalSheetURL = url
        } else {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var vc = keyWindow?.rootViewController
        while let presented = vc?.presentedViewController {
            vc = presented
        }
        return vc
    }
}

extension WebViewStore: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        loadError = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        loadError = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        reload()
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "about" || scheme == "blob" || scheme == "data" {
            decisionHandler(.allow)
            return
        }

        if !isWebScheme(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        if isLocalServerURL(url) {
            decisionHandler(.allow)
            return
        }

        // Allow OAuth redirects or iframe subframes, but open external user-tapped links in Safari sheet.
        if navigationAction.targetFrame?.isMainFrame == true {
            if let host = url.host?.lowercased(), host.hasSuffix("anilist.co") {
                decisionHandler(.allow)
                return
            }
            if navigationAction.navigationType == .linkActivated {
                openExternally(url)
                decisionHandler(.cancel)
                return
            }
        }

        decisionHandler(.allow)
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        // Ignore user-cancelled navigations and policy-interrupted loads (e.g. external links)
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 {
            return
        }
        isLoading = false
        loadError = error.localizedDescription
    }
}

extension WebViewStore: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }

        if isLocalServerURL(url) {
            let path = url.path.lowercased()
            if path.contains("/download") || path.contains("/export") || path.contains("/debug/pprof") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            } else {
                webView.load(navigationAction.request)
            }
            return nil
        }

        openExternally(url)
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: "Aniwatch", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presenter.present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: "Aniwatch", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        presenter.present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let presenter = topViewController() else {
            completionHandler(nil)
            return
        }
        let alert = UIAlertController(title: "Aniwatch", message: prompt, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        presenter.present(alert, animated: true)
    }
}

struct AniwatchWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
