import SwiftUI
import UIKit

// The accent is deliberately independent of system/light/dark appearance.
enum M3ExpressiveAccent: String, CaseIterable, Identifiable {
    case mint, blue, violet, pink, orange, indigo, custom

    static let selectionKey = "m3ExpressiveAccent.selection"
    static let customKey = "m3ExpressiveAccent.customRGB"
    static let defaultCustomRGB = 0x78E5BF

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .mint: return "Mint"
        case .blue: return "Blue"
        case .violet: return "Violet"
        case .pink: return "Pink"
        case .orange: return "Orange"
        case .indigo: return "Indigo"
        case .custom: return "Custom"
        }
    }

    var seed: Int {
        switch self {
        case .mint: return 0x78E5BF
        case .blue: return 0x7CB4FF
        case .violet: return 0xBD99FF
        case .pink: return 0xFF91CD
        case .orange: return 0xFFAE73
        case .indigo: return 0xA1A7FF
        case .custom: return Self.defaultCustomRGB
        }
    }

    static func rgb(_ value: Int) -> UIColor {
        let v = min(0xFFFFFF, max(0, value))
        return UIColor(red: CGFloat((v >> 16) & 255) / 255,
                       green: CGFloat((v >> 8) & 255) / 255,
                       blue: CGFloat(v & 255) / 255,
                       alpha: 1)
    }

    private static func components(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return (0.47, 0.90, 0.75)
        }
        return (r, g, b)
    }

    static func hex(_ color: UIColor) -> Int {
        let (r, g, b) = components(color)
        func byte(_ value: CGFloat) -> Int {
            Int((min(1, max(0, value)) * 255).rounded())
        }
        return (byte(r) << 16) | (byte(g) << 8) | byte(b)
    }

    private static func blend(_ first: UIColor, _ second: UIColor, fraction: CGFloat) -> UIColor {
        let (r1, g1, b1) = components(first)
        let (r2, g2, b2) = components(second)
        return UIColor(red: r1 + (r2-r1)*fraction,
                       green: g1 + (g2-g1)*fraction,
                       blue: b1 + (b2-b1)*fraction, alpha: 1)
    }

    private static func luminance(_ color: UIColor) -> CGFloat {
        func linear(_ x: CGFloat) -> CGFloat {
            x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        let (r, g, b) = components(color)
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    private static func contrast(_ first: UIColor, _ second: UIColor) -> CGFloat {
        let x = luminance(first), y = luminance(second)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private static func accessiblePrimary(seed: UIColor, dark: Bool) -> UIColor {
        let background: UIColor = dark ? rgb(0x151519) : rgb(0xF9F9FC)
        let endpoint: UIColor = dark ? .white : .black
        if contrast(seed, background) >= 4.5 { return seed }
        // Find the lightest/darkest adjustment that meets WCAG AA on the base surface.
        var lower: CGFloat = 0, upper: CGFloat = 1
        for _ in 0..<18 {
            let middle = (lower + upper) / 2
            if contrast(blend(seed, endpoint, fraction: middle), background) >= 4.5 {
                upper = middle
            } else {
                lower = middle
            }
        }
        return blend(seed, endpoint, fraction: upper)
    }

    func primary(customRGB: Int) -> UIColor {
        let seedColor = Self.rgb(self == .custom ? customRGB : seed)
        return UIColor { traits in
            Self.accessiblePrimary(seed: seedColor, dark: traits.userInterfaceStyle == .dark)
        }
    }

    func onPrimary(customRGB: Int) -> Color {
        let primary = primary(customRGB: customRGB)
        return Color(UIColor { traits in
            let background = primary.resolvedColor(with: traits)
            return Self.contrast(.white, background) >= Self.contrast(.black, background) ? .white : .black
        })
    }

    func color(customRGB: Int) -> Color {
        Color(primary(customRGB: customRGB))
    }
}

private struct M3OnPrimaryKey: EnvironmentKey {
    static let defaultValue: Color = .white
}

extension EnvironmentValues {
    var m3OnPrimary: Color {
        get { self[M3OnPrimaryKey.self] }
        set { self[M3OnPrimaryKey.self] = newValue }
    }
}

enum M3ShapeTokens {
    static let section: CGFloat = 16
    static let card: CGFloat = 24
    static let tonalCard: CGFloat = 20
}

struct M3AccentRootModifier: ViewModifier {
    @AppStorage(M3ExpressiveAccent.selectionKey) private var selection = M3ExpressiveAccent.mint.rawValue
    @AppStorage(M3ExpressiveAccent.customKey) private var customRGB = M3ExpressiveAccent.defaultCustomRGB

    func body(content: Content) -> some View {
        let palette = M3ExpressiveAccent(rawValue: selection) ?? .mint
        let accent = palette.color(customRGB: customRGB)
        let styled = content
            .environment(\.m3OnPrimary, palette.onPrimary(customRGB: customRGB))
            .accentColor(accent)
        if #available(iOS 15.0, *) {
            styled.tint(accent)
        } else {
            styled
        }
    }
}

struct M3AccentSettingsRow: View {
    @AppStorage(M3ExpressiveAccent.selectionKey) private var selection = M3ExpressiveAccent.mint.rawValue
    @AppStorage(M3ExpressiveAccent.customKey) private var customRGB = M3ExpressiveAccent.defaultCustomRGB
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var customColor: Binding<Color> {
        Binding(get: { Color(M3ExpressiveAccent.rgb(customRGB)) },
                set: { newColor in
                    customRGB = M3ExpressiveAccent.hex(UIColor(newColor))
                    selection = M3ExpressiveAccent.custom.rawValue
                })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accent color", tableName: "M3Appearance")
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 12) {
                ForEach(M3ExpressiveAccent.allCases) { accent in
                    let selected = selection == accent.rawValue
                    let primary = accent.color(customRGB: customRGB)
                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.74)) {
                            selection = accent.rawValue
                        }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: selected ? 16 : 24)
                                    .fill(primary.opacity(0.17))
                                    .frame(width: 48, height: 48)
                                RoundedRectangle(cornerRadius: selected ? 11 : 16)
                                    .fill(primary)
                                    .frame(width: 30, height: 30)
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(accent.onPrimary(customRGB: customRGB))
                                }
                            }
                            Text(accent.label, tableName: "M3Appearance")
                                .font(.caption)
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityLabel(Text(accent.label, tableName: "M3Appearance"))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            ColorPicker(selection: customColor, supportsOpacity: false) {
                Text("Custom color", tableName: "M3Appearance")
            }
        }
        .padding(.vertical, 4)
    }
}
