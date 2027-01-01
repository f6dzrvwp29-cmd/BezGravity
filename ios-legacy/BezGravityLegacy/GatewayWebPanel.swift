import SwiftUI
import WebKit

struct GatewayWebPanel: View {
    let url: URL
    @Environment(\.presentationMode) private var presentation
    @State private var error: String?
    @State private var reloadID = UUID()

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if let error = error {
                    Text(error).font(.footnote).foregroundColor(.secondary).padding(10)
                }
                NativeGatewayWebView(url: url, error: $error)
                    .id(reloadID)
            }
            .navigationBarTitle(url.host ?? "Gateway", displayMode: .inline)
            .navigationBarItems(leading: Button("Close") { presentation.wrappedValue.dismiss() },
                                trailing: Button("Reload") { error = nil; reloadID = UUID() })
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

private struct NativeGatewayWebView: UIViewRepresentable {
    let url: URL
    @Binding var error: String?

    func makeCoordinator() -> Coordinator { Coordinator(error: $error) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // The gateway's own login and end-to-end encryption remain intact.
        // This client does not inject credentials or override certificate trust.
        configuration.websiteDataStore = .default()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        private var error: Binding<String?>
        init(error: Binding<String?>) { self.error = error }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError failure: Error) {
            if (failure as? URLError)?.code == .cancelled { return }
            error.wrappedValue = failure.localizedDescription
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError failure: Error) {
            if (failure as? URLError)?.code == .cancelled { return }
            error.wrappedValue = failure.localizedDescription
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            error.wrappedValue = nil
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // Only normal HTTP(S) web navigation. Do not execute arbitrary custom-scheme URLs.
            guard let scheme = navigationAction.request.url?.scheme?.lowercased(),
                  scheme == "https" || scheme == "http" || scheme == "about" else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
