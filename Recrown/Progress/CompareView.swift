import SwiftUI

/// Two scans, one view of the head, one photo laid over the other with a divider to drag
/// between them. The photos are shown as they were taken, never the drawn pictures: next to a
/// photo, a drawing would show a difference that isn't there. Nothing is measured.
struct CompareView: View {
    let scans: [Scan]
    var store = ScanStore.shared
    /// What a scan is called: "Baseline", "Scan 3".
    var title: (Scan) -> String
    var onClose: () -> Void

    @State private var before: Scan
    @State private var after: Scan
    @State private var angle: ScanAngle
    @State private var split = 0.5
    @State private var images: [Side: UIImage] = [:]

    private enum Side {
        case before, after
    }

    /// What the two photos on screen belong to: they are read again when any of it changes.
    private struct Shown: Equatable {
        var before: UUID
        var after: UUID
        var angle: ScanAngle
    }

    init(
        scans: [Scan],
        store: ScanStore = .shared,
        before: Scan,
        after: Scan,
        angle: ScanAngle,
        title: @escaping (Scan) -> String,
        onClose: @escaping () -> Void
    ) {
        self.scans = scans
        self.store = store
        self.title = title
        self.onClose = onClose
        _before = State(initialValue: before)
        _after = State(initialValue: after)
        _angle = State(initialValue: angle)
    }

    /// The views both scans have a photo of.
    private var angles: [ScanAngle] {
        ScanAngle.allCases.filter { angle in
            before.photos.contains { $0.angle == angle } && after.photos.contains { $0.angle == angle }
        }
    }

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 8)

                HStack(spacing: 10) {
                    scanMenu(for: $before, label: "Before")
                    scanMenu(for: $after, label: "After")
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 16)

                slider
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 14)
                    .frame(maxHeight: .infinity)

                AnglePicker(angles: angles, selection: $angle)
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 14)

                Text("Drag the divider. Light, angle and hair length change how a photo looks.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 12)
                    .padding(.bottom, 12)
            }
        }
        .environment(\.colorScheme, .dark)
        .darkWindow()
        .task(id: Shown(before: before.id, after: after.id, angle: angle)) {
            let store = store
            let angle = angle
            let before = before
            let after = after
            let loaded = await Task.detached(priority: .userInitiated) {
                (
                    store.image(angle, in: before, maxPixel: 1400),
                    store.image(angle, in: after, maxPixel: 1400)
                )
            }.value
            var images: [Side: UIImage] = [:]
            images[.before] = loaded.0
            images[.after] = loaded.1
            self.images = images
        }
        .onChange(of: angles) { _, angles in
            if !angles.contains(angle), let first = angles.first {
                angle = first
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                WindowAppearance.leave()
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.ink.opacity(0.1), in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Close")
            Spacer()
            Text("Compare")
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Color.clear
                .frame(width: 44, height: 44)
        }
    }

    private func scanMenu(for selection: Binding<Scan>, label: String) -> some View {
        Menu {
            ForEach(scans) { scan in
                Button {
                    selection.wrappedValue = scan
                } label: {
                    let name = "\(title(scan)) · \(scan.date.formatted(date: .abbreviated, time: .omitted))"
                    if scan.id == selection.wrappedValue.id {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(Theme.gold)
                    Text(selection.wrappedValue.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityLabel("\(label): \(title(selection.wrappedValue))")
    }

    /// The later photo with the earlier one laid over its left part, up to the divider.
    private var slider: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack(alignment: .leading) {
                photo(images[.after])
                photo(images[.before])
                    .mask(alignment: .leading) {
                        Rectangle()
                            .frame(width: width * split)
                    }
                Rectangle()
                    .fill(.white)
                    .frame(width: 2)
                    .offset(x: width * split - 1)
                    .shadow(color: .black.opacity(0.4), radius: 3)
                Circle()
                    .fill(.white)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Image(systemName: "chevron.left.chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black.opacity(0.75))
                    }
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                    .offset(x: width * split - 20)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(shape)
            .overlay(alignment: .topLeading) {
                corner(title(before))
                    .opacity(split > 0.22 ? 1 : 0)
            }
            .overlay(alignment: .topTrailing) {
                corner(title(after))
                    .opacity(split < 0.78 ? 1 : 0)
            }
            .overlay {
                shape.strokeBorder(.white.opacity(0.12), lineWidth: 1)
            }
            .contentShape(shape)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        split = min(max(value.location.x / width, 0.04), 0.96)
                    }
            )
            .animation(.easeOut(duration: 0.15), value: split > 0.22)
            .animation(.easeOut(duration: 0.15), value: split < 0.78)
        }
        .aspectRatio(0.75, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("\(angle.title): \(title(before)) and \(title(after))")
        .accessibilityValue("\(Int((split * 100).rounded())) percent \(title(before))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: split = min(split + 0.1, 0.96)
            case .decrement: split = max(split - 0.1, 0.04)
            @unknown default: break
            }
        }
    }

    private func photo(_ image: UIImage?) -> some View {
        Color.black.opacity(0.35)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
    }

    private func corner(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.45), in: Capsule())
            .padding(12)
            .allowsHitTesting(false)
    }
}
