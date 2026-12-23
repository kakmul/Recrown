import SwiftUI

/// The person's own portrait on the dark stage, with nothing behind them: the head large, the
/// shoulders trailing off below and a scan line travelling over the hair, laid out the way
/// `HeadPicture` lays out the example head.
struct PortraitPicture: View {
    let cutout: PortraitCutout
    /// Points below the frame the shoulders may spill into and dissolve in.
    var bleed: CGFloat = 0
    /// What the picture is, for someone who can't see it.
    var label = "Your portrait, drawn by AI from your photos"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        Color.clear
            .overlay {
                GeometryReader { geo in
                    let place = HeadPlace(width: geo.size.width, height: geo.size.height - bleed)
                    let picture = Self.picture(of: cutout, in: place)
                    ZStack(alignment: .topLeading) {
                        Image(uiImage: cutout.image)
                            .resizable()
                            .interpolation(.high)
                            .mask { Self.edges(fading: min(max(cutout.margin, 0.02), 0.09)) }
                            .frame(width: picture.width, height: picture.height)
                            .offset(x: picture.minX, y: picture.minY)
                        TimelineView(.animation(paused: reduceMotion)) { context in
                            let moment = HeadMoment.at(
                                context.date.timeIntervalSince(start),
                                look: .thinning,
                                isStill: reduceMotion
                            )
                            ring(at: moment, in: place, over: picture)
                        }
                    }
                }
                .mask { EdgeFade(bleed: bleed) }
                .padding(.bottom, -bleed)
            }
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isImage)
    }

    /// Where the whole picture goes for the head to sit in the middle of the frame.
    static func picture(of cutout: PortraitCutout, in place: HeadPlace) -> CGRect {
        let head = HeadPlace.unit * place.frameHeight
        let height = head / cutout.frame.height
        let width = height * cutout.aspect
        return CGRect(
            x: place.center.x - cutout.frame.center * width,
            y: place.center.y - head / 2 - cutout.frame.top * height,
            width: width,
            height: height
        )
    }

    private func ring(at moment: HeadMoment, in place: HeadPlace, over picture: CGRect) -> some View {
        let head = HeadPlace.unit * place.frameHeight
        let y = place.center.y - moment.height * head
        let edges = cutout.edges(at: (y - picture.minY) / picture.height)
        let half = (edges.right - edges.left) / 2 * picture.width
        return ScanRing(
            strength: moment.scan,
            center: CGPoint(x: picture.minX + (edges.left + edges.right) / 2 * picture.width, y: y),
            // A little wider than the hair, and seen from slightly above. A head is deeper
            // than it is wide.
            halfSize: CGSize(width: half * 1.1 + 0.012 * head, height: (half * 1.3 + 0.012 * head) * 0.16)
        )
    }

    /// The shoulders run off the picture at the bottom and sometimes at the sides; they
    /// dissolve there instead of being cut. `side` is the share of the width that takes, which
    /// must not reach the head.
    private static func edges(fading side: Double) -> some View {
        LinearGradient(
            stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 0.98)],
            startPoint: .top,
            endPoint: .bottom
        )
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: side),
                    .init(color: .black, location: 1 - side),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}

/// The head from straight above, on its own in the middle of the stage. It has no shoulders to
/// dissolve, and a scan line around the brow makes no sense from up here.
private struct TopPicture: View {
    let cutout: PortraitCutout
    var bleed: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let size = CGSize(width: geo.size.width, height: geo.size.height - bleed)
            let place = Self.place(of: cutout, within: CGSize(width: 0.9, height: 0.86), in: size)
            Image(uiImage: cutout.image)
                .resizable()
                .interpolation(.high)
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
        }
        .allowsHitTesting(false)
    }

    /// Where the whole picture goes for the head to fill `share` of the frame, in its middle.
    static func place(of cutout: PortraitCutout, within share: CGSize, in size: CGSize) -> CGRect {
        let box = cutout.bounds
        let height = max(min(size.width * share.width / (box.width * cutout.aspect), size.height * share.height / box.height), 1)
        let width = height * cutout.aspect
        return CGRect(x: size.width / 2 - box.midX * width, y: size.height / 2 - box.midY * height, width: width, height: height)
    }
}

