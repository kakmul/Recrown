import SwiftUI

/// The example head on the dark stage, as still pictures: framed on the head so the hair
/// leads, with the shoulders trailing off below and a scan line travelling over the hair.
/// It is shown wherever there is no photo of the person's own yet, and never as theirs.
struct HeadPicture: View {
    var look = HeadLook.transforming
    /// Points below the frame the picture may spill into. The head keeps its place in
    /// the frame; the shoulders carry on under whatever sits below and dissolve there.
    var bleed: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the head came on screen, which is when its scan starts.
    @State private var start = Date.now

    var body: some View {
        // The clear base takes the frame it is given; the picture is laid out inside it.
        Color.clear
            .overlay {
                TimelineView(.animation(paused: reduceMotion && look != .transforming)) { context in
                    let moment = HeadMoment.at(context.date.timeIntervalSince(start), look: look, isStill: reduceMotion)
                    GeometryReader { geo in
                        let place = HeadPlace(width: geo.size.width, height: geo.size.height - bleed)
                        picture(moment, in: place)
                    }
                }
                .mask { EdgeFade(bleed: bleed) }
                .padding(.bottom, -bleed)
            }
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(look == .fuller
                ? "Example picture of the same head with fuller hair"
                : "Example picture of a head with thin hair on top")
            .accessibilityAddTraits(.isImage)
    }

    private func picture(_ moment: HeadMoment, in place: HeadPlace) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack {
                switch look {
                case .thinning, .transforming:
                    Image("ExampleHead").resizable()
                case .fuller:
                    Image("ExampleHeadFuller").resizable()
                case .turned:
                    Image("ExampleHeadTurned").resizable()
                }
                if look == .transforming {
                    Image("ExampleHeadFuller").resizable()
                        .opacity(moment.grown)
                }
            }
            .frame(width: place.picture.width, height: place.picture.height)
            .offset(x: place.picture.minX, y: place.picture.minY)

            ScanRing(moment: moment, place: place, isTurned: look == .turned)
        }
    }
}

/// What the example head shows.
nonisolated enum HeadLook {
    /// Thin on top.
    case thinning
    /// The same head with the top filled in, the way a later scan could look.
    case fuller
    /// The scan runs over the thin head, then the hair fills in and stays a while, over
    /// and over.
    case transforming
    /// The thin head, turned a little to the side.
    case turned
}

/// Where the example head's picture goes in a frame. The pictures are all laid out alike:
/// their top part, as tall as `frameShare` of the whole, is the frame the head is
/// composed in, and the shoulders hang below it.
nonisolated struct HeadPlace: Equatable {
    /// The picture's own proportions, width over height.
    static let aspect: CGFloat = 1.6 / 1.75
    static let frameShare: CGFloat = 1 / 1.75
    /// How much of the frame's height the head takes up, from the top of the hair to the chin.
    static let unit: CGFloat = 0.785
    /// Frame width over height below which the head is made smaller, so that it still fits.
    private static let narrowAspect: CGFloat = 0.9

    /// The whole picture, shoulders included.
    let picture: CGRect
    /// The height of the part the head is composed in, and the middle of it.
    let frameHeight: CGFloat
    let center: CGPoint

    init(width: CGFloat, height: CGFloat) {
        let height = max(height, 1)
        let fit = min(max(width / height / Self.narrowAspect, 0.5), 1)
        frameHeight = height * fit
        center = CGPoint(x: width / 2, y: height / 2)
        let size = CGSize(
            width: frameHeight / Self.frameShare * Self.aspect,
            height: frameHeight / Self.frameShare
        )
        picture = CGRect(
            origin: CGPoint(x: center.x - size.width / 2, y: center.y - frameHeight / 2),
            size: size
        )
    }
}

