import Foundation
import Security

enum BezProvider: String, CaseIterable, Identifiable {
    case openAI, claude, compatible

    var id: String { rawValue }
    var name: String {
        switch self {
        case .openAI: return "OpenAI"
        case .claude: return "Claude"
        case .compatible: return "OpenAI-compatible"
        }
    }

    func endpoint(custom: String) -> URL? {
        switch self {
        case .openAI: return URL(string: "https://api.openai.com/v1/responses")
        case .claude: return URL(string: "https://api.anthropic.com/v1/messages")
        case .compatible:
            guard let c = URLComponents(string: custom.trimmingCharacters(in: .whitespacesAndNewlines)),
                  c.scheme?.lowercased() == "https", c.host != nil,
                  c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
                  c.path.hasSuffix("/chat/completions") else { return nil }
            return c.url
        }
    }
}

/// User-entered provider keys are separate from gateway pairing and never committed or logged.
enum BezProviderKeyStore {
    private static let service = "com.bezgravity.direct-provider-keys"

    private static func query(_ provider: BezProvider, endpoint: URL) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: provider.rawValue + "|" + endpoint.absoluteString]
    }

    static func get(_ provider: BezProvider, endpoint: URL) -> String? {
        var q = query(provider, endpoint: endpoint)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ key: String, provider: BezProvider, endpoint: URL) -> Bool {
        let q = query(provider, endpoint: endpoint)
        let value = Data(key.utf8)
        let status = SecItemUpdate(q as CFDictionary, [kSecValueData as String: value] as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var add = q
        add[kSecValueData as String] = value
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func remove(_ provider: BezProvider, endpoint: URL) -> Bool {
        let status = SecItemDelete(query(provider, endpoint: endpoint) as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

private final class BezProviderNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum BezProviderError: LocalizedError {
    case invalidResponse, status(Int), noText
    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The provider returned an invalid response."
        case .status(let status):
            switch status {
            case 401, 403: return "Provider access was denied. Check your account and API key."
            case 429: return "Provider rate or usage limit reached. Check your account."
            default: return "Provider returned HTTP \(status)."
            }
        case .noText: return "No text was returned by the selected model."
        }
    }
}

/// Direct, user-initiated text requests only. No tools, account scraping, proxying, or autonomous execution.
enum BezProviderClient {
    static func send(provider: BezProvider, endpoint: URL, apiKey: String,
                     model: String, prompt: String) async throws -> String {
        // A request must stay on the origin explicitly associated with its own API key.
        guard endpoint.scheme?.lowercased() == "https",
              endpoint.user == nil, endpoint.password == nil,
              provider.endpoint(custom: endpoint.absoluteString) == endpoint else {
            throw BezProviderError.invalidResponse
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 45
        configuration.timeoutIntervalForResource = 60
        let session = URLSession(configuration: configuration, delegate: BezProviderNoRedirect(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any]
        switch provider {
        case .openAI:
            request.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")
            body = ["model": model, "input": prompt, "max_output_tokens": 1024, "store": false]
        case .claude:
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            body = ["model": model, "messages": [["role": "user", "content": prompt]], "max_tokens": 1024]
        case .compatible:
            request.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")
            body = ["model": model, "messages": [["role": "user", "content": prompt]], "max_tokens": 1024]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw BezProviderError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw BezProviderError.status(http.statusCode) }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw BezProviderError.invalidResponse
        }
        let text: String
        switch provider {
        case .openAI:
            let output = json["output"] as? [[String: Any]] ?? []
            text = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }
                .filter { $0["type"] as? String == "output_text" }
                .compactMap { $0["text"] as? String }.joined(separator: "\n")
        case .claude:
            let content = json["content"] as? [[String: Any]] ?? []
            text = content.filter { $0["type"] as? String == "text" }
                .compactMap { $0["text"] as? String }.joined(separator: "\n")
        case .compatible:
            let choices = json["choices"] as? [[String: Any]] ?? []
            text = (choices.first?["message"] as? [String: Any])?["content"] as? String ?? ""
        }
        guard !text.isEmpty else { throw BezProviderError.noText }
        return text
    }
}