/// One view of a scan, large on the dark stage: as it was drawn once that is there, and the
/// photo it is drawn from until then. A scan that nothing was drawn of shows its photos.
struct PortraitStage: View {
    let scan: Scan
    /// Nil for the view that stands for the whole scan.
    var angle: ScanAngle?
    var store = ScanStore.shared
    var bleed: CGFloat = 0
    /// Shows the photo as it was taken, drawn or not.
    var showsPhoto = false
    /// Lets a line of light travel over the photo while it stands in for the portrait.
    var isScanning = false
    var studio = PortraitStudio.shared

    var body: some View {
        let angle = angle ?? scan.cover
        let picture = showsPhoto ? nil : studio.picture(angle, of: scan)
        ZStack {
            if let picture {
                Group {
                    if angle == .top {
                        TopPicture(cutout: picture, bleed: bleed)
                    } else {
                        PortraitPicture(cutout: picture, bleed: bleed)
                    }
                }
                .id(angle)
                .transition(.opacity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PortraitWords.label(angle))
                .accessibilityAddTraits(.isImage)
            } else if !showsPhoto, studio.isFetching(angle, of: scan, in: store) {
                Color.clear
            } else {
                ScanStagePhoto(scan: scan, angle: angle, store: store, isScanning: isScanning)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: picture)
    }
}

/// One view of a scan as a tile: as it was drawn once that is there, and the photo it is drawn
/// from until then. Only a first scan is drawn; the later ones show their photos.
///
/// Where two scans are compared, the photos are shown instead: a drawing next to a photo
/// would show a difference that isn't there.
struct ScanPictureView: View {
    let scan: Scan
    let angle: ScanAngle
    var store = ScanStore.shared
    /// The size the photo is read at.
    var maxPixel = 360
    var cornerRadius: CGFloat = 12
    /// Shows the photo as it was taken, drawn or not.
    var showsPhoto = false
    var studio = PortraitStudio.shared

    var body: some View {
        let picture = showsPhoto ? nil : studio.picture(angle, of: scan)
        ZStack {
            if let picture {
                tile {
                    GeometryReader { geo in
                        let place = Self.place(of: picture, angle: angle, in: geo.size)
                        Image(uiImage: picture.image)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: place.width, height: place.height)
                            .offset(x: place.minX, y: place.minY)
                    }
                }
            } else if !showsPhoto, studio.isFetching(angle, of: scan, in: store) {
                tile { Color.clear }
            } else {
                ScanPhotoView(scan: scan, angle: angle, store: store, maxPixel: maxPixel, cornerRadius: cornerRadius)
                    .overlay {
                        if !showsPhoto, studio.isDrawing(angle, of: scan) {
                            // Says that the photo isn't what will stay here.
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(.black.opacity(0.5))
                                .overlay { ProgressView().controlSize(.small).tint(.white) }
                        }
                    }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: picture)
    }

    private func tile(@ViewBuilder picture: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return Self.backdrop
            .aspectRatio(0.75, contentMode: .fit)
            .overlay { picture() }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .transition(.opacity)
            .accessibilityElement()
            .accessibilityLabel(PortraitWords.label(angle))
    }

    /// Where the whole picture goes in a tile: the heads equally large with their hair at the
    /// same height, and the shoulders reaching every edge below. From above there is only the
    /// head, which goes in the middle.
    static func place(of cutout: PortraitCutout, angle: ScanAngle, in size: CGSize) -> CGRect {
        if angle == .top {
            return TopPicture.place(of: cutout, within: CGSize(width: 0.88, height: 0.8), in: size)
        }
        let height = max(size.height * 0.66 / cutout.frame.height, size.width / cutout.aspect, size.height)
        let width = height * cutout.aspect
        return CGRect(
            x: min(max(size.width / 2 - cutout.frame.center * width, size.width - width), 0),
            y: max(size.height * 0.1 - cutout.frame.top * height, size.height - height),
            width: width,
            height: height
        )
    }

