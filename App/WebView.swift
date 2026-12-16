import SwiftUI
import WebKit

/// Lets a SwiftUI screen reach the web view (for screenshots).
final class WebHolder: ObservableObject {
    var web: WKWebView?

    @MainActor
    func snapshot() async -> UIImage? {
        guard let w = web else { return nil }
        return await withCheckedContinuation { cont in
            w.takeSnapshot(with: nil) { image, _ in cont.resume(returning: image) }
        }
    }
}

struct WebView: UIViewRepresentable {
    var url: URL? = nil
    var dataFile: String? = nil     // a file inside the app's Data folder
    var fragment: String? = nil
    var desktop = false
    var holder: WebHolder? = nil

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        if desktop { cfg.defaultWebpagePreferences.preferredContentMode = .desktop }
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.isOpaque = false
        w.backgroundColor = Theme.bgUI
        w.scrollView.backgroundColor = Theme.bgUI
        if desktop {
            w.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        }
        holder?.web = w
        if let f = dataFile {
            let dir = AppData.dataURL
            var target = dir.appendingPathComponent(f)
            if let frag = fragment, let u = URL(string: target.absoluteString + "#" + frag) { target = u }
            w.loadFileURL(target, allowingReadAccessTo: dir)
        } else if let u = url {
            w.load(URLRequest(url: u))
        }
        return w
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
