import SwiftUI

public struct HabitGlassCardModifier: ViewModifier {
    private let tint: Color

    public init(tint: Color) {
        self.tint = tint
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        content
            .padding(12)
            .liquidGlass(tint: tint)
    }
}

public extension View {
    @ViewBuilder
    func liquidGlass(tint: Color) -> some View {
        if #available(iOS 26.0, watchOS 26.0, *) {
            self.glassEffect(.regular.tint(tint), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(tint.opacity(0.35), lineWidth: 1)
                )
        }
    }

    func habitGlassCard(tint: Color = .accentColor) -> some View {
        modifier(HabitGlassCardModifier(tint: tint))
    }
}
