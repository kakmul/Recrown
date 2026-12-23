import SwiftUI
import UIKit

/// Recrown's visual language: warm ivory, deep evergreen and a crown-gold accent.
/// Every color lives in `Assets.xcassets/Colors` with a light and a dark variant.
enum Theme {
    static let bg = Color("Background")
    static let surface = Color("Surface")
    static let surfaceAlt = Color("SurfaceAlt")
    static let ink = Color("Ink")
    static let inkSecondary = Color("InkSecondary")
    static let inkTertiary = Color("InkTertiary")
    static let stroke = Color("Stroke")
    /// Accents, selected outlines and highlighted scalp zones.
    static let brand = Color("Brand")
    /// Fill of the primary button.
    static let brandFill = Color("BrandFill")
    /// Text and icons placed on `brand` or `brandFill`.
    static let onBrand = Color("OnBrand")
    static let gold = Color("Gold")
    static let selectedFill = Color("SelectedFill")
    /// The dark evergreen of the immersive stage; the same in light and dark mode.
    static let stage = Color(red: 0.043, green: 0.114, blue: 0.094)

    static let screenPadding: CGFloat = 24
    static let cardRadius: CGFloat = 20
}

extension Font {
    /// The serif display face used for headlines.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif, weight: weight)
    }
}

/// The dark evergreen stage behind the moments that are about a scan (welcome, scan explainer,
/// plan building, a scan's own page).
struct ImmersiveBackdrop: View {
    var body: some View {
        ZStack {
            Theme.stage
            RadialGradient(
                colors: [Color(red: 0.11, green: 0.31, blue: 0.25).opacity(0.85), .clear],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 0,
                endRadius: 430
            )
        }
        .ignoresSafeArea()
    }
}

/// Forces the window (and with it the status bar) into dark appearance while an
/// immersive screen is showing, and hands control back to the system afterwards.
enum WindowAppearance {
    static func setDark(_ dark: Bool) {
        let style: UIUserInterfaceStyle = dark ? .dark : .unspecified
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows where window.overrideUserInterfaceStyle != style {
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    /// How many dark-stage screens are showing right now.
    private static var holders = 0

    /// For dark-stage screens that follow one another (scanner, scan summary, paywall): the
    /// window turns dark once the first has arrived and stays dark until the last has left,
    /// so the status bar doesn't flicker in between.
    static func hold() {
        holders += 1
        Task {
            // The screen being replaced may still be handing the window back.
            try? await Task.sleep(for: .milliseconds(600))
            if holders > 0 {
                setDark(true)
            }
        }
    }

    /// How many dark-stage screens have let go of the window and are still sliding away.
    private static var leaving = 0

    /// For a dark-stage screen that is about to slide away: lets go of the window now, as
    /// the slide starts. Waiting until the screen is gone would show the light page under
    /// it in dark colors for the length of the slide.
    static func leave() {
        guard holders > 0 else { return }
        holders -= 1
        leaving += 1
        if holders == 0 {
            setDark(false)
        }
    }

    static func release() {
        // A screen that let go when it started to leave has nothing left to hand back.
        if leaving > 0 {
            leaving -= 1
            return
        }
        holders = max(0, holders - 1)
        Task {
            // The next dark screen may be arriving in this same moment.
            try? await Task.sleep(for: .milliseconds(120))
            if holders == 0 {
                setDark(false)
            }
        }
    }
}

extension View {
    /// Keeps the window, and with it the status bar, dark while this screen is showing.
    func darkWindow() -> some View {
        onAppear {
            WindowAppearance.hold()
        }
        .onDisappear {
            WindowAppearance.release()
        }
    }

    /// The standard Recrown card: surface fill, hairline border, continuous corners.
    func card(padding: CGFloat = 18) -> some View {
        self
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            }
    }
}
