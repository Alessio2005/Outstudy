import SwiftUI

/// Rij keuzeknoppen ("chips") voor één keuze uit een paar korte opties: onboardingvragen en de
/// duur van een blok. Gekozen = massief inktvlak met omgekeerde tekst (net als de hoofdknop),
/// niet gekozen = systeemvulling. De keuze hangt nooit alleen aan kleur: er staat een vinkje bij
/// en VoiceOver hoort "geselecteerd" (HIG Accessibility).
struct ChoiceChips<Value: Hashable>: View {
    struct Option: Identifiable {
        var value: Value
        var title: String
        var systemImage: String?
        var id: Value { value }
    }

    let options: [Option]
    @Binding var selection: Value?
    @ScaledMetric private var minWidth: CGFloat

    /// `minWidth` bepaalt hoeveel chips naast elkaar passen; kies hem zo dat het langste label
    /// op één regel past. Hij schaalt mee met Dynamic Type.
    init(options: [Option], selection: Binding<Value?>, minWidth: CGFloat = 100) {
        self.options = options
        _selection = selection
        _minWidth = ScaledMetric(wrappedValue: minWidth, relativeTo: .subheadline)
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: Theme.Spacing.s)],
                  alignment: .leading, spacing: Theme.Spacing.s) {
            ForEach(options) { option in
                chip(option)
            }
        }
    }

    private func chip(_ option: Option) -> some View {
        let selected = selection == option.value
        return Button {
            Haptics.selection()
            selection = option.value
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                if selected {
                    Image(systemName: "checkmark").font(.caption.weight(.bold)).accessibilityHidden(true)
                } else if let symbol = option.systemImage {
                    Image(systemName: symbol).font(.caption).accessibilityHidden(true)
                }
                Text(option.title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
            }
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .foregroundStyle(selected ? Theme.Colors.onAccent : Theme.Colors.primaryText)
            .padding(.horizontal, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
            .background(selected ? Theme.Colors.accent : Theme.Colors.fill,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
