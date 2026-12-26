import SwiftUI
import WebKit
import WanzaiCore

/// Visible, official WKWebView shell used for Zhiyun first-login sync and replay playback.
/// Security boundary: NEVER extracts/injects cookies from HzcuCookieJar or replays plaintext passwords.
struct WanzaiWebShellView: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let urlString: String
    let dismissLabel: String

    @State private var isLoading = true
    @State private var loadError: String?

    init(title: String, urlString: String, dismissLabel: String = "关闭") {
        self.title = title
        self.urlString = urlString
        self.dismissLabel = dismissLabel
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                if let url = URL(string: urlString),
                   let scheme = url.scheme?.lowercased(),
                   scheme == "https" || scheme == "http" {
                    ManagedWKWebView(url: url, isLoading: $isLoading, loadError: $loadError)
                        .ignoresSafeArea(edges: .bottom)
                } else {
                    ContentUnavailableView("无效网页地址", systemImage: "exclamationmark.triangle")
                }

                if isLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(WanzaiBrand.qingdaiTeal)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(dismissLabel) { dismiss() }
                }
            }
            .alert("网页加载失败", isPresented: Binding(
                get: { loadError != nil },
                set: { if !$0 { loadError = nil } }
            )) {
                Button("确定", role: .cancel) { loadError = nil }
            } message: {
                Text(loadError ?? "")
            }
        }
    }
}

private struct ManagedWKWebView: UIViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool
    @Binding var loadError: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, loadError: $loadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var isLoading: Bool
        @Binding var loadError: String?

        init(isLoading: Binding<Bool>, loadError: Binding<String?>) {
            _isLoading = isLoading
            _loadError = loadError
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            loadError = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadError = Redaction.redact(error.localizedDescription)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadError = Redaction.redact(error.localizedDescription)
        }
    }
}
