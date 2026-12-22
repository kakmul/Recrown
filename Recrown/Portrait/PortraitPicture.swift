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

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(scan.photos, id: \.angle) { photo in
                ScanPictureView(scan: scan, angle: photo.angle, store: store, cornerRadius: cornerRadius)
            }
        }
    }
}

private enum PortraitWords {
    static func label(_ angle: ScanAngle) -> String {
        "\(angle.title), drawn by AI from your photos"
    }
}