    /// The stage's green, light enough for dark hair to stand out on it.
    private static let backdrop = LinearGradient(
        colors: [Color(red: 0.2, green: 0.44, blue: 0.36), Color(red: 0.09, green: 0.27, blue: 0.21)],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// The views of a scan in a row.
struct PortraitStrip: View {
    let scan: Scan
    var store = ScanStore.shared
    var spacing: CGFloat = 8
    var cornerRadius: CGFloat = 12
    /// The view that is shown large next to the row: a tap on another one changes it. Nil
    /// where the row is only looked at.
    var selection: Binding<ScanAngle>?

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(scan.photos, id: \.angle) { photo in
                let tile = ScanPictureView(scan: scan, angle: photo.angle, store: store, cornerRadius: cornerRadius)
                if let selection {
                    let isSelected = selection.wrappedValue == photo.angle
                    Button {
                        selection.wrappedValue = photo.angle
                    } label: {
                        tile.overlay {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(Theme.gold, lineWidth: 2)
                                .opacity(isSelected ? 1 : 0)
                        }
                        .animation(.snappy(duration: 0.2), value: isSelected)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(photo.angle.title) view")
                        .accessibilityHint("Shows this view large")
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                    }
                    .buttonStyle(PressScaleStyle())
                } else {
                    tile
                }
            }
        }
    }
}

// MARK: - Zoom

extension View {
    /// Lets the picture on the stage be pinched larger and smaller, and moved around while it
    /// is larger; a double tap goes in and back out. Nothing is added to the page: the picture
    /// grows where it stands. Goes on the stage after its frame.
    ///
    /// - Parameters:
    ///   - bleed: Points below the frame the picture already spills into.
    ///   - top: Points at the top of the frame that lie under something else, a header for
    ///     one, and that the enlarged picture stays out of.
    ///   - view: Going back to the whole picture when this changes: another view was chosen.
    func stageZoom(bleed: CGFloat = 0, top: CGFloat = 0, resetOn view: ScanAngle) -> some View {
        modifier(StageZoom(bleed: bleed, top: top, view: view))
    }
}

/// How large the picture is and where it has been moved to.
nonisolated struct StagePlacement: Equatable, Sendable {
    var scale: CGFloat = 1
    var offset = CGSize.zero

    /// The largest the picture gets.
    static let most: CGFloat = 4
    /// What a double tap goes to.
    static let tapped: CGFloat = 2.5

    var isEnlarged: Bool {
        scale > 1
    }

    /// This placement after a pinch by `factor` around `point`, in a frame of `size`: what
    /// was under the fingers stays under them. `give` lets it go a little past the limits
    /// while the fingers are down.
    func pinched(by factor: CGFloat, around point: CGPoint, in size: CGSize, give: CGFloat = 0) -> StagePlacement {
        let next = min(max(scale * factor, 1 - give), Self.most * (1 + give))
        let change = next / scale
        let fromCenter = CGSize(width: point.x - size.width / 2, height: point.y - size.height / 2)
        return StagePlacement(
            scale: next,
            offset: CGSize(
                width: (1 - change) * fromCenter.width + change * offset.width,
                height: (1 - change) * fromCenter.height + change * offset.height
            )
        )
    }

    func moved(by translation: CGSize) -> StagePlacement {
        StagePlacement(scale: scale, offset: CGSize(width: offset.width + translation.width, height: offset.height + translation.height))
    }

    /// The placement to rest in: no smaller than the frame, no larger than `most`, and never
    /// moved so far that the frame shows what lies beside the picture.
    func settled(in size: CGSize) -> StagePlacement {
        let scale = min(max(scale, 1), Self.most)
        guard scale > 1.02 else { return StagePlacement() }
        let reach = CGSize(width: (scale - 1) * size.width / 2, height: (scale - 1) * size.height / 2)
        return StagePlacement(
            scale: scale,
            offset: CGSize(
                width: min(max(offset.width, -reach.width), reach.width),
                height: min(max(offset.height, -reach.height), reach.height)
            )
        )
    }
}

private struct StageZoom: ViewModifier {
    let bleed: CGFloat
    let top: CGFloat
    let view: ScanAngle

