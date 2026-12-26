import Foundation
import WebKit
import WanzaiCore

/// Managed hidden WKWebView engine for ZFSoft JW (`ijw.hzcu.edu.cn`), which requires
/// real browser JS execution across both `/xtgl/login_slogin.html` and `/jwglxt/xtgl/login_slogin.html`.
@MainActor
final class JwWebEngine {
    static let baseURL = "https://ijw.hzcu.edu.cn"
    static let portalLoginPath = "/xtgl/login_slogin.html"
    static let functionalLoginPath = "/jwglxt/xtgl/login_slogin.html"

    private let dataStore: WKWebsiteDataStore
    private var webView: WKWebView?

    init(dataStore: WKWebsiteDataStore = .nonPersistent()) {
        self.dataStore = dataStore
    }

    func ensureWebView() -> WKWebView {
        if let webView { return webView }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore
        let view = WKWebView(frame: .zero, configuration: configuration)
        self.webView = view
        return view
    }

    /// Executes a same-origin `fetch` inside the JW document context using `callAsyncJavaScript`.
    func fetchText(path: String) async throws -> String {
        guard path.hasPrefix("/"), !path.hasPrefix("//") else {
            throw HzcuError.parse(message: "教务请求路径无效")
        }
        let view = ensureWebView()
        let script = """
        const response = await fetch(path, { credentials: 'same-origin' });
        return await response.text();
        """
        do {
            let result = try await view.callAsyncJavaScript(
                script,
                arguments: ["path": path],
                in: nil,
                contentWorld: .page
            )
            guard let text = result as? String else {
                throw HzcuError.parse(message: "教务页面返回内容异常")
            }
            return text
        } catch let error as HzcuError {
            throw error
        } catch {
            throw HzcuError.transport(message: "教务引擎请求失败", details: String(describing: type(of: error)))
        }
    }

    /// Clears JW cookies & website data on account switch or logout.
    func clearSessionData() async {
        webView?.stopLoading()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await dataStore.removeData(ofTypes: types, modifiedSince: .distantPast)
        webView = nil
    }
}
