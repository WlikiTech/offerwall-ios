import UIKit
import WebKit

/// The offerwall screen: a loader while the session opens, then Rewardrail's wall in a WKWebView. Rewardrail's own
/// pages stay inside; offers open in Safari or the App Store. The wall tells the app what happened through a script
/// message handler named "rewardrail" (ready, offer_started, close), which becomes `OfferwallDelegate` calls.
/// Presented by `Rewardrail.showOfferwall`; not meant to be made directly.
final class OfferwallViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private var web: WKWebView?
    private let loader = UIView()
    private var wallHost = ""
    private var shown = false
    private var failed = false
    private var finished = false

    override var prefersStatusBarHidden: Bool { Rewardrail.config?.fullscreen ?? false }

    /// The wall is a light page: dark status bar text over it, whatever the phone's appearance.
    override var preferredStatusBarStyle: UIStatusBarStyle { shown ? .darkContent : .default }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let config = Rewardrail.config else {
            return fail(RewardrailError(.notInitialized, "Call Rewardrail.initialize() first."))
        }
        view.backgroundColor = config.loaderBackgroundColor ?? .systemBackground

        let contentController = WKUserContentController()
        contentController.add(WeakMessageHandler(self), name: "rewardrail")
        let webConfig = WKWebViewConfiguration()
        webConfig.userContentController = contentController
        webConfig.allowsInlineMediaPlayback = true
        webConfig.mediaTypesRequiringUserActionForPlayback = .all
        webConfig.preferences.javaScriptCanOpenWindowsAutomatically = false
        let webView = WKWebView(frame: .zero, configuration: webConfig)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsLinkPreview = false
        // edge to edge: the wall (viewport-fit=cover) keeps its header and sheets clear of the notch and home bar itself
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = view.backgroundColor
        web = webView

        buildLoader(config)
        for v in [webView, loader] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: view.topAnchor), v.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: view.leadingAnchor), v.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }

        Rewardrail.openSession { [weak self] result in
            guard let self, !self.finished else { return }
            switch result {
            case let .opened(url, _):
                self.wallHost = url.host ?? ""
                webView.load(URLRequest(url: url))
            case let .failed(error):
                self.fail(error)
            }
        }
    }

    // MARK: navigation

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // pages inside a frame of the wall (not the top page) load as they are, if they are web pages
        if let frame = action.targetFrame, !frame.isMainFrame {
            let scheme = action.request.url?.scheme?.lowercased()
            return decisionHandler(scheme == "https" || scheme == "http" || action.request.url?.absoluteString == "about:blank" ? .allow : .cancel)
        }
        switch UrlRouter.route(action.request.url, wallHost: wallHost) {
        case .wall: decisionHandler(.allow)
        case .block: decisionHandler(.cancel)
        case .external:
            decisionHandler(.cancel)
            if let url = action.request.url { openOutside(url) }
        }
    }

    /// target=_blank and window.open: the wall's own pages in this view, the rest outside.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        switch UrlRouter.route(action.request.url, wallHost: wallHost) {
        case .wall: webView.load(action.request)
        case .external: action.request.url.map(openOutside)
        case .block: break
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loader.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loadFailed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loadFailed(error)
    }

    /// The web content process crashed: close the wall, not the app.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        close()
    }

    private func loadFailed(_ error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }   // a link we sent outside
        if !shown { fail(RewardrailError(.network, "The offerwall did not load: \(error.localizedDescription)")) }
    }

    private func openOutside(_ url: URL) {
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    // MARK: the wall's messages

    fileprivate func received(_ message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.host?.lowercased() == wallHost.lowercased(),
              let event = BridgeEvent.parse(message.body) else { return }
        switch event.event {
        case "ready":
            guard !shown else { return }
            shown = true
            loader.isHidden = true
            setNeedsStatusBarAppearanceUpdate()
            Rewardrail.delegate?.offerwallDidShow()
        case "offer_started":
            if let id = event.offerId { Rewardrail.delegate?.offerwallDidStartOffer(id) }
        case "close":
            close()
        default:
            break
        }
    }

    // MARK: closing

    private func close() {
        guard !finished else { return }
        finished = true
        dismiss(animated: true)
    }

    private func fail(_ error: RewardrailError) {
        guard !failed else { return }
        failed = true
        let delegate = Rewardrail.delegate
        finished = true
        if presentingViewController != nil {
            dismiss(animated: true) { delegate?.offerwallDidFail(error) }
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.dismiss(animated: false)
                delegate?.offerwallDidFail(error)
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed || presentingViewController == nil else { return }
        if shown { Rewardrail.delegate?.offerwallDidClose() }
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "rewardrail")
        web?.stopLoading()
        web?.navigationDelegate = nil
        web?.uiDelegate = nil
        web = nil
    }

    private func buildLoader(_ config: OfferwallConfig) {
        loader.backgroundColor = config.loaderBackgroundColor ?? .systemBackground
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        if let logo = config.loaderLogo {
            let image = UIImageView(image: logo)
            image.contentMode = .scaleAspectFit
            image.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([image.widthAnchor.constraint(equalToConstant: 72), image.heightAnchor.constraint(equalToConstant: 72)])
            stack.addArrangedSubview(image)
        }
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.startAnimating()
        stack.addArrangedSubview(spinner)
        loader.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: loader.centerXAnchor), stack.centerYAnchor.constraint(equalTo: loader.centerYAnchor)])
    }
}

/// WKUserContentController keeps its handlers strongly; this breaks the cycle with the view controller.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: OfferwallViewController?

    init(_ target: OfferwallViewController) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.received(message)
    }
}