    @State private var placement = StagePlacement()
    /// Whether the picture rests enlarged. Only then does a finger move it, instead of the page.
    @State private var isEnlarged = false
    @State private var size = CGSize.zero
    /// Where the picture stood when two fingers came down.
    @State private var pinchedFrom: StagePlacement?
    /// Where the picture stood when a finger began to move it, and how far that finger had
    /// already gone: it may have been one of the two that pinched.
    @State private var movedFrom: (placement: StagePlacement, translation: CGSize)?
    @GestureState private var isPinching = false
    @GestureState private var isMoving = false

    /// How far past the frame's sides and top the enlarged picture may be seen.
    private static let reach = Theme.screenPadding
    private static let rest = Animation.spring(duration: 0.32, bounce: 0.12)

    func body(content: Content) -> some View {
        content
            .scaleEffect(placement.scale)
            .offset(placement.offset)
            // The frame the picture is seen through stays where it is. It is as large as
            // everything the picture reaches at rest, so nothing changes until it grows.
            .padding(.bottom, bleed)
            .padding([.horizontal, .top], Self.reach)
            .mask {
                StageWindow(
                    strength: min(max((placement.scale - 1) / 0.25, 0), 1),
                    top: Self.reach + top,
                    bottom: bleed
                )
            }
            .padding(.bottom, -bleed)
            .padding([.horizontal, .top], -Self.reach)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { new in
                size = new
            }
            // The pinch goes on after the move, so that it is taken along with it and with the
            // page's own scrolling, never instead of them.
            .gesture(isEnlarged ? move : nil)
            .simultaneousGesture(pinch)
            .onTapGesture(count: 2) { point in
                let next = placement.isEnlarged
                    ? StagePlacement()
                    : StagePlacement().pinched(by: StagePlacement.tapped, around: point, in: size).settled(in: size)
                rest(in: next)
            }
            .onChange(of: isPinching) { _, isDown in
                if !isDown {
                    pinchedFrom = nil
                    rest(in: placement.settled(in: size))
                }
            }
            .onChange(of: isMoving) { _, isDown in
                if !isDown {
                    movedFrom = nil
                    rest(in: placement.settled(in: size))
                }
            }
            .onChange(of: view) {
                pinchedFrom = nil
                movedFrom = nil
                rest(in: StagePlacement())
            }
    }

    private func rest(in next: StagePlacement) {
        withAnimation(Self.rest) {
            placement = next
            isEnlarged = next.isEnlarged
        }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .updating($isPinching) { _, isDown, _ in
                isDown = true
            }
            .onChanged { value in
                let from = pinchedFrom ?? placement
                pinchedFrom = from
                // The two fingers place the picture now. A finger that stays down afterwards
                // carries on from wherever that leaves it.
                movedFrom = nil
                placement = from.pinched(by: value.magnification, around: value.startLocation, in: size, give: 0.15)
            }
    }

    private var move: some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($isMoving) { _, isDown, _ in
                isDown = true
            }
            .onChanged { value in
                guard !isPinching else { return }
                let from = movedFrom ?? (placement, value.translation)
                movedFrom = from
                placement = from.placement.moved(by: CGSize(
                    width: value.translation.width - from.translation.width,
                    height: value.translation.height - from.translation.height
                ))
            }
    }
}

/// What the enlarged picture is seen through: it dissolves toward the top and the bottom of
/// its frame instead of running over what stands there. At `strength` 0 it takes nothing away.
private struct StageWindow: View {
    let strength: Double
    /// Points at the top that the picture stays out of.
    let top: CGFloat
    /// Points at the bottom that the picture stays out of.
    let bottom: CGFloat

    /// Points over which the picture dissolves.
    private static let band: CGFloat = 36

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            let edge = Color.black.opacity(1 - strength)
            let upper = min(top / height, 0.3)
            let lower = max(1 - bottom / height, 0.7)
            LinearGradient(
                stops: [
                    .init(color: edge, location: 0),
                    .init(color: edge, location: upper),
                    .init(color: .black, location: min(upper + Self.band / height, 0.45)),
                    .init(color: .black, location: max(lower - Self.band / height, 0.55)),
                    .init(color: edge, location: lower),
                    .init(color: edge, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

private enum PortraitWords {
    static func label(_ angle: ScanAngle) -> String {
        "\(angle.title), drawn by AI from your photos"
    }
}
