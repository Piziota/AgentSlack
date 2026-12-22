import SwiftUI

enum AppTheme {
    static let brand = Color(hex: "3D2B6B")
    static let brandSoft = Color(hex: "5B4B8A")
    static let accent = Color(hex: "6D5EF6")
    static let userBubble = Color(hex: "6D5EF6")

    static let reactionChoices = ["👍", "❤️", "😂", "🎉", "✅", "👀"]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let value = UInt64(cleaned, radix: 16) ?? 0
        let red: Double
        let green: Double
        let blue: Double
        switch cleaned.count {
        case 6:
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
        default:
            red = 0.42
            green = 0.37
            blue = 0.96
        }
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}

extension Agent {
    var accentColor: Color { Color(hex: accentColorHex) }
}

struct AgentAvatarView: View {
    var agent: Agent?
    var size: CGFloat = 36
    var fallbackSymbol: String = "person.fill"
    var fallbackColor: Color = AppTheme.accent

    var body: some View {
        let color = agent?.accentColor ?? fallbackColor
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(color.gradient)
            Image(systemName: agent?.avatarSymbol ?? fallbackSymbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct RoleBadge: View {
    var text: String
    var color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }
}
