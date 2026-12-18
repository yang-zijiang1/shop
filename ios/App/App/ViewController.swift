import UIKit
import Capacitor
import WebKit

/// App root controller: Capacitor's bridge WebView plus a few native touches
/// (swipe back/forward, interactive keyboard dismissal, dynamic status-bar style).
class ViewController: CAPBridgeViewController, WKScriptMessageHandler {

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
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "tiktokTheme", let value = message.body as? String else { return }
        let style: UIStatusBarStyle = (value == "light") ? .lightContent : .darkContent
        DispatchQueue.main.async {
            self.setStatusBarStyle(style)
        }
    }
}
