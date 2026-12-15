import SwiftUI
import WebKit

struct WebView: UIViewControllerRepresentable {
    let url: URL
    @Binding var isLoading: Bool
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    var reloadTrigger: Bool
    
    private let persistentToken = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6ImVlMjlmODU0LTNhZGMtNGNmNy04NzYxLTkzZTYxYWUwMTZiZSIsInR5cCI6InNlc3Npb24iLCJhdXRoX21ldGhvZCI6InBhc3N3b3JkIiwiYXV0aF90aW1lIjoxNzkzNjkwOTk4LCJzZXNzaW9uX3N0YW1wIjoiZWVlMjc0MjUtNzYyMy00YzM3LWI2MDItMmUxYWFiYTIwNzJjIiwibWZhX3ZlcmlmaWVkIjpmYWxzZSwiZXhwIjoxNzk2MTEwMTk4LCJqdGkiOiIxYWEyMDFhNC1mNzAwLTRmMTMtYTllNy04MjBhZTBjYjk5MTMiLCJpYXQiOjE3OTM2OTA5OTh9.NK809DoCJR2zkWWymmlnNP_4iGhqfX-M_tBaNZeO7rI"
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIViewController(context: Context) -> WebContainerViewController {
        let controller = WebContainerViewController()
        
        let config = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true
        config.websiteDataStore = WKWebsiteDataStore.default()
        
        // Auto-login script: inject token into localStorage so Open WebUI opens directly
        let autoLoginScript = """
        try {
            if (!localStorage.getItem('token') || localStorage.getItem('token') === 'null') {
                localStorage.setItem('token', '\(persistentToken)');
            }
        } catch(e) {}
        """
        let loginScript = WKUserScript(source: autoLoginScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(loginScript)
        
        // Touch to focus script for keyboard presentation
        let keyboardScript = """
        document.addEventListener('touchend', function(e) {
            var el = e.target;
            while (el && el !== document.body) {
                if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT' || el.isContentEditable || el.getAttribute('contenteditable') === 'true') {
                    el.focus();
                    break;
                }
                el = el.parentElement;
            }
        }, {passive: true});
        """
        let focusScript = WKUserScript(source: keyboardScript, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
        config.userContentController.addUserScript(focusScript)
        
        // Set Cookie
        if let cookie = HTTPCookie(properties: [
            .domain: "ai.iloveputinnnn.ru",
            .path: "/",
            .name: "token",
            .value: persistentToken,
            .secure: "TRUE",
            .expires: Date().addingTimeInterval(365 * 86400)
        ]) {
            config.websiteDataStore.httpCookieStore.setCookie(cookie)
        }
        
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = true
        webView.scrollView.keyboardDismissMode = .interactive
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        
        // Pull to refresh
        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl
        
        controller.webView = webView
        context.coordinator.webView = webView
        context.coordinator.controller = controller
        
        let request = URLRequest(url: url)
        webView.load(request)
        
        return controller
    }
    
    func updateUIViewController(_ uiViewController: WebContainerViewController, context: Context) {
        guard let webView = uiViewController.webView else { return }
        
        if webView.url != url && !context.coordinator.hasLoadedInitialURL {
            context.coordinator.hasLoadedInitialURL = true
            webView.load(URLRequest(url: url))
        }
        
        if reloadTrigger != context.coordinator.lastReloadTrigger {
            context.coordinator.lastReloadTrigger = reloadTrigger
            webView.reload()
        }
    }
    
    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebView
        weak var webView: WKWebView?
        weak var controller: WebContainerViewController?
        var hasLoadedInitialURL = false
        var lastReloadTrigger = false
        
        init(_ parent: WebView) {
            self.parent = parent
        }
        
        @objc func handleRefresh(_ sender: UIRefreshControl) {
            webView?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                sender.endRefreshing()
            }
        }
        
        // MARK: - WKNavigationDelegate
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
            updateNavState(webView)
        }
        
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
            updateNavState(webView)
            webView.scrollView.refreshControl?.endRefreshing()
        }
        
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
            updateNavState(webView)
            webView.scrollView.refreshControl?.endRefreshing()
        }
        
        private func updateNavState(_ webView: WKWebView) {
            parent.canGoBack = webView.canGoBack
            parent.canGoForward = webView.canGoForward
        }
        
        // MARK: - Media permissions for Voice Chat & Camera
        @available(iOS 15.0, *)
        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            decisionHandler(.grant)
        }
        
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { _ in completionHandler() }))
            controller?.present(alert, animated: true)
        }
        
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { _ in completionHandler(true) }))
            alert.addAction(UIAlertAction(title: "Отмена", style: .cancel, handler: { _ in completionHandler(false) }))
            controller?.present(alert, animated: true)
        }
    }
}

// MARK: - Dedicated WebContainerViewController
final class WebContainerViewController: UIViewController {
    var webView: WKWebView?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        if let webView = webView {
            view.addSubview(webView)
            webView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: view.topAnchor),
                webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ])
        }
    }
}
