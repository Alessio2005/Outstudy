import SwiftUI

/// Het Outstudy-merk: een focusring (de O van Outstudy) die rechtsboven openstaat, met daarin een
/// opengeslagen boek en een limoenkleurig focuspunt in de opening. Ring = focus, boek = studeren, opening
/// = ruimte om te beginnen. Dezelfde geometrie als `scripts/make_brand.py` (app-icoon en logo's).
///
/// Alle maten zijn fracties van een vierkant van 1024, zodat het merk op elke grootte scherp is.
struct BrandMark: View {
    enum Style {
        /// Ring en boek in de tekstkleur van het scherm, punt in limoen. Voor lichte en donkere achtergronden.
        case adaptive
        /// Alles wit, punt limoen: op een groen vlak (zoals het app-icoon).
        case onGreen
        /// Eén kleur, voor tinted en monochrome gebruik.
        case mono(Color)
    }

    var style: Style = .adaptive

    private var ringColor: Color {
        switch style {
        case .adaptive: return Theme.Colors.accent
        case .onGreen: return .white
        case .mono(let color): return color
        }
    }

    private var bookColor: Color {
        switch style {
        case .adaptive: return Theme.Colors.primaryText
        case .onGreen: return .white
        case .mono(let color): return color
        }
    }

    private var dotColor: Color {
        if case .mono(let color) = style { return color }
        return Theme.Colors.mint
    }

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let unit = size / 1024
            ZStack {
                // Ring: 310 graden, begint rechtsboven (-10 graden) en loopt met de klok mee.
                Circle()
                    .trim(from: 0, to: 310.0 / 360.0)
                    .rotation(.degrees(-10))
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 84 * unit, lineCap: .round))
                    .frame(width: 600 * unit, height: 600 * unit)

                BookShape()
                    .fill(bookColor)
                    .frame(width: size, height: size)

                Circle()
                    .fill(dotColor)
                    .frame(width: 112 * unit, height: 112 * unit)
                    .offset(x: 300 * unit * cos(.pi * 325 / 180), y: 300 * unit * sin(.pi * 325 / 180))
            }
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Opengeslagen boek: twee pagina's die vanaf de rug naar buiten omhoog lopen.
private struct BookShape: Shape {
    func path(in rect: CGRect) -> Path {
        let u = min(rect.width, rect.height) / 1024
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * u, y: rect.minY + y * u)
        }
        var path = Path()
        // Linker pagina.
        path.move(to: point(500, 478))
        path.addLine(to: point(356, 416))
        path.addLine(to: point(356, 566))
        path.addLine(to: point(500, 630))
        path.closeSubpath()
        // Rechter pagina (gespiegeld).
        path.move(to: point(524, 478))
        path.addLine(to: point(668, 416))
        path.addLine(to: point(668, 566))
        path.addLine(to: point(524, 630))
        path.closeSubpath()
        return path
    }
}

/// Merk met woordmerk. `compact` toont alleen het symbool.
struct BrandLogo: View {
    var compact = false
    var markSize: CGFloat = 44

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            BrandMark()
                .frame(width: markSize, height: markSize)
            if !compact {
                Text(verbatim: "Outstudy")
                    .font(.system(size: markSize * 0.62, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.Colors.primaryText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Outstudy"))
    }
}
