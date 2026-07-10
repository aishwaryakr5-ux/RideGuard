import SwiftUI

/// Shared visual language for the app.
enum Theme {
    static let background = Color(red: 0.055, green: 0.070, blue: 0.098)
    static let backgroundElevated = Color(red: 0.086, green: 0.106, blue: 0.145)
    static let card = Color.white.opacity(0.06)
    static let cardStroke = Color.white.opacity(0.10)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)

    static func tierGradient(_ tier: RideAlertTier) -> LinearGradient {
        LinearGradient(
            colors: [tier.tint.opacity(0.9), tier.tint.opacity(0.45)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Reusable frosted card container.
struct GlassCard<Content: View>: View {
    var padding: CGFloat
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.cardStroke, lineWidth: 1)
            )
    }
}
