import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Het blokkeerscherm dat iOS toont als je een geblokkeerde app opent.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    /// Zelfde accentkleur als de app (AccentColor), met een lichtere variant in dark mode.
    private let accent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x18 / 255, green: 0xA0 / 255, blue: 0x90 / 255, alpha: 1)
            : UIColor(red: 0x0D / 255, green: 0x7C / 255, blue: 0x70 / 255, alpha: 1)
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration()
    }

    private func makeConfiguration() -> ShieldConfiguration {
        let title: String
        let subtitle: String

        if let session = FocusShared.activeSession(), session.shouldBlock() {
            let minutes = max(1, Int((session.phase().remaining / 60).rounded(.up)))
            title = L("Je zit in een studieblok", comment: "Blokkeerscherm, titel")
            subtitle = PrivacyText.shieldLines(
                task: session.task, minutesLeft: minutes, isPomodoro: session.plan.isPomodoro,
                strict: session.strict, showTask: FocusShared.showTaskName
            ).joined(separator: "\n")
        } else {
            title = L("Even niet", comment: "Blokkeerscherm, titel buiten een studieblok")
            subtitle = L("Deze app is nu geblokkeerd door FocusBlok.", comment: "Blokkeerscherm")
        }

        return ShieldConfiguration(
            backgroundBlurStyle: .systemThickMaterial,
            backgroundColor: nil,
            icon: UIImage(systemName: "hourglass")?.withTintColor(accent, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: title, color: .label),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: .secondaryLabel),
            primaryButtonLabel: ShieldConfiguration.Label(text: L("Terug naar studeren", comment: "Knop op het blokkeerscherm"), color: .white),
            primaryButtonBackgroundColor: accent,
            secondaryButtonLabel: nil
        )
    }
}
