import SwiftUI
import UIKit

private enum LegacyAccent: String, CaseIterable {
    case mint, blue, violet, pink, orange, indigo

    var name: String { rawValue.capitalized }

    var rgb: (light: UInt32, dark: UInt32) {
        switch self {
        case .mint: return (0x126B50, 0x78E5BF)
        case .blue: return (0x245BB0, 0xA1C7FF)
        case .violet: return (0x6746A3, 0xD6B9FF)
        case .pink: return (0x9E3F72, 0xFFABD6)
        case .orange: return (0x9C4816, 0xFFC19C)
        case .indigo: return (0x464FA7, 0xC0C4FF)
        }
    }

    private func color(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 255) / 255,
                green: CGFloat((v >> 8) & 255) / 255,
                blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    var primary: Color {
        let values = rgb
        return Color(UIColor { traits in
            self.color(traits.userInterfaceStyle == .dark ? values.dark : values.light)
        })
    }

    var onPrimary: Color {
        Color(UIColor { traits in traits.userInterfaceStyle == .dark ? .black : .white })
    }
}

private struct LegacyGateway: Identifiable {
    let url: URL
    var id: String { url.absoluteString }

    init?(_ text: String) {
        guard let components = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.user == nil, components.password == nil, components.fragment == nil,
              let scheme = components.scheme?.lowercased(), let host = components.host,
              !host.isEmpty, let url = components.url else { return nil }
        if scheme == "http" {
            // HTTP is only accepted for a manually entered local-network gateway.
            // Remote gateways must use HTTPS and normal certificate validation.
            let parts = host.split(separator: ".").compactMap { Int($0) }
            let privateV4 = parts.count == 4 && parts.allSatisfy { (0...255).contains($0) } &&
                (parts[0] == 10 || parts[0] == 127 || (parts[0] == 192 && parts[1] == 168) ||
                 (parts[0] == 172 && (16...31).contains(parts[1])) || (parts[0] == 169 && parts[1] == 254))
            guard privateV4 || host.lowercased().hasSuffix(".local") || host == "localhost" else { return nil }
        } else if scheme != "https" {
            return nil
        }
        self.url = url
    }
}

struct LegacyHomeView: View {
    @State private var address = UserDefaults.standard.string(forKey: "legacy.gateway") ?? ""
    @State private var accent = LegacyAccent(rawValue: UserDefaults.standard.string(forKey: "legacy.accent") ?? "") ?? .mint
    @State private var activeGateway: LegacyGateway?
    @State private var validationError = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "bolt.circle.fill")
                            .font(.system(size: 46, weight: .medium))
                            .foregroundColor(accent.primary)
                            .accessibilityHidden(true)
                        Text("BezGravity").font(.system(size: 38, weight: .bold, design: .rounded))
                        Text("Legacy preview • @gotovoid")
                            .font(.headline)
                            .foregroundColor(accent.primary)
                        Text("Connect to your own Multigravity gateway. The authenticated web interface opens inside the app; the full native port is still in development.")
                            .font(.body).foregroundColor(.secondary)
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(accent.primary.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Gateway").font(.title2).fontWeight(.semibold)
                        TextField("https://gateway.example", text: $address)
                            .keyboardType(.URL)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .padding(16)
                            .background(Color(UIColor.tertiarySystemFill))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        if validationError {
                            Text("Enter an HTTPS gateway URL, or an HTTP address on your local network.")
                                .font(.caption).foregroundColor(.red)
                        }
                        Button(action: openGateway) {
                            HStack {
                                Image(systemName: "arrow.right.circle.fill")
                                Text("Open gateway").fontWeight(.semibold)
                                Spacer()
                            }
                            .padding(16)
                            .foregroundColor(accent.onPrimary)
                            .background(accent.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(20)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Accent color").font(.title2).fontWeight(.semibold)
                        ForEach(LegacyAccent.allCases, id: \.self) { item in
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.72)) {
                                    accent = item
                                }
                                UserDefaults.standard.set(item.rawValue, forKey: "legacy.accent")
                            } label: {
                                HStack(spacing: 12) {
                                    RoundedRectangle(cornerRadius: accent == item ? 9 : 18, style: .continuous)
                                        .fill(item.primary)
                                        .frame(width: 36, height: 36)
                                    Text(item.name).foregroundColor(.primary)
                                    Spacer()
                                    if accent == item {
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(item.primary)
                                    }
                                }
                                .padding(8)
                                .background(accent == item ? item.primary.opacity(0.12) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .buttonStyle(PlainButtonStyle())
                            .accessibilityAddTraits(accent == item ? .isSelected : [])
                        }
                    }
                    .padding(20)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .padding(16)
            }
            .background(Color(UIColor.systemGroupedBackground).edgesIgnoringSafeArea(.all))
            .navigationBarTitle("Legacy", displayMode: .inline)
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(accent.primary)
        .sheet(item: $activeGateway) { gateway in
            GatewayWebPanel(url: gateway.url)
                .accentColor(self.accent.primary)
        }
    }

    private func openGateway() {
        guard let gateway = LegacyGateway(address) else {
            validationError = true
            return
        }
        validationError = false
        // Do not persist tokens, paths, or credentials from the entered gateway URL.
        var origin = URLComponents(url: gateway.url, resolvingAgainstBaseURL: false)
        origin?.path = ""
        origin?.query = nil
        UserDefaults.standard.set(origin?.url?.absoluteString, forKey: "legacy.gateway")
        activeGateway = gateway
    }
}
