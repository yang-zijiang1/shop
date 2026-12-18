import UIKit
import Capacitor
import WebKit

/// App root controller: Capacitor's bridge WebView plus a few native touches
/// (startup/loading overlay with retry, swipe back/forward, interactive keyboard
/// dismissal, dynamic status-bar style).
///
/// The app loads its storefront from https://tiktok.5g.in. If the phone has no
/// usable network (or the site is temporarily unreachable) the WebView used to
/// sit on a blank dark canvas, which customers reported as a "black screen".
/// The native overlay below always shows a branded loading state and a Retry
/// button on failure, so the app never looks dead.
class ViewController: CAPBridgeViewController, WKScriptMessageHandler {

    private static let storefrontURL = URL(string: "https://tiktok.5g.in/")!

    private let overlay = UIView()
    private let spinner = UIActivityIndicatorView(style: .large)
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    private var progressObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?
    private var timeoutWork: DispatchWorkItem?
    private var overlayHidden = false

    private static let themeScript = """
    (function () {
      function send() {
        try {
          var dark = !!document.querySelector('.auth-view')
            || !!document.getElementById('retry')
            || document.documentElement.classList.contains('dark');
          window.webkit.messageHandlers.tiktokTheme.postMessage(dark ? 'light' : 'dark');
        } catch (e) {}
      }
      document.addEventListener('DOMContentLoaded', send);
      window.addEventListener('hashchange', function () { setTimeout(send, 80); });
      window.addEventListener('pageshow', function () { setTimeout(send, 80); });
      setTimeout(send, 150);
      setTimeout(send, 700);
    })();
    """

    override func webView(with frame: CGRect, configuration: WKWebViewConfiguration) -> WKWebView {
        let userContent = configuration.userContentController
        userContent.add(self, name: "tiktokTheme")
        userContent.addUserScript(
            WKUserScript(source: Self.themeScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        return super.webView(with: frame, configuration: configuration)
    }

    override func capacitorDidLoad() {
        super.capacitorDidLoad()
        webView?.allowsBackForwardNavigationGestures = true
        webView?.scrollView.keyboardDismissMode = .interactive
        setupOverlay()
        observeLoading()
        scheduleTimeout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        overlay.frame = view.bounds
    }

    // MARK: - Startup overlay

    private func setupOverlay() {
        guard let host = webView else { return }
        overlay.frame = host.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor(red: 0.055, green: 0.051, blue: 0.071, alpha: 1.0)

        let iconView = UILabel()
        iconView.text = "♪"
        iconView.font = .systemFont(ofSize: 46, weight: .heavy)
        iconView.textColor = .white
        iconView.textAlignment = .center
        iconView.backgroundColor = UIColor(red: 0.996, green: 0.173, blue: 0.333, alpha: 1.0)
        iconView.layer.cornerRadius = 22
        iconView.layer.masksToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 84),
            iconView.heightAnchor.constraint(equalToConstant: 84)
        ])

        titleLabel.text = "TikTok Shop"
        titleLabel.font = .systemFont(ofSize: 27, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        spinner.color = .white
        spinner.hidesWhenStopped = false
        spinner.startAnimating()

        statusLabel.text = "Cargando… / Loading…"
        statusLabel.font = .systemFont(ofSize: 15, weight: .medium)
        statusLabel.textColor = UIColor(white: 1.0, alpha: 0.78)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        detailLabel.text = "No se pudo conectar.\nComprueba tu conexión e inténtalo de nuevo.\nUnable to connect. Check your network and try again."
        detailLabel.font = .systemFont(ofSize: 13, weight: .regular)
        detailLabel.textColor = UIColor(white: 1.0, alpha: 0.60)
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0
        detailLabel.isHidden = true

        retryButton.setTitle("Reintentar / Retry", for: .normal)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        retryButton.backgroundColor = UIColor(red: 0.996, green: 0.173, blue: 0.333, alpha: 1.0)
        retryButton.layer.cornerRadius = 23
        retryButton.layer.masksToBounds = true
        retryButton.isHidden = true
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            retryButton.widthAnchor.constraint(equalToConstant: 190),
            retryButton.heightAnchor.constraint(equalToConstant: 46)
        ])

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel, spinner, statusLabel, detailLabel, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: overlay.centerYAnchor, constant: -20),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: -28)
        ])
        stack.setCustomSpacing(6, after: iconView)
        stack.setCustomSpacing(10, after: statusLabel)
        if overlay.superview == nil {
            host.addSubview(overlay)
        }
    }

    private func observeLoading() {
        guard let host = webView else { return }
        progressObservation = host.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            DispatchQueue.main.async { self?.evaluate(webView) }
        }
        loadingObservation = host.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
            DispatchQueue.main.async { self?.evaluate(webView) }
        }
    }

    private func evaluate(_ webView: WKWebView) {
        guard !overlayHidden else { return }
        let host = webView.url?.host?.lowercased() ?? ""
        let scheme = webView.url?.scheme?.lowercased() ?? ""
        if host.hasSuffix("tiktok.5g.in") {
            if !webView.isLoading && webView.estimatedProgress >= 0.8 {
                revealWebView()
            }
            return
        }
        // Capacitor's bundled offline.html (capacitor://localhost/offline.html or
        // file://) means the remote storefront could not be loaded.
        if !webView.isLoading && (scheme == "capacitor" || scheme == "file" || host == "localhost") {
            let local = webView.url?.lastPathComponent.lowercased() ?? ""
            if local.contains("offline") || local == "index.html" || webView.url?.path == "/" {
                // Wait a beat: a redirect from the local error page back to the
                // remote site may still be starting.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    guard let self = self, !self.overlayHidden else { return }
                    if let currentHost = self.webView?.url?.host?.lowercased(), currentHost.hasSuffix("tiktok.5g.in") {
                        return
                    }
                    self.showError()
                }
            }
        }
    }

    private func scheduleTimeout() {
        timeoutWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, !self.overlayHidden else { return }
            self.showError()
        }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 18.0, execute: work)
    }

    private func revealWebView() {
        guard !overlayHidden else { return }
        overlayHidden = true
        timeoutWork?.cancel()
        UIView.animate(withDuration: 0.25, animations: {
            self.overlay.alpha = 0
        }, completion: { _ in
            self.overlay.removeFromSuperview()
        })
    }

    private func showError() {
        guard !overlayHidden else { return }
        if overlay.superview == nil, let host = webView {
            host.addSubview(overlay)
        }
        overlay.alpha = 1
        spinner.stopAnimating()
        statusLabel.text = "No se pudo cargar la página"
        detailLabel.isHidden = false
        retryButton.isHidden = false
    }

    private func showLoading() {
        overlayHidden = false
        if overlay.superview == nil, let host = webView {
            host.addSubview(overlay)
        }
        overlay.alpha = 1
        spinner.startAnimating()
        statusLabel.text = "Cargando… / Loading…"
        detailLabel.isHidden = true
        retryButton.isHidden = true
    }

    @objc private func retryTapped() {
        showLoading()
        scheduleTimeout()
        if let host = webView, let current = host.url, current.host?.hasSuffix("tiktok.5g.in") == true {
            host.reload()
        } else {
            webView?.load(URLRequest(url: Self.storefrontURL))
        }
    }

    // MARK: - Status bar theme bridge

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "tiktokTheme", let value = message.body as? String else { return }
        let style: UIStatusBarStyle = (value == "light") ? .lightContent : .darkContent
        DispatchQueue.main.async {
            self.setStatusBarStyle(style)
        }
    }
}
