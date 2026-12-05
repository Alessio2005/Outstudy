import SwiftUI

extension View {
    /// Houdt een tekstveld onder het maximum en toont een teller zodra je in de buurt komt.
    func limitText(_ text: Binding<String>, to limit: Int) -> some View {
        modifier(LimitText(text: text, limit: limit))
    }
}

private struct LimitText: ViewModifier {
    @Binding var text: String
    let limit: Int

    func body(content: Content) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            content
                .onChange(of: text) { value in
                    let clamped = InputLimits.clamp(value, to: limit)
                    if clamped != value { text = clamped }
                }
            if text.count >= limit * 8 / 10 {
                Text("\(text.count)/\(limit)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(text.count >= limit ? Theme.Colors.warning : .secondary)
                    .accessibilityLabel("\(text.count) van maximaal \(limit) tekens")
            }
        }
    }
}
