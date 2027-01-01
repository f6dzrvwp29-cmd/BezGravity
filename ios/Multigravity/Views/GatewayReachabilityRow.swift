import SwiftUI
import Foundation

/// A one-shot, credential-free check of the gateway origin selected by the user.
/// It does not attempt login, follow redirects, or bypass TLS or access controls.
private final class GatewayReachabilityDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct GatewayReachabilityRow: View {
    let host: String
    let port: String
    let useTLS: Bool
    @State private var task: URLSessionDataTask?
    @State private var session: URLSession?
    @State private var testID = UUID()
    @State private var testing = false
    @State private var outcome: String?
    @State private var success = false

    private var endpoint: URL? {
        let cleanedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedHost.isEmpty, cleanedHost.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              cleanedHost.rangeOfCharacter(from: CharacterSet(charactersIn: "/@?#")) == nil,
              let number = Int(port), (1...65535).contains(number) else { return nil }
        let bracketed = cleanedHost.contains(":") && !cleanedHost.hasPrefix("[") ? "[\(cleanedHost)]" : cleanedHost
        let scheme = useTLS ? "https" : "http"
        guard let url = URL(string: "\(scheme)://\(bracketed):\(number)/"),
              url.host != nil, url.user == nil, url.password == nil, url.port == number else { return nil }
        return url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: check) {
                HStack(spacing: 10) {
                    if testing { ProgressView() }
                    else { Image(systemName: "network") }
                    Text("Test gateway connection", tableName: "M3Appearance")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                }
                .foregroundColor(.accentColor)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(endpoint == nil || testing)
            if let outcome {
                Text(outcome)
                    .font(.caption)
                    .foregroundColor(success ? .primary : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text(verbatim: outcome))
            }
        }
        .onChange(of: host) { _ in cancel() }
        .onChange(of: port) { _ in cancel() }
        .onChange(of: useTLS) { _ in cancel() }
        .onDisappear { cancel() }
    }

    private func local(_ key: String) -> String {
        NSLocalizedString(key, tableName: "M3Appearance", comment: "")
    }

    private func cancel() {
        testID = UUID()
        task?.cancel()
        session?.invalidateAndCancel()
        task = nil
        session = nil
        testing = false
        outcome = nil
    }

    private func check() {
        guard let url = endpoint else { return }
        cancel()
        let id = testID
        testing = true
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let currentSession = URLSession(configuration: config, delegate: GatewayReachabilityDelegate(), delegateQueue: nil)
        session = currentSession
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.httpMethod = "HEAD"
        let started = Date()
        let currentTask = currentSession.dataTask(with: request) { _, response, error in
            let code = (response as? HTTPURLResponse)?.statusCode
            let latency = Int(Date().timeIntervalSince(started) * 1000)
            DispatchQueue.main.async {
                guard self.testID == id else { currentSession.finishTasksAndInvalidate(); return }
                self.testing = false
                self.success = code != nil
                if let code {
                    if code == 401 || code == 403 {
                        self.outcome = String(format: self.local("Gateway reachable; access denied or authorization required (HTTP %d)."), code)
                    } else if (300..<400).contains(code) {
                        self.outcome = String(format: self.local("Gateway returned a redirect (HTTP %d). Open the authorized gateway address."), code)
                    } else {
                        self.outcome = String(format: self.local("Gateway replied: HTTP %d in %d ms. This does not verify pairing."), code, latency)
                    }
                } else if let failure = error as? URLError {
                    switch failure.code {
                    case .notConnectedToInternet: self.outcome = self.local("No network connection.")
                    case .timedOut: self.outcome = self.local("Gateway did not reply in time.")
                    case .cannotFindHost, .dnsLookupFailed: self.outcome = self.local("Gateway address could not be resolved.")
                    case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid: self.outcome = self.local("TLS connection failed. Check the gateway certificate.")
                    default: self.outcome = self.local("Gateway could not be reached. Check the address and network.")
                    }
                } else {
                    self.outcome = self.local("Gateway could not be reached. Check the address and network.")
                }
                self.task = nil
                self.session = nil
                currentSession.finishTasksAndInvalidate()
            }
        }
        task = currentTask
        currentTask.resume()
    }
}
