import SwiftUI

// MARK: - Page furniture

/// The heading of a tab: a gold eyebrow over a serif title, with room for something on
/// the trailing side.
struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(eyebrow)
                Text(title)
                    .font(.serif(.largeTitle))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String) {
        self.init(eyebrow: eyebrow, title: title) { EmptyView() }
    }
}

struct SectionHeader: View {
    let title: String
    let icon: String
    /// A quiet link on the trailing side, such as "See all".
    var link: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(Theme.inkSecondary)
                .textCase(.uppercase)
                .tracking(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let link, let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(link)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct StatTile: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.brand)
                .accessibilityHidden(true)
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(.caption2, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }
}

struct PlusBadge: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 12))
                .accessibilityHidden(true)
            Text("Plus")
                .font(.system(.caption, weight: .bold))
        }
        .foregroundStyle(Theme.brand)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Theme.brand.opacity(0.1), in: Capsule())
        .accessibilityLabel("Recrown Plus")
    }
}

/// A ring that fills clockwise from the top.
struct ProgressRing: View {
    /// 0 to 1.
    var value: Double
    var lineWidth: CGFloat = 6
    var color: Color = Theme.brand
    var track: Color = Theme.stroke

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(value, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .animation(.smooth(duration: 0.5), value: value)
        .accessibilityHidden(true)
    }
}

/// A small rounded label, such as "Baseline" on a scan.
struct Tag: View {
    let text: String
    var color: Color = Theme.gold

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}

/// A hairline between the rows of a card.
struct RowDivider: View {
    var inset: CGFloat = 62

    var body: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

/// A symbol on its round tinted backing, as rows and notes lead with.
struct SymbolBadge: View {
    let symbol: String
    var color: Color = Theme.brand
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
    }
}

/// The check circle of a routine row.
struct CheckCircle: View {
    let isOn: Bool
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            Circle()
                .fill(isOn ? Theme.brand : Color.clear)
            Circle()
                .strokeBorder(isOn ? Theme.brand : Theme.inkTertiary.opacity(0.55), lineWidth: 1.5)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(Theme.onBrand)
                .opacity(isOn ? 1 : 0)
                .scaleEffect(isOn ? 1 : 0.4)
        }
        .frame(width: size, height: size)
        .animation(.snappy(duration: 0.22), value: isOn)
        .accessibilityHidden(true)
    }
}

// MARK: - Scan photos

/// One photo of a scan, as it was taken, read from the phone when it comes on screen.
struct ScanPhotoView: View {
    let scan: Scan
    let angle: ScanAngle
    var store = ScanStore.shared
    var maxPixel = 360
    var cornerRadius: CGFloat = 12

    @State private var image: UIImage?

    private struct Shown: Equatable {
        var scan: UUID
        var angle: ScanAngle
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Theme.surfaceAlt
            .aspectRatio(0.75, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .task(id: Shown(scan: scan.id, angle: angle)) {
                let scan = scan
                let angle = angle
                let store = store
                let maxPixel = maxPixel
                let loaded = await Task.detached(priority: .userInitiated) {
                    store.image(angle, in: scan, maxPixel: maxPixel)
                }.value
                withAnimation(.easeOut(duration: 0.2)) {
                    image = loaded
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(angle.title) photo")
    }
}

/// The photos of a scan, side by side.
struct ScanStrip: View {
    let scan: Scan
    var store = ScanStore.shared
    var spacing: CGFloat = 8
    var cornerRadius: CGFloat = 12

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(scan.photos, id: \.angle) { photo in
                ScanPhotoView(scan: scan, angle: photo.angle, store: store, cornerRadius: cornerRadius)
            }
        }
    }
}

/// The angles of a scan as a row of chips, one selected.
struct AnglePicker: View {
    let angles: [ScanAngle]
    @Binding var selection: ScanAngle

    var body: some View {
        HStack(spacing: 6) {
            ForEach(angles) { angle in
                let isSelected = angle == selection
                Button {
                    selection = angle
                } label: {
                    Text(Self.short(angle))
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(isSelected ? Theme.onBrand : Theme.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(isSelected ? Theme.brandFill : Theme.ink.opacity(0.05), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(angle.title)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    static func short(_ angle: ScanAngle) -> String {
        switch angle {
        case .front: "Front"
        case .left: "Left"
        case .right: "Right"
        case .top: "Top"
        case .back: "Back"
        }
    }
}

/// Keeps the page color behind the status bar, fading out below it, so a page that
/// scrolls doesn't run its content through the clock.
private struct StatusBarBacking: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            GeometryReader { geo in
                let inset = geo.safeAreaInsets.top
                LinearGradient(
                    stops: [
                        .init(color: Theme.bg, location: 0),
                        .init(color: Theme.bg, location: 0.8),
                        .init(color: Theme.bg.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: inset + 14)
                .offset(y: -inset)
            }
            .frame(height: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    /// A tab's page: the page color all the way out, and behind the status bar on top of
    /// whatever scrolls there.
    func tabPage() -> some View {
        self
            .scrollIndicators(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .modifier(StatusBarBacking())
    }

    /// The dark evergreen card behind the 3D moments inside the app.
    func stageCard(padding: CGFloat = 22) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ImmersiveBackdrop()
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .environment(\.colorScheme, .dark)
    }
}
