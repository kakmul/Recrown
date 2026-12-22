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
                            .mask { Self.edges }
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
    /// dissolve there instead of being cut.
    private static var edges: some View {
        LinearGradient(
            stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 0.98)],
            startPoint: .top,
            endPoint: .bottom
        )
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.09),
                    .init(color: .black, location: 0.91),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}

/// The person on the dark stage: their portrait once it is there, and the photo it is drawn
/// from until then.
struct PortraitStage: View {
    let scan: Scan
    var store = ScanStore.shared
    var bleed: CGFloat = 0
    var studio = PortraitStudio.shared

    var body: some View {
        let portrait = studio.pictures(of: scan).clear
        ZStack {
            if let portrait {
                PortraitPicture(cutout: portrait, bleed: bleed)
                    .transition(.opacity)
            } else {
                ScanStagePhoto(scan: scan, angle: scan.cover, store: store, isScanning: true)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: portrait)
    }
}

/// The five views of a scan in a row, each as it was drawn once that is there and as the photo
/// it is drawn from until then.
struct PortraitStrip: View {
    let scan: Scan
    var store = ScanStore.shared
    var spacing: CGFloat = 8
    var cornerRadius: CGFloat = 12
    var studio = PortraitStudio.shared

    var body: some View {
        let pictures = studio.pictures(of: scan)
        HStack(spacing: spacing) {
            ForEach(scan.photos, id: \.angle) { photo in
                ZStack {
                    if photo.angle == .front, let clear = pictures.clear {
                        tile(photo.angle) { Self.head(of: clear) }
                    } else if let view = pictures.views[photo.angle] {
                        tile(photo.angle) {
                            Color.clear.overlay(alignment: photo.angle == .top ? .center : .top) {
                                Image(uiImage: view)
                                    .resizable()
                                    .scaledToFill()
                            }
                        }
                    } else {
                        ScanPhotoView(scan: scan, angle: photo.angle, store: store, cornerRadius: cornerRadius)
                            .overlay {
                                if studio.isDrawing(photo.angle, of: scan) {
                                    // Says that the photo isn't what will stay here.
                                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                        .fill(.black.opacity(0.5))
                                        .overlay { ProgressView().controlSize(.small).tint(.white) }
                                }
                            }
                            .transition(.opacity)
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.5), value: pictures)
    }

    private func tile(_ angle: ScanAngle, @ViewBuilder picture: () -> some View) -> some View {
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
            .accessibilityLabel("\(angle.title), drawn by AI from your photos")
    }

    /// The clear portrait with its head as large as in the other views, which are asked for
    /// with the head three fifths as tall as the picture.
    private static func head(of cutout: PortraitCutout) -> some View {
        GeometryReader { geo in
            let height = geo.size.height * 0.66 / cutout.frame.height
            let width = height * cutout.aspect
            Image(uiImage: cutout.image)
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
                .offset(
                    x: geo.size.width / 2 - cutout.frame.center * width,
                    y: geo.size.height * 0.1 - cutout.frame.top * height
                )
        }
    }

    /// The stage's green, light enough for dark hair to stand out on it.
    private static let backdrop = LinearGradient(
        colors: [Color(red: 0.2, green: 0.44, blue: 0.36), Color(red: 0.09, green: 0.27, blue: 0.21)],
        startPoint: .top,
        endPoint: .bottom
    )
}
