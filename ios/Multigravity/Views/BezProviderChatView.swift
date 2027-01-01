import SwiftUI

struct BezProviderChatView: View {
    @State private var provider = BezProvider.openAI
    @State private var customEndpoint = ""
    @State private var model = ""
    @State private var key = ""
    @State private var prompt = ""
    @State private var answer = ""
    @State private var status = ""
    @State private var busy = false
    @State private var request: Task<Void, Never>?
    @Environment(\.m3OnPrimary) private var m3OnPrimary

    private var endpoint: URL? { provider.endpoint(custom: customEndpoint) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Direct providers").font(.largeTitle.bold())
                Text("Requests go directly to the selected provider. Use your own authorized API key; billing and access are set by that provider.")
                    .font(.subheadline).foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Provider", selection: $provider) {
                        ForEach(BezProvider.allCases) { p in Text(p.name).tag(p) }
                    }
                    .pickerStyle(.segmented)
                    if provider == .compatible {
                        TextField("HTTPS chat completions endpoint", text: $customEndpoint)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .padding(12).background(Color.primary.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    TextField("Model ID", text: $model)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .padding(12).background(Color.primary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    SecureField("API key (optional if saved)", text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .padding(12).background(Color.primary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    HStack {
                        Button("Save key") {
                            guard let endpoint, !key.isEmpty else { return }
                            if BezProviderKeyStore.set(key, provider: provider, endpoint: endpoint) {
                                key = ""
                                status = "Key saved in this device's Keychain."
                            } else { status = "Could not save key." }
                        }.disabled(endpoint == nil || key.isEmpty || busy)
                        Spacer()
                        Button("Remove saved key", role: .destructive) {
                            guard let endpoint else { return }
                            status = BezProviderKeyStore.remove(provider, endpoint: endpoint) ? "Saved key removed." : "Could not remove key."
                            key = ""
                        }.disabled(endpoint == nil || busy)
                    }
                    Text("No API key is shipped with BezGravity. Do not share personal keys.")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(16).background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                VStack(alignment: .leading, spacing: 10) {
                    Text("Prompt").font(.headline)
                    TextEditor(text: $prompt)
                        .frame(minHeight: 100)
                        .padding(8)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.accentColor.opacity(0.3)))
                    Button(action: send) {
                        HStack {
                            if busy { ProgressView() }
                            Text(busy ? "Sending…" : "Send (API billing)").fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "arrow.up.circle.fill")
                        }
                        .padding(14).foregroundColor(m3OnPrimary)
                        .background(Color.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.plain)
                    .disabled(busy || endpoint == nil || model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (key.isEmpty && savedKeyMissing))
                    if !status.isEmpty { Text(status).font(.caption).foregroundColor(.secondary) }
                    if !answer.isEmpty {
                        Text(answer).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14).background(Color.accentColor.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                }
                .padding(16).background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                VStack(alignment: .leading, spacing: 8) {
                    Text("Codex and ChatGPT accounts").font(.headline)
                    Text("This screen sends text through provider APIs; it does not connect your ChatGPT history or control local Codex sessions. Native Codex integration requires the authorized app server.")
                        .font(.caption).foregroundColor(.secondary)
                    Link("Codex documentation", destination: URL(string: "https://developers.openai.com/codex/sdk")!)
                }
                .padding(16).background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Providers")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: provider) { _ in reset() }
        .onChange(of: customEndpoint) { _ in reset() }
        .onDisappear { request?.cancel(); request = nil; key = "" }
    }

    private var savedKeyMissing: Bool {
        guard let endpoint else { return true }
        return BezProviderKeyStore.get(provider, endpoint: endpoint) == nil
    }

    private func reset() {
        request?.cancel(); request = nil
        busy = false
        key = ""; prompt = ""; answer = ""; status = ""; model = ""
    }

    private func send() {
        guard let endpoint,
              let apiKey = key.isEmpty ? BezProviderKeyStore.get(provider, endpoint: endpoint) : key,
              !apiKey.isEmpty else { return }
        let p = provider, selectedModel = model, input = prompt
        busy = true; status = ""; answer = ""
        request = Task {
            do {
                let response = try await BezProviderClient.send(provider: p, endpoint: endpoint, apiKey: apiKey, model: selectedModel, prompt: input)
                guard !Task.isCancelled else { return }
                answer = response
                status = "Completed."
            } catch {
                guard !Task.isCancelled else { return }
                status = error.localizedDescription
            }
            busy = false
        }
    }
}
