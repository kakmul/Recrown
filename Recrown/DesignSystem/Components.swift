import SwiftUI

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration)
    }

    private struct PrimaryButtonBody: View {
        let configuration: ButtonStyle.Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(Theme.onBrand)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background {
                    // The disabled fill is a tint over the page color, so the button stays
                    // opaque when content scrolls underneath it.
                    Capsule().fill(Theme.bg)
                    Capsule().fill(Theme.brandFill.opacity(isEnabled ? 1 : 0.3))
                }
                .scaleEffect(configuration.isPressed ? 0.975 : 1)
                .animation(.snappy(duration: 0.18), value: configuration.isPressed)
                .animation(.smooth(duration: 0.25), value: isEnabled)
                .contentShape(Capsule())
        }
    }
}

/// The outlined partner of the primary button, for the lesser of two choices side by side.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.ink.opacity(configuration.isPressed ? 0.12 : 0.05), in: Capsule())
            .overlay {
                Capsule().strokeBorder(Theme.ink.opacity(0.28), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

/// A smaller pill for two actions side by side inside a card: filled when prominent,
/// outlined otherwise.
struct CompactButtonStyle: ButtonStyle {
    var isProminent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(isProminent ? Theme.onBrand : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                if isProminent {
                    Capsule().fill(Theme.brandFill)
                } else {
                    Capsule().fill(Theme.ink.opacity(configuration.isPressed ? 0.12 : 0.05))
                    Capsule().strokeBorder(Theme.ink.opacity(0.28), lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(Theme.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .opacity(configuration.isPressed ? 0.55 : 1)
            .contentShape(Rectangle())
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - Text

struct Eyebrow: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption, weight: .semibold))
            .tracking(1.5)
            .foregroundStyle(Theme.gold)
    }
}

// MARK: - Options

enum SelectionStyle {
    case single
    case multiple
}

struct SelectionIndicator: View {
    let isSelected: Bool
    var style: SelectionStyle = .single

    var body: some View {
        let radius: CGFloat = style == .single ? 12 : 7
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(isSelected ? Theme.brand : Color.clear)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(isSelected ? Theme.brand : Theme.inkTertiary.opacity(0.55), lineWidth: 1.5)
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.onBrand)
                .opacity(isSelected ? 1 : 0)
                .scaleEffect(isSelected ? 1 : 0.4)
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

struct OptionRow: View {
    let title: String
    var subtitle: String? = nil
    var badge: String? = nil
    let isSelected: Bool
    var style: SelectionStyle = .single
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        if let badge {
                            Text(badge.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(Theme.gold)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Theme.gold.opacity(0.14), in: Capsule())
                        }
                    }
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

                SelectionIndicator(isSelected: isSelected, style: style)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(minHeight: 60)
            .background(isSelected ? Theme.selectedFill : Theme.surface, in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Theme.brand : Theme.stroke, lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(PressScaleStyle())
        .animation(.snappy(duration: 0.22), value: isSelected)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Layout

/// The shared layout of a question screen: eyebrow, serif title, optional subtitle, then content.
struct QuestionScaffold<Content: View>: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(eyebrow)
                Text(title)
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                }
                content
                    .padding(.top, 26)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 18)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }
}

struct ProgressBar: View {
    var value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.stroke)
                Capsule()
                    .fill(Theme.brand)
                    .frame(width: max(6, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 5)
        .animation(.smooth(duration: 0.45), value: value)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}

// MARK: - Entrance

private struct Reveal: ViewModifier {
    let shown: Bool
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .animation(.smooth(duration: 0.55).delay(delay), value: shown)
    }
}

extension View {
    /// Fades and lifts a piece of a screen into place as the screen arrives.
    func reveal(_ shown: Bool, delay: Double) -> some View {
        modifier(Reveal(shown: shown, delay: delay))
    }
}
