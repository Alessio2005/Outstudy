import SwiftUI

/// Laadschermen in de vorm van de echte inhoud (skeletons), in plaats van een losse spinner.
///
/// - De vorm komt van de echte view met `.redacted(reason: .placeholder)`, zodat niets verspringt
///   als de gegevens binnenkomen.
/// - Een zachte glans loopt over de vlakken; met Beweging beperken staat die stil.
/// - VoiceOver hoort één keer "Laden" in plaats van nepnamen.
extension View {
    func skeleton(_ active: Bool = true) -> some View {
        modifier(SkeletonModifier(active: active))
    }
}

private struct SkeletonModifier: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        if active {
            content
                .redacted(reason: .placeholder)
                .overlay {
                    if !reduceMotion {
                        GeometryReader { proxy in
                            LinearGradient(colors: [.clear, Color.primary.opacity(0.08), .clear],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: proxy.size.width * 0.6)
                                .offset(x: phase * proxy.size.width * 1.4)
                        }
                        .mask(content.redacted(reason: .placeholder))
                        .allowsHitTesting(false)
                    }
                }
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1 }
                }
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("Laden"))
        } else {
            content
        }
    }
}

/// Ranglijst die nog laadt: vijf regels met dezelfde maten als `RankRow`.
struct LeaderboardSkeleton: View {
    var rows = 5

    var body: some View {
        ForEach(0..<rows, id: \.self) { index in
            RankRow(rank: index + 1, name: Self.names[index % Self.names.count], value: "0:00")
                .skeleton()
        }
    }

    /// Alleen voor de breedte van de grijze balk; wordt nooit getoond of voorgelezen.
    private static let names = ["xxxxxxxx", "xxxxxxxxxxx", "xxxxxx", "xxxxxxxxx", "xxxxxxx"]
}

/// Lijst die nog laadt (bijvoorbeeld geblokkeerde gebruikers).
struct ListRowSkeleton: View {
    var rows = 3

    var body: some View {
        ForEach(0..<rows, id: \.self) { index in
            HStack {
                Text(verbatim: String(repeating: "x", count: 8 + (index * 3) % 7))
                Spacer()
            }
            .frame(minHeight: Theme.Size.minTapTarget)
            .skeleton()
        }
    }
}