/// What the scan and the new hair are doing at one moment.
nonisolated struct HeadMoment: Equatable {
    /// Height of the scan line: 0 is the middle of the head, 0.5 the crown.
    var height: Double
    /// How strongly the line shows, 0 to 1.
    var scan: Double
    /// How far the new hair has come in, 0 to 1.
    var grown: Double

    /// The scan travels between the brow line and the crown, so it stays on the hair.
    static let range = 0.05...0.47
    /// Seconds for the scan to travel up and back down on a head that keeps its look.
    private static let sweepPeriod = 5.4
    /// The transformation, in seconds: the scan climbs the thin head, the new hair comes
    /// in, stays, and goes again.
    private static let scanTime = 2.0
    private static let growTime = 0.5
    private static let holdTime = 2.0
    private static let fadeTime = 0.5

    /// What the head is doing `elapsed` seconds after it appeared. With reduced motion
    /// nothing travels: the scan rests, and the two looks dissolve into each other.
    static func at(_ elapsed: TimeInterval, look: HeadLook, isStill: Bool) -> HeadMoment {
        let low = range.lowerBound
        let span = range.upperBound - low
        // Up and down without end, easing at both ends and starting a third of the way up.
        let sweep = low + span * (0.5 - 0.5 * cos(((isStill ? 0 : elapsed) / sweepPeriod + 0.2) * 2 * .pi))
        guard look == .transforming else { return HeadMoment(height: sweep, scan: 1, grown: 0) }

        let grownAt = scanTime + growTime
        let fadeAt = grownAt + holdTime
        let time = max(elapsed, 0).truncatingRemainder(dividingBy: fadeAt + fadeTime)
        let grown = time < grownAt
            ? eased((time - scanTime) / growTime)
            : 1 - eased((time - fadeAt) / fadeTime)
        if isStill {
            return HeadMoment(height: sweep, scan: 1, grown: grown)
        }
        // The scan climbs from the brow to the crown and is gone by the time it is there.
        guard time < scanTime else { return HeadMoment(height: range.upperBound, scan: 0, grown: grown) }
        let shows = min(time / 0.25, (scanTime - time) / 0.35, 1)
        return HeadMoment(height: low + span * eased(time / scanTime), scan: shows, grown: 0)
    }

    /// 0 to 1, slow at both ends.
    private static func eased(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// The front of a ring around a head: the line of light the scan draws over the hair.
struct ScanRing: View {
    /// How strongly the ring shows, 0 to 1.
    let strength: Double
    let center: CGPoint
    /// Half the ring's width and height on screen.
    let halfSize: CGSize

    var body: some View {
        Canvas { context, _ in
            guard strength > 0.01 else { return }
            let ring = CGRect(
                x: center.x - halfSize.width,
                y: center.y - halfSize.height,
                width: halfSize.width * 2,
                height: halfSize.height * 2
            )
            // The near half only: the far one is behind the head.
            var arc = Path()
            arc.addArc(center: .zero, radius: 1, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
            let line = arc.applying(
                CGAffineTransform(translationX: ring.midX, y: ring.midY).scaledBy(x: ring.width / 2, y: ring.height / 2)
            )
            let across = { (stops: [Gradient.Stop]) in
                GraphicsContext.Shading.linearGradient(
                    Gradient(stops: stops),
                    startPoint: CGPoint(x: ring.minX, y: center.y),
                    endPoint: CGPoint(x: ring.maxX, y: center.y)
                )
            }
            context.opacity = strength
            context.blendMode = .plusLighter

            let mint = Color(red: 0.56, green: 0.87, blue: 0.75)
            var glow = context
            glow.addFilter(.blur(radius: 7))
            glow.stroke(line, with: across([
                .init(color: mint.opacity(0), location: 0.04),
                .init(color: mint.opacity(0.5), location: 0.3),
                .init(color: mint.opacity(0.5), location: 0.7),
                .init(color: mint.opacity(0), location: 0.96),
            ]), lineWidth: 12)
            context.stroke(line, with: across([
                .init(color: Theme.gold, location: 0),
                .init(color: mint, location: 0.22),
                .init(color: .white, location: 0.5),
                .init(color: mint, location: 0.78),
                .init(color: Theme.gold, location: 1),
            ]), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

private extension ScanRing {
    /// Half the example head's width seen from the front, and half its depth, from the brow
    /// up: measured on the head the pictures were made from, which is one unit tall.
    static let outline: [(height: Double, width: Double, depth: Double)] = [
        (0.05, 0.345, 0.445), (0.15, 0.371, 0.437), (0.20, 0.372, 0.433), (0.25, 0.363, 0.409),
        (0.30, 0.342, 0.383), (0.35, 0.311, 0.364), (0.40, 0.257, 0.323), (0.45, 0.188, 0.246),
        (0.50, 0.067, 0.086),
    ]

    /// The ring around the example head, as wide as the head is at that height.
    init(moment: HeadMoment, place: HeadPlace, isTurned: Bool) {
        let (width, depth) = Self.section(at: moment.height)
        let yaw = isTurned ? 0.55 : 0
        let pitch = isTurned ? 0.2 : 0.16
        let across = hypot(width * cos(yaw), depth * sin(yaw))
        let along = hypot(width * sin(yaw), depth * cos(yaw))
        let scale = HeadPlace.unit * place.frameHeight
        self.init(
            strength: moment.scan,
            center: CGPoint(x: place.center.x, y: place.center.y - moment.height * scale),
            halfSize: CGSize(width: (across * 1.12 + 0.012) * scale, height: (along * 1.12 + 0.012) * sin(pitch) * scale)
        )
    }

    static func section(at height: Double) -> (width: Double, depth: Double) {
        guard let next = outline.firstIndex(where: { $0.height >= height }), next > 0 else {
            return (outline[0].width, outline[0].depth)
        }
        let (low, high) = (outline[next - 1], outline[next])
        let t = (height - low.height) / (high.height - low.height)
        return (low.width + (high.width - low.width) * t, low.depth + (high.depth - low.depth) * t)
    }
}

/// Fades the picture out toward its edges, so it dissolves into the stage instead of being
/// cut off. The bottom fades slowest: it is where the shoulders trail off, and with a
/// bleed it takes all of the bleed to finish.
struct EdgeFade: View {
    /// Points at the bottom of the picture that lie below the frame.
    let bleed: CGFloat

    private static let sides: [Gradient.Stop] = [
        .init(color: .clear, location: 0),
        .init(color: .black, location: 0.07),
        .init(color: .black, location: 0.93),
        .init(color: .clear, location: 1),
    ]

    var body: some View {
        GeometryReader { geo in
            let total = max(geo.size.height, 1)
            let frame = max(total - bleed, 1)
            LinearGradient(
                stops: Self.vertical(top: frame * 0.03 / total, bottom: frame * 0.84 / total),
                startPoint: .top,
                endPoint: .bottom
            )
            .mask {
                LinearGradient(stops: Self.sides, startPoint: .leading, endPoint: .trailing)
            }
        }
    }

    /// Solid between `top` and `bottom`, easing out to clear at either end.
    private static func vertical(top: CGFloat, bottom: CGFloat) -> [Gradient.Stop] {
        var stops: [Gradient.Stop] = [
            .init(color: .clear, location: 0),
            .init(color: .black, location: top),
            .init(color: .black, location: bottom),
        ]
        for step in 1...4 {
            let t = CGFloat(step) / 4
            let eased = t * t * (3 - 2 * t)
            stops.append(.init(color: .black.opacity(1 - eased), location: bottom + (1 - bottom) * t))
        }
        return stops
    }
}

/// A word on what a picture on the stage is, on its own dark backing so that it can sit on
/// top of the picture.
struct StageTag: View {
    let text: String
    var symbol: String?

    /// Says that the example head is only an example.
    static let example = StageTag(text: "Example picture")

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
            Text(text)
        }
        .font(.system(.caption, weight: .medium))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.black.opacity(0.45), in: Capsule())
        .allowsHitTesting(false)
    }
}

#if DEBUG
#Preview {
    VStack {
        HeadPicture(bleed: 80)
            .frame(height: 300)
        HeadPicture(look: .turned)
            .frame(height: 300)
    }
    .background { ImmersiveBackdrop() }
}
#endif
