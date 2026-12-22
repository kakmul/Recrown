import SwiftUI

/// The Recrown mark: a phyllotaxis spiral of dots, the pattern of a hair whorl at the crown.
struct LogoMark: View {
    var color: Color = Theme.gold
    var dotCount = 46

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let goldenAngle = 2.39996322972865
            for index in 2..<dotCount {
                let fraction = (Double(index) + 0.5) / Double(dotCount)
                let distance = fraction.squareRoot() * radius * 0.86
                let angle = Double(index) * goldenAngle
                let diameter = radius * (0.07 + 0.13 * fraction)
                let rect = CGRect(
                    x: center.x + cos(angle) * distance - diameter / 2,
                    y: center.y + sin(angle) * distance - diameter / 2,
                    width: diameter,
                    height: diameter
                )
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The mark on its evergreen tile, as it appears on the Home Screen.
struct AppIconTile: View {
    var size: CGFloat = 38

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
            .fill(Color(red: 0.09, green: 0.275, blue: 0.227))
            .frame(width: size, height: size)
            .overlay {
                LogoMark(color: Color(red: 0.93, green: 0.745, blue: 0.385), dotCount: 40)
                    .padding(size * 0.13)
            }
            .accessibilityHidden(true)
    }
}
