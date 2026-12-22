import MetalKit
import SceneKit
import SwiftUI
import simd

/// The 3D head: a real head-and-shoulders scan on the stage, framed on the head so the hair
/// leads and the neck and shoulders trail off below, with the density map drawn as dots on
/// the scalp and a scan ring travelling over it. Left to itself it plays a transformation:
/// the scan climbs the head as it was scanned, thin on top, and then the hair fills in.
/// It does not turn until someone turns it: drag to rotate, pinch to zoom, double tap to
/// put it back.
///
/// Given the file of a model built from someone's own photos, it shows that head on the
/// same stage, with the scan travelling over it. The density map and the new hair belong
/// to the sample head only: nothing is drawn on a person's head that was not measured.
struct HeadModelView: View {
    var scanning = true
    /// One of the head's two scans, or the first turning into the second.
    var look = HeadLook.transforming
    /// Shows how to turn the head, until it is first touched.
    var showsHint = false
    /// Points below the frame the picture may spill into. The head keeps its place in
    /// the frame; the body carries on under whatever sits below and dissolves there.
    var bleed: CGFloat = 0
    /// Heads given the same link turn and zoom as one.
    var link: HeadTurnLink?
    /// The person's own model, as a file on this phone. Without one, or if it cannot be
    /// read, the sample head that ships with the app is shown.
    var file: URL?
    /// Told which head is on show once it is: true for the person's own.
    var onShown: ((_ isOwn: Bool) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var assets: HeadAssets?
    @State private var wasTouched = false
    /// VoiceOver's adjust gesture turns the head one step (30°) at a time.
    @State private var turnSteps = 0

    var body: some View {
        // The clear base keeps the layout the same before and after the head arrives.
        Color.clear
            .overlay {
                if let assets {
                    HeadSceneView(
                        assets: assets,
                        look: look,
                        scanning: scanning,
                        isStill: reduceMotion,
                        bleed: bleed,
                        link: link,
                        turnSteps: turnSteps
                    ) {
                        wasTouched = true
                    }
                    // Another head is another scene, not a change to this one.
                    .id(assets.id)
                    .mask { EdgeFade(bleed: bleed) }
                    .padding(.bottom, -bleed)
                    .transition(.opacity)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showsHint && assets != nil && !wasTouched {
                    hint
                }
            }
            .animation(.smooth(duration: 0.5), value: assets?.id)
            .animation(.smooth(duration: 0.4), value: wasTouched)
            .task(id: file) {
                let loaded = await HeadAssets.load(file)
                assets = loaded
                if let loaded {
                    onShown?(loaded.isOwn)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue("Turned \(((turnSteps * 30) % 360 + 360) % 360) degrees")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: turnSteps += 1
                case .decrement: turnSteps -= 1
                @unknown default: break
                }
            }
    }

    private var label: String {
        if assets?.isOwn == true {
            switch look {
            case .thinning: return "3D model of your head with an example of a hair density map"
            case .regrown: return "3D model of your head, with an example of a later scan’s density map"
            case .transforming: return "3D model of your head"
            }
        }
        return look == .regrown
            ? "3D head model, an example of a later scan with fuller hair"
            : "3D head model with a hair density map"
    }

    private var hint: some View {
        Label("Drag to turn · pinch to zoom", systemImage: "rotate.3d")
            .font(.system(.caption2, weight: .medium))
            .foregroundStyle(Theme.inkSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.08), in: Capsule())
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// What a head shows.
nonisolated enum HeadLook {
    /// The scan as it was taken: thin on top.
    case thinning
    /// The same head with the top filled in, the way a later scan could look.
    case regrown
    /// The scan runs over the thin head, then the hair fills in and stays a while, over
    /// and over.
    case transforming
}

/// Makes heads turn and zoom as one: give the same link to each `HeadModelView`, and a
/// finger on any of them moves them all.
final class HeadTurnLink {
    fileprivate let motion = HeadMotion()
}

/// Fades the picture out toward its edges, so a zoomed-in head dissolves into the stage
/// instead of being cut off. The bottom fades slowest: it is where the body trails off,
/// and with a bleed it takes all of the bleed to finish.
private struct EdgeFade: View {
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
                stops: Self.vertical(top: frame * 0.07 / total, bottom: frame * 0.84 / total),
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

// MARK: - SceneKit host

private struct HeadSceneView: UIViewRepresentable {
    let assets: HeadAssets
    let look: HeadLook
    let scanning: Bool
    let isStill: Bool
    let bleed: CGFloat
    let link: HeadTurnLink?
    let turnSteps: Int
    let onFirstTouch: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> HeadCanvas {
        let view = HeadCanvas(frame: .zero, options: nil)
        // Transparent, so the stage behind shows through around the head.
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60

        let coordinator = context.coordinator
        coordinator.onFirstTouch = onFirstTouch
        coordinator.turnSteps = turnSteps

        let stage = HeadStage(assets: assets, scanning: scanning, mapped: HeadStage.isMapped(assets, look: look))
        let motion = link?.motion ?? HeadMotion()
        let driver = HeadDriver(stage: stage, motion: motion, look: look, isStill: isStill)
        coordinator.driver = driver
        coordinator.motion = motion
        view.scene = stage.scene
        view.pointOfView = stage.cameraNode
        view.delegate = driver
        view.driver = driver
        view.bleed = bleed
        // Always drawing: the head has to follow a finger even when the scan stands still.
        view.isPlaying = true

        let turn = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.turned(_:)))
        turn.maximumNumberOfTouches = 1
        turn.delegate = coordinator
        let pinch = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.pinched(_:)))
        let reset = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.doubleTapped(_:)))
        reset.numberOfTapsRequired = 2
        view.addGestureRecognizer(turn)
        view.addGestureRecognizer(pinch)
        view.addGestureRecognizer(reset)
        view.turn = turn
        return view
    }

    func updateUIView(_ view: HeadCanvas, context: Context) {
        let coordinator = context.coordinator
        coordinator.onFirstTouch = onFirstTouch
        view.bleed = bleed
        let steps = turnSteps - coordinator.turnSteps
        if steps != 0 {
            coordinator.turnSteps = turnSteps
            coordinator.motion?.drag(yaw: Float(steps) * .pi / 6, pitch: 0)
            coordinator.motion?.release(yawSpeed: 0)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// `SCNView` holds its delegate weakly, so the driver lives here.
        var driver: HeadDriver?
        /// Where fingers send the head. Linked heads share one.
        var motion: HeadMotion?
        var onFirstTouch: (() -> Void)?
        var turnSteps = 0
        private var hasReportedTouch = false

        /// Radians the head turns for each point a finger travels.
        private static let yawPerPoint: Float = 0.0085
        private static let pitchPerPoint: Float = 0.006

        @objc func turned(_ gesture: UIPanGestureRecognizer) {
            guard let motion, let view = gesture.view else { return }
            switch gesture.state {
            case .began, .changed:
                reportTouch()
                let move = gesture.translation(in: view)
                gesture.setTranslation(.zero, in: view)
                motion.drag(yaw: Float(move.x) * Self.yawPerPoint, pitch: Float(move.y) * Self.pitchPerPoint)
            case .ended:
                motion.release(yawSpeed: Float(gesture.velocity(in: view).x) * Self.yawPerPoint)
            default:
                motion.release(yawSpeed: 0)
            }
        }

        @objc func pinched(_ gesture: UIPinchGestureRecognizer) {
            guard let motion, gesture.state == .began || gesture.state == .changed else { return }
            reportTouch()
            motion.zoom(by: Float(gesture.scale))
            gesture.scale = 1
        }

        @objc func doubleTapped(_ gesture: UITapGestureRecognizer) {
            reportTouch()
            motion?.returnHome()
        }

        /// Inside a page that scrolls up and down, a drag has to start sideways to turn
        /// the head; a vertical one is left to the page.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer,
                  let canvas = pan.view as? HeadCanvas,
                  canvas.sitsInVerticalScroller else { return true }
            let velocity = pan.velocity(in: canvas)
            return abs(velocity.x) > abs(velocity.y)
        }

        private func reportTouch() {
            guard !hasReportedTouch else { return }
            hasReportedTouch = true
            onFirstTouch?()
        }
    }
}

/// The `SCNView` the head is drawn in. Where it sits inside a scroll view, it makes that
/// scroll view wait for the turn gesture to decline a touch before scrolling with it.
private final class HeadCanvas: SCNView {
    var turn: UIPanGestureRecognizer?
    weak var driver: HeadDriver?
    /// Points at the bottom of the view that lie below the frame the head is composed in.
    var bleed: CGFloat = 0 {
        didSet {
            if bleed != oldValue {
                setNeedsLayout()
            }
        }
    }
    private weak var scroller: UIScrollView?

    override func layoutSubviews() {
        super.layoutSubviews()
        let frame = bounds.height - bleed
        if frame > 1 {
            driver?.setFrame(stretch: Float(bounds.height / frame), aspect: Float(bounds.width / frame))
        }
    }

    var sitsInVerticalScroller: Bool {
        guard let scroller, scroller.isScrollEnabled else { return false }
        let insets = scroller.adjustedContentInset
        let visible = scroller.bounds.height - insets.top - insets.bottom
        return scroller.alwaysBounceVertical || scroller.contentSize.height > visible + 1
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, let turn else { return }
        var ancestor = superview
        while let view = ancestor, !(view is UIScrollView) {
            ancestor = view.superview
        }
        guard let found = ancestor as? UIScrollView, found !== scroller else { return }
        scroller = found
        found.panGestureRecognizer.require(toFail: turn)
    }
}

// MARK: - Assets

/// The outline of the head at one height, which the scan ring follows.
private nonisolated struct HeadSection {
    let y: Float
    let center: SIMD2<Float>
    /// Half the width (x) and half the depth (z).
    let halfSize: SIMD2<Float>
}

/// The head mesh and its scalp map. Both files are produced by
/// `scripts/build_head_assets.py` and use the same frame: the head, chin to crown, is one
/// unit tall and centered on the origin, facing +Z with +Y up. The neck and shoulders
/// hang below that, down to about -1.6.
///
/// They are read once, off the main thread, and every head on screen shares the result.
/// Nothing changes the geometries after that: each head works on its own copies.
private nonisolated struct HeadAssets: @unchecked Sendable {
    /// One mesh of the model and where it sits in the model's file.
    nonisolated struct Part {
        let geometry: SCNGeometry
        let transform: SCNMatrix4
    }

    /// Tells one head from another: "sample", or an own model's file and date.
    let id: String
    /// True for a model built from the person's own photos.
    let isOwn: Bool
    let parts: [Part]
    /// The box the mesh fills in the head frame.
    let low: SIMD3<Float>
    let high: SIMD3<Float>
    /// The density map as one mesh: a small bead lying on the scalp at every sample.
    let dots: SCNGeometry?
    /// The map that goes with the new hair: the same samples, nearly all of them dense.
    let regrownDots: SCNGeometry?
    /// The samples of the sample head's map as its file has them, for laying on another
    /// head. Empty on a person's own model.
    let scalp: [[Float]]
    /// The hair that fills in the thin top, as a layer over the picture inside the mesh
    /// file. It is laid out the same way and clear wherever the head stays as it is.
    /// It is put on the graphics card here, ahead of time: handed over as an image it
    /// would arrive some frames after the head, and a regrown head would start out thin.
    let regrowth: MTLTexture?
    let sections: [HeadSection]
    /// The heights between which the body dissolves, lower first, so the flat edge a scan
    /// ends in never shows. Missing where a model ends too close under the chin to fade.
    let fade: ClosedRange<Float>?

    /// The read starts at first use, and every head waits for the same one.
    static let shared = Task.detached(priority: .userInitiated) { HeadAssets.read() }

    /// The person's own head when there is a file for it that can be read, else the sample.
    static func load(_ file: URL?) async -> HeadAssets? {
        if let file, let own = await OwnHeads.shared.assets(for: file) {
            return own
        }
        return await shared.value
    }

    private nonisolated struct ScalpFile: Decodable {
        /// x, y, z, normal x, y, z, thinning (0 where hair is dense, 1 where it is thinning)
        let dots: [[Float]]
        /// y, center x, center z, half width, half depth
        let sections: [[Float]]
        /// The box around the mesh: min x, y, z, then max x, y, z.
        let bounds: [Float]
    }

    private static func read() -> HeadAssets? {
        guard let meshURL = Bundle.main.url(forResource: "Head", withExtension: "usdz"),
              let scene = try? SCNScene(url: meshURL, options: nil),
              let scalpURL = Bundle.main.url(forResource: "HeadScalp", withExtension: "json"),
              let data = try? Data(contentsOf: scalpURL),
              let scalp = try? JSONDecoder().decode(ScalpFile.self, from: data),
              scalp.bounds.count >= 6 else { return nil }

        var found: SCNNode?
        scene.rootNode.enumerateHierarchy { node, stop in
            if node.geometry != nil {
                found = node
                stop.pointee = true
            }
        }
        guard let node = found, let mesh = node.geometry else { return nil }

        let sections = scalp.sections.compactMap { row -> HeadSection? in
            guard row.count >= 5 else { return nil }
            return HeadSection(y: row[0], center: SIMD2(row[1], row[2]), halfSize: SIMD2(row[3], row[4]))
        }
        return HeadAssets(
            id: "sample",
            isOwn: false,
            parts: [Part(geometry: mesh, transform: node.worldTransform)],
            low: SIMD3(scalp.bounds[0], scalp.bounds[1], scalp.bounds[2]),
            high: SIMD3(scalp.bounds[3], scalp.bounds[4], scalp.bounds[5]),
            dots: dotsGeometry(scalp.dots, thinningScale: 1),
            regrownDots: dotsGeometry(scalp.dots, thinningScale: 0.12),
            scalp: scalp.dots,
            regrowth: regrowthTexture(),
            sections: sections,
            fade: -1.6...(-1.12)
        )
    }

    // MARK: A person's own model

    /// Reads a model built from someone's photos and works out where its head is, so that
    /// it stands on the stage where the sample head does: crown at the same height, the
    /// head as wide, and whatever neck and shoulders it has hanging below.
    ///
    /// The file says nothing about what is head and what is shoulder, so the head is found
    /// by its outline: going down from the crown a head gets wider as far as the ears and
    /// then narrows to the jaw and neck. A file may have its model lying down or facing
    /// aside, so `ModelStance` stands it up first: +Y up, +Z front.
    static func read(own file: URL, id: String, like sample: HeadAssets?) -> HeadAssets? {
        guard let scene = try? SCNScene(url: file, options: nil) else { return nil }
        let upright = ModelStance.upright(for: scene)
        var parts: [Part] = []
        scene.rootNode.enumerateHierarchy { node, _ in
            if let geometry = node.geometry {
                parts.append(Part(geometry: geometry, transform: SCNMatrix4(upright * node.simdWorldTransform)))
            }
        }
        guard !parts.isEmpty else { return nil }

        // The box around everything, measured the way the stage will measure it.
        let holder = SCNNode()
        for part in parts {
            let node = SCNNode(geometry: part.geometry)
            node.transform = part.transform
            holder.addChildNode(node)
        }
        let (boxLow, boxHigh) = holder.boundingBox
        let top = boxHigh.y
        let height = top - boxLow.y
        let points = points(of: parts)
        guard height > 0, points.count >= 100 else { return nil }

        // The outline, in thin slices from the crown down.
        struct Slice {
            var lowX = Float.infinity, highX = -Float.infinity
            var lowZ = Float.infinity, highZ = -Float.infinity
            var count = 0
            var width: Float { count >= 4 ? highX - lowX : 0 }
        }
        let sliceCount = 160
        let sliceHeight = height / Float(sliceCount)
        var slices = [Slice](repeating: Slice(), count: sliceCount)
        for point in points {
            let index = min(max(Int((top - point.y) / sliceHeight), 0), sliceCount - 1)
            slices[index].lowX = min(slices[index].lowX, point.x)
            slices[index].highX = max(slices[index].highX, point.x)
            slices[index].lowZ = min(slices[index].lowZ, point.z)
            slices[index].highZ = max(slices[index].highZ, point.z)
            slices[index].count += 1
        }

        // The head ends where the outline, past its widest, has clearly narrowed. Shoulders
        // come after that, and are not looked at.
        var widest: Float = 0
        var widestAt = 0
        var end = sliceCount
        for index in 0..<sliceCount {
            let width = slices[index].width
            if width > widest {
                widest = width
                widestAt = index
            } else if width > 0, width < widest * 0.8,
                      Float(index - widestAt) * sliceHeight > widest * 0.25 {
                end = index
                break
            }
        }
        guard widest > 0 else { return nil }
        if end == sliceCount {
            // No neck was found: take as much as a head of this width is tall.
            end = min(sliceCount, max(1, Int(widest * 1.35 / sliceHeight)))
        }

        var headLowX = Float.infinity, headHighX = -Float.infinity
        var headLowZ = Float.infinity, headHighZ = -Float.infinity
        for slice in slices[..<end] where slice.count >= 4 {
            headLowX = min(headLowX, slice.lowX)
            headHighX = max(headHighX, slice.highX)
            headLowZ = min(headLowZ, slice.lowZ)
            headHighZ = max(headHighZ, slice.highZ)
        }
        guard headHighX > headLowX, headHighZ > headLowZ else { return nil }

        // Where the sample's head is, which this one is laid over.
        let sampleSections = sample?.sections ?? []
        let sampleWidth = (sampleSections.map(\.halfSize.x).max() ?? 0.372) * 2
        let sampleCenter = sampleSections.isEmpty
            ? SIMD2<Float>(0, -0.04)
            : sampleSections.reduce(SIMD2<Float>.zero) { $0 + $1.center } / Float(sampleSections.count)
        let crown = sample?.high.y ?? 0.5

        let scale = sampleWidth / widest
        let anchor = SIMD3((headLowX + headHighX) / 2, top, (headLowZ + headHighZ) / 2)
        let target = SIMD3(sampleCenter.x, crown, sampleCenter.y)
        func placed(_ point: SIMD3<Float>) -> SIMD3<Float> {
            (point - anchor) * scale + target
        }
        let low = placed(SIMD3(boxLow.x, boxLow.y, boxLow.z))
        let high = placed(SIMD3(boxHigh.x, boxHigh.y, boxHigh.z))

        // The outline again, now on the stage, for the scan ring to follow. Bottom first.
        var sections: [HeadSection] = []
        for index in stride(from: sliceCount - 1, through: 0, by: -1) where slices[index].count >= 4 {
            let slice = slices[index]
            let middle = placed(SIMD3(
                (slice.lowX + slice.highX) / 2,
                top - (Float(index) + 0.5) * sliceHeight,
                (slice.lowZ + slice.highZ) / 2
            ))
            guard middle.y >= crown - 1 else { continue }
            sections.append(HeadSection(
                y: middle.y,
                center: SIMD2(middle.x, middle.z),
                halfSize: SIMD2(slice.width, slice.highZ - slice.lowZ) * scale / 2
            ))
        }

        // The body dissolves over its lowest part, as long as that is well below the chin.
        let chin = crown - 1
        let fade: ClosedRange<Float>? = low.y < chin - 0.25
            ? low.y...min(low.y + 0.48, chin - 0.1)
            : nil

        // The sample's density map, laid on this head. It is no reading of this head: it is
        // for the pictures that say they are an illustration, and shown nowhere else.
        let map = ScalpMapFit.laid(
            sample?.scalp ?? [],
            on: points.map(placed),
            around: SIMD3(target.x, crown - 0.5, target.z)
        )

        return HeadAssets(
            id: id,
            isOwn: true,
            parts: parts,
            low: low,
            high: high,
            // Hair is rougher than the sample's scalp, so the beads sit a little higher.
            dots: dotsGeometry(map, thinningScale: 1, lift: 0.008),
            regrownDots: dotsGeometry(map, thinningScale: 0.12, lift: 0.008),
            scalp: [],
            regrowth: nil,
            sections: sections,
            fade: fade
        )
    }

    /// Where the model's corners are, in the model's own space. Enough of them to find an
    /// outline; a very dense mesh is thinned out.
    private static func points(of parts: [Part]) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        for part in parts {
            guard let source = part.geometry.sources(for: .vertex).first,
                  source.usesFloatComponents,
                  source.componentsPerVector >= 3,
                  source.bytesPerComponent == MemoryLayout<Float>.size else { continue }
            let matrix = simd_float4x4(part.transform)
            let count = source.vectorCount
            let step = max(1, count / 200_000)
            let stride = source.dataStride
            let offset = source.dataOffset
            source.data.withUnsafeBytes { raw in
                var index = 0
                while index < count {
                    let at = offset + index * stride
                    guard at + 3 * MemoryLayout<Float>.size <= raw.count else { break }
                    let moved = matrix * SIMD4(
                        raw.loadUnaligned(fromByteOffset: at, as: Float.self),
                        raw.loadUnaligned(fromByteOffset: at + 4, as: Float.self),
                        raw.loadUnaligned(fromByteOffset: at + 8, as: Float.self),
                        1
                    )
                    points.append(SIMD3(moved.x, moved.y, moved.z))
                    index += step
                }
            }
        }
        return points
    }

    private static func regrowthTexture() -> MTLTexture? {
        guard let url = Bundle.main.url(forResource: "HeadRegrowth", withExtension: "png"),
              let device = MTLCreateSystemDefaultDevice() else { return nil }
        let options: [MTKTextureLoader.Option: Any] = [.SRGB: true, .generateMipmaps: true]
        return try? MTKTextureLoader(device: device).newTexture(URL: url, options: options)
    }

    /// Each dot is a hexagon that darkens toward its rim, so it reads as a bead on fair
    /// skin as well as on dark hair. `thinningScale` below 1 moves the map toward dense.
    private static func dotsGeometry(_ rows: [[Float]], thinningScale: Float, lift: Float = 0.004) -> SCNGeometry? {
        let dense = SIMD3<Float>(0.56, 0.87, 0.75)
        let thin = SIMD3<Float>(0.93, 0.75, 0.38)
        let radius: Float = 0.0058
        let rimShade: Float = 0.45

        var positions: [SIMD3<Float>] = []
        var colors: [SIMD4<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(rows.count * 7)
        colors.reserveCapacity(rows.count * 7)
        indices.reserveCapacity(rows.count * 18)

        for row in rows where row.count >= 7 {
            let normal = simd_normalize(SIMD3(row[3], row[4], row[5]))
            let helper: SIMD3<Float> = abs(normal.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let tangent = simd_normalize(simd_cross(helper, normal))
            let bitangent = simd_cross(normal, tangent)
            let center = SIMD3(row[0], row[1], row[2]) + normal * lift
            let color = simd_mix(dense, thin, SIMD3(repeating: row[6] * thinningScale))

            let base = UInt32(positions.count)
            positions.append(center)
            colors.append(SIMD4(color, 1))
            for corner in 0..<6 {
                let angle = Float(corner) * .pi / 3
                positions.append(center + (tangent * cos(angle) + bitangent * sin(angle)) * radius)
                colors.append(SIMD4(color * rimShade, 1))
            }
            for corner in 0..<6 {
                indices.append(base)
                indices.append(base + 1 + UInt32(corner))
                indices.append(base + 1 + UInt32((corner + 1) % 6))
            }
        }
        guard !positions.isEmpty else { return nil }

        let positionSource = SCNGeometrySource(
            data: positions.withUnsafeBufferPointer { Data(buffer: $0) },
            semantic: .vertex,
            vectorCount: positions.count,
            usesFloatComponents: true,
            componentsPerVector: 3,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<SIMD3<Float>>.stride
        )
        let colorSource = SCNGeometrySource(
            data: colors.withUnsafeBufferPointer { Data(buffer: $0) },
            semantic: .color,
            vectorCount: colors.count,
            usesFloatComponents: true,
            componentsPerVector: 4,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<SIMD4<Float>>.stride
        )
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [positionSource, colorSource], elements: [element])
    }
}

/// The heads read from people's own model files. Each file is read once, off the main
/// thread, and read again only if it has been replaced.
private nonisolated final class OwnHeads: @unchecked Sendable {
    static let shared = OwnHeads()

    private let lock = NSLock()
    private var reads: [String: Task<HeadAssets?, Never>] = [:]

    func assets(for file: URL) async -> HeadAssets? {
        let changed = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        let id = "\(file.path)#\(changed?.timeIntervalSince1970 ?? 0)"
        let read = lock.withLock {
            if let known = reads[id] { return known }
            let task = Task.detached(priority: .userInitiated) {
                HeadAssets.read(own: file, id: id, like: await HeadAssets.shared.value)
            }
            reads[id] = task
            return task
        }
        return await read.value
    }
}

// MARK: - Scene

/// One head on its own small stage: mesh, scalp dots, scan ring, camera and lights.
private final class HeadStage {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    /// Everything that turns with the head.
    let pivot = SCNNode()
    private(set) var ring: SCNNode?
    /// Materials whose shader follows the scan height.
    private(set) var scanMaterials: [SCNMaterial] = []
    /// The head's own materials.
    private(set) var skins: [SCNMaterial] = []
    /// Whether the skin has the layer of new hair to bring in.
    private(set) var canGrow = false
    /// The density map of the scan as it was taken, and the one that goes with the new hair.
    private(set) var thinDots: SCNNode?
    private(set) var denseDots: SCNNode?

    let sections: [HeadSection]

    /// Height the scan travels between: the brow line to the crown, so it stays on the hair.
    static let scanRange: ClosedRange<Float> = 0.05...0.47

    /// Whether a head shows the density map. The sample always does. On a person's own
    /// model the map is the sample's, not a reading of their head, so it shows only where
    /// a head keeps one look: the two example scans side by side, which say what they are.
    static func isMapped(_ assets: HeadAssets, look: HeadLook) -> Bool {
        !assets.isOwn || look != .transforming
    }

    init(assets: HeadAssets, scanning: Bool, mapped: Bool) {
        sections = assets.sections
        scene.rootNode.addChildNode(pivot)

        addHead(assets, scanning: scanning)
        if mapped, let dots = assets.dots {
            thinDots = addDots(dots, scanning: scanning)
        }
        if mapped, let dots = assets.regrownDots {
            denseDots = addDots(dots, scanning: scanning)
            denseDots?.opacity = 0
        }
        if scanning {
            addRing()
        }
        addCamera()
        addLights(own: assets.isOwn)
    }

    private func addHead(_ assets: HeadAssets, scanning: Bool) {
        canGrow = assets.regrowth != nil
        let holder = SCNNode()
        for part in assets.parts {
            // A private copy of the geometry and its materials, so heads on different
            // screens don't share one scan position.
            guard let geometry = part.geometry.copy() as? SCNGeometry else { continue }
            var materials = geometry.materials.map { ($0.copy() as? SCNMaterial) ?? SCNMaterial() }
            if materials.isEmpty {
                materials = [SCNMaterial()]
            }
            for material in materials {
                dress(material, with: assets, scanning: scanning)
            }
            geometry.materials = materials

            let head = SCNNode(geometry: geometry)
            head.transform = part.transform
            holder.addChildNode(head)
        }

        // Whatever units the file arrived in, the mesh goes back to the box it has in the
        // head frame, so the dots and the scan line up with it.
        let (low, high) = holder.boundingBox
        let height = high.y - low.y
        if height > 0 {
            let scale = (assets.high.y - assets.low.y) / height
            let center = (assets.low + assets.high) / 2
            holder.scale = SCNVector3(scale, scale, scale)
            holder.position = SCNVector3(
                center.x - (low.x + high.x) / 2 * scale,
                center.y - (low.y + high.y) / 2 * scale,
                center.z - (low.z + high.z) / 2 * scale
            )
        }
        pivot.addChildNode(holder)
    }

    /// Gives one of the head's materials the stage's look and its shaders.
    private func dress(_ material: SCNMaterial, with assets: HeadAssets, scanning: Bool) {
        // A person's own model keeps the surface its file gives it, so it looks here the
        // way it does on the scan's card. The sample head is plain and gets the stage's.
        if !assets.isOwn {
            material.lightingModel = .physicallyBased
            material.metalness.contents = 0.0
            material.roughness.contents = 0.74
            material.isDoubleSided = false
        }
        if let regrowth = assets.regrowth {
            let layer = SCNMaterialProperty(contents: regrowth)
            layer.mipFilter = .linear
            material.setValue(layer, forKey: "regrowth")
            material.setValue(NSNumber(value: Float(0)), forKey: "grown")
        }
        var modifiers: [SCNShaderModifierEntryPoint: String] = [
            .surface: Self.headSurfaceShader(grows: canGrow),
        ]
        if let fade = assets.fade {
            modifiers[.fragment] = Self.headFadeShader(from: fade.lowerBound, to: fade.upperBound)
        }
        material.shaderModifiers = modifiers
        // The scan plane waits far below the head until the driver moves it.
        material.setValue(NSNumber(value: Float(-10)), forKey: "scanY")
        material.setValue(NSNumber(value: Float(1)), forKey: "scanGlow")
        if scanning {
            scanMaterials.append(material)
        }
        skins.append(material)
    }

    private func addDots(_ shared: SCNGeometry, scanning: Bool) -> SCNNode? {
        guard let geometry = shared.copy() as? SCNGeometry else { return nil }
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor.white
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        material.isDoubleSided = false
        material.shaderModifiers = [.surface: Self.dotsShader]
        material.setValue(NSNumber(value: Float(-10)), forKey: "scanY")
        if scanning {
            scanMaterials.append(material)
        }
        geometry.materials = [material]

        let node = SCNNode(geometry: geometry)
        node.renderingOrder = 10
        pivot.addChildNode(node)
        return node
    }

    private func addRing() {
        let torus = SCNTorus(ringRadius: 1, pipeRadius: 0.005)
        torus.ringSegmentCount = 96
        torus.pipeSegmentCount = 8
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor(red: 0.93, green: 0.75, blue: 0.38, alpha: 1)
        material.blendMode = .add
        material.writesToDepthBuffer = false
        torus.materials = [material]

        let node = SCNNode(geometry: torus)
        node.renderingOrder = 20
        node.opacity = 0.85
        pivot.addChildNode(node)
        ring = node
    }

    private func addCamera() {
        let camera = SCNCamera()
        camera.zNear = 0.1
        camera.zFar = 20
        cameraNode.camera = camera

        // The driver aims it and sets its field of view every frame.
        scene.rootNode.addChildNode(cameraNode)
    }

    private func addLights(own: Bool) {
        if own {
            // A person's own model has the light of its photos in its colors already. The
            // stage's tinted lights on top of that change the face, so it gets plain white
            // light instead: mostly even, with a little from where the camera is to give
            // it shape. Measured against the scan card's viewer on the same model, this
            // comes out the same to within a few hundredths. (A point light at the camera
            // does not: it washes the whole head out to white.)
            let even = SCNLight()
            even.type = .ambient
            even.color = UIColor.white
            even.intensity = 800
            let evenNode = SCNNode()
            evenNode.light = even
            scene.rootNode.addChildNode(evenNode)

            let front = SCNLight()
            front.type = .directional
            front.color = UIColor.white
            front.intensity = 300
            cameraNode.light = front
            return
        }

        func light(_ type: SCNLight.LightType, color: UIColor, intensity: CGFloat, from direction: SCNVector3?) {
            let light = SCNLight()
            light.type = type
            light.color = color
            light.intensity = intensity
            let node = SCNNode()
            node.light = light
            if let direction {
                node.position = direction
                node.look(at: SCNVector3(0, 0, 0))
            }
            scene.rootNode.addChildNode(node)
        }

        light(.ambient, color: UIColor(red: 0.62, green: 0.74, blue: 0.70, alpha: 1), intensity: 420, from: nil)
        // Key from the upper front left, warm.
        light(.directional, color: UIColor(red: 1.0, green: 0.95, blue: 0.88, alpha: 1), intensity: 900,
              from: SCNVector3(-1.6, 2.2, 2.6))
        // Rim from behind, in the brand's mint, to lift the outline off the dark stage.
        light(.directional, color: UIColor(red: 0.56, green: 0.87, blue: 0.75, alpha: 1), intensity: 1100,
              from: SCNVector3(2.0, 1.2, -2.6))
    }

    /// What the skin adds to the mesh's own picture: the layer of new hair, as far as it
    /// has come in, and a thin bright line with a soft halo where the scan plane crosses.
    /// The layer's colors arrive multiplied by its coverage.
    private static func headSurfaceShader(grows: Bool) -> String {
        let arguments = grows
            ? "float grown;\ntexture2d<float, access::sample> regrowth;"
            : ""
        let hair = grows
            ? """
            constexpr sampler regrowthSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
            float4 newHair = regrowth.sample(regrowthSampler, _surface.diffuseTexcoord);
            _surface.diffuse.rgb = _surface.diffuse.rgb * (1.0 - newHair.a * grown) + newHair.rgb * grown;
            """
            : ""
        return """
        #pragma arguments
        float scanY;
        float scanGlow;
        \(arguments)

        #pragma body
        \(hair)
        float4 scanWorld = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
        float scanOffset = scanWorld.y - scanY;
        float scanLine = exp(-scanOffset * scanOffset * 4200.0);
        float scanHalo = exp(-scanOffset * scanOffset * 150.0);
        _surface.emission.rgb += float3(0.56, 0.87, 0.75) * (scanLine * 0.7 + scanHalo * 0.12) * scanGlow;
        """
    }

    /// The chest dissolves below the shoulders, so the scan's flat bottom edge never shows
    /// however far out the camera is. Colors here are premultiplied, hence all four channels.
    private static func headFadeShader(from low: Float, to high: Float) -> String {
        """
        #pragma transparent
        #pragma body
        float4 fadeWorld = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
        _output.color *= smoothstep(\(String(format: "%.4f", low)), \(String(format: "%.4f", high)), fadeWorld.y);
        """
    }

    /// Dots glow brighter as the scan plane passes over them.
    private static let dotsShader = """
    #pragma arguments
    float scanY;

    #pragma body
    float4 dotWorld = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
    float dotOffset = dotWorld.y - scanY;
    float dotLit = exp(-dotOffset * dotOffset * 160.0);
    _surface.diffuse.rgb *= (0.9 + 0.9 * dotLit);
    """
}

// MARK: - Motion

/// What the scan and the new hair are doing at one moment.
private nonisolated struct HeadMoment {
    /// Height of the scan plane.
    var scanY: Float
    /// How strongly the ring and the line on the skin show, 0 to 1.
    var scan: Float
    /// How far the new hair has come in, 0 to 1.
    var grown: Float
}

/// Where the camera stands around the head.
private nonisolated struct HeadPose {
    /// How far the head is turned, in radians.
    var yaw: Float
    /// How far above eye level the camera sits, in radians.
    var pitch: Float
    /// 1 shows the whole head; larger is closer.
    var zoom: Float
}

/// Where a head is turned to and how it is still moving. Fingers change it on the main
/// thread and renderers read it on theirs, so it sits behind a lock. Heads that share one
/// turn, zoom and scan as one.
private nonisolated final class HeadMotion: @unchecked Sendable {
    /// The view the head starts in and a double tap returns to: straight from the front
    /// and slightly above, so the hairline and the thinning on top both show.
    static let home = HeadPose(yaw: 0, pitch: 0.16, zoom: 1)
    static let pitchRange: ClosedRange<Float> = -0.08...1.3
    static let zoomRange: ClosedRange<Float> = 0.7...2

    private let lock = NSLock()
    private var pose = HeadMotion.home
    /// Turn speed the head keeps, and loses, after a finger lets go.
    private var coast: Float = 0
    private var isReturning = false
    /// With reduced motion the head neither coasts nor glides home.
    private var isStill = false
    private var scanStart: TimeInterval?
    private var lastTime: TimeInterval?

    func setStill(_ value: Bool) {
        lock.withLock {
            isStill = value
        }
    }

    func drag(yaw: Float, pitch: Float) {
        lock.withLock {
            isReturning = false
            coast = 0
            pose.yaw += yaw
            pose.pitch = min(max(pose.pitch + pitch, Self.pitchRange.lowerBound), Self.pitchRange.upperBound)
        }
    }

    /// The finger let go while moving this fast, in radians per second.
    func release(yawSpeed: Float) {
        lock.withLock {
            coast = isStill ? 0 : min(max(yawSpeed, -7), 7)
        }
    }

    func zoom(by factor: Float) {
        lock.withLock {
            isReturning = false
            pose.zoom = min(max(pose.zoom * factor, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
        }
    }

    func returnHome() {
        lock.withLock {
            coast = 0
            // The short way round, however many times the head has been spun.
            pose.yaw = Self.home.yaw + (pose.yaw - Self.home.yaw).remainder(dividingBy: 2 * .pi)
            if isStill {
                pose = Self.home
            } else {
                isReturning = true
            }
        }
    }

    /// The pose at `time`, after coasting or gliding home since the last call, and the
    /// seconds the scan has been running. Linked heads each call this every frame; the
    /// later call of a frame finds almost no time has passed and gets the same answer.
    func advance(to time: TimeInterval) -> (pose: HeadPose, scanElapsed: Double) {
        lock.withLock {
            let step = Float(min(max(time - (lastTime ?? time), 0), 0.1))
            lastTime = max(time, lastTime ?? time)
            let begin = scanStart ?? time
            scanStart = begin

            if isReturning {
                let pull = 1 - exp(-7 * step)
                pose.yaw += (Self.home.yaw - pose.yaw) * pull
                pose.pitch += (Self.home.pitch - pose.pitch) * pull
                pose.zoom += (Self.home.zoom - pose.zoom) * pull
                let left = abs(pose.yaw - Self.home.yaw) + abs(pose.pitch - Self.home.pitch)
                    + abs(pose.zoom - Self.home.zoom)
                if left < 0.002 {
                    pose = Self.home
                    isReturning = false
                }
            } else if coast != 0 {
                pose.yaw += coast * step
                coast *= exp(-3 * step)
                if abs(coast) < 0.02 {
                    coast = 0
                }
            }
            return (pose, max(time - begin, 0))
        }
    }
}

/// Places the head and the camera from SceneKit's render loop, the one place they are
/// moved from. The scan ring and the scan height its shaders read follow the same clock.
private nonisolated final class HeadDriver: NSObject, SCNSceneRendererDelegate {
    private let pivot: SCNNode
    private let camera: SCNNode
    private let lens: SCNCamera?
    private let ring: SCNNode?
    private let materials: [SCNMaterial]
    private let sections: [HeadSection]
    private let range: ClosedRange<Float>
    private let skins: [SCNMaterial]
    private let canGrow: Bool
    private let thinDots: SCNNode?
    private let denseDots: SCNNode?
    private let motion: HeadMotion
    private let look: HeadLook
    private let isStill: Bool

    /// The view's shape is set on the main thread and read by the renderer.
    private let lock = NSLock()
    /// How much taller the view is than the frame the head is composed in (1 or more).
    private var stretch: Float = 1
    /// How far the head is pulled back to fit a frame narrower than it is tall (1 or less).
    private var fit: Float = 1

    /// Degrees the frame covers from top to bottom.
    private static let fieldOfView: Float = 24
    /// Camera distance at zoom 1, and the height it looks at: the head fills the frame from
    /// crown to chin, and the neck and shoulders fall in the bleed below it.
    private static let distance: Float = 3
    private static let targetHeight: Float = 0
    /// How much higher the camera looks when fully zoomed in: at the hair, not the chest.
    private static let zoomLift: Float = 0.27
    /// Seconds for the scan to travel up and back down on a head that keeps its look.
    private static let sweepPeriod = 5.4
    /// The transformation, in seconds: the scan climbs the thin head, the new hair comes
    /// in, stays, and goes again.
    private static let scanTime = 2.0
    private static let growTime = 0.5
    private static let holdTime = 2.0
    private static let fadeTime = 0.5
    /// Frame width over height below which the head is pulled back, so that it still
    /// fits from the side.
    private static let narrowAspect: Float = 0.9

    @MainActor
    init(stage: HeadStage, motion: HeadMotion, look: HeadLook, isStill: Bool) {
        pivot = stage.pivot
        camera = stage.cameraNode
        lens = stage.cameraNode.camera
        ring = stage.ring
        materials = stage.scanMaterials
        sections = stage.sections
        range = HeadStage.scanRange
        skins = stage.skins
        canGrow = stage.canGrow
        thinDots = stage.thinDots
        denseDots = stage.denseDots
        self.motion = motion
        self.look = look
        self.isStill = isStill
        super.init()
        motion.setStill(isStill)
        apply(HeadMotion.home, stretch: 1, fit: 1, scanElapsed: 0)
    }

    /// The view was laid out: how far it reaches below the frame, and the frame's shape.
    func setFrame(stretch: Float, aspect: Float) {
        lock.withLock {
            self.stretch = max(stretch, 1)
            fit = min(max(aspect / Self.narrowAspect, 0.5), 1)
        }
    }

    // MARK: Frames

    func renderer(_ renderer: any SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let (pose, scanElapsed) = motion.advance(to: time)
        let (currentStretch, currentFit) = lock.withLock { (stretch, fit) }
        apply(pose, stretch: currentStretch, fit: currentFit, scanElapsed: scanElapsed)
    }

    private func apply(_ pose: HeadPose, stretch: Float, fit: Float, scanElapsed: Double) {
        pivot.eulerAngles.y = pose.yaw

        let distance = Self.distance / (pose.zoom * fit)
        let closeness = min(max((pose.zoom - 1) / (HeadMotion.zoomRange.upperBound - 1), 0), 1)
        let target = Self.targetHeight + closeness * Self.zoomLift

        // A view taller than the frame sees further down by the same amount: its field of
        // view widens, and the camera slides down so the frame's middle stays on the target.
        let halfHeight = tan(Self.fieldOfView * .pi / 360)
        let fieldOfView = CGFloat(2 * atan(halfHeight * stretch) * 180 / .pi)
        if let lens, abs(lens.fieldOfView - fieldOfView) > 0.01 {
            lens.fieldOfView = fieldOfView
        }
        let drop = (stretch - 1) * distance * halfHeight
        camera.position = SCNVector3(
            0,
            target + sin(pose.pitch) * distance - cos(pose.pitch) * drop,
            cos(pose.pitch) * distance + sin(pose.pitch) * drop
        )
        camera.eulerAngles = SCNVector3(-pose.pitch, 0, 0)

        let moment = moment(at: scanElapsed)
        let y = moment.scanY

        if let ring {
            let section = section(at: y)
            ring.position = SCNVector3(section.center.x, y, section.center.y)
            ring.scale = SCNVector3(section.halfSize.x * 1.12 + 0.012, 1, section.halfSize.y * 1.12 + 0.012)
        }
        let value = NSNumber(value: y)
        for material in materials {
            material.setValue(value, forKey: "scanY")
        }

        // Every frame, even where nothing changes: a value a material is given before its
        // first frame is drawn does not reach its shader.
        ring?.opacity = CGFloat(0.85 * moment.scan)
        let glow = NSNumber(value: moment.scan)
        for skin in skins {
            skin.setValue(glow, forKey: "scanGlow")
        }
        if canGrow {
            let grown = NSNumber(value: moment.grown)
            for skin in skins {
                skin.setValue(grown, forKey: "grown")
            }
        }
        // The maps change places even on a head with no new hair to paint in.
        if let denseDots {
            thinDots?.opacity = CGFloat(1 - moment.grown)
            denseDots.opacity = CGFloat(moment.grown)
        }
    }

    /// What the scan and the new hair are doing `elapsed` seconds after the head appeared.
    private func moment(at elapsed: Double) -> HeadMoment {
        let low = range.lowerBound
        let span = range.upperBound - low
        // The scan of a head that keeps its look: up and down without end, easing at both
        // ends and starting a third of the way up. With reduced motion it rests there.
        let sweep = low + span * Float(0.5 - 0.5 * cos(((isStill ? 0 : elapsed) / Self.sweepPeriod + 0.2) * 2 * .pi))

        switch look {
        case .thinning:
            return HeadMoment(scanY: sweep, scan: 1, grown: 0)
        case .regrown:
            return HeadMoment(scanY: sweep, scan: 1, grown: 1)
        case .transforming:
            // A head with no new hair to bring in has nothing to turn into: it keeps scanning.
            guard canGrow else { return HeadMoment(scanY: sweep, scan: 1, grown: 0) }
            let grownAt = Self.scanTime + Self.growTime
            let fadeAt = grownAt + Self.holdTime
            let time = elapsed.truncatingRemainder(dividingBy: fadeAt + Self.fadeTime)

            let grown: Double
            if time < Self.scanTime {
                grown = 0
            } else if time < grownAt {
                grown = Self.eased((time - Self.scanTime) / Self.growTime)
            } else if time < fadeAt {
                grown = 1
            } else {
                grown = 1 - Self.eased((time - fadeAt) / Self.fadeTime)
            }
            if isStill {
                // Nothing travels: the two looks dissolve into each other under a resting scan.
                return HeadMoment(scanY: sweep, scan: 1, grown: Float(grown))
            }

            // The scan climbs from the brow to the crown and fades there, so the ring never
            // hangs over the head; its line then slides off the top while the hair comes in.
            let top = range.upperBound
            if time < Self.scanTime {
                let climb = Float(Self.eased(time / Self.scanTime))
                let shows = min(time / 0.25, (Self.scanTime - time) / 0.35, 1)
                return HeadMoment(scanY: low + (top - low) * climb, scan: Float(shows), grown: 0)
            }
            if time < grownAt {
                return HeadMoment(scanY: top + Float(time - Self.scanTime) * 0.4, scan: 0, grown: Float(grown))
            }
            return HeadMoment(scanY: -10, scan: 0, grown: Float(grown))
        }
    }

    /// 0 to 1, slow at both ends.
    private static func eased(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        return t * t * (3 - 2 * t)
    }

    private func section(at y: Float) -> HeadSection {
        guard let first = sections.first, let last = sections.last else {
            return HeadSection(y: y, center: .zero, halfSize: SIMD2(0.32, 0.44))
        }
        if y <= first.y { return first }
        if y >= last.y { return last }
        for index in 1..<sections.count where y <= sections[index].y {
            let lower = sections[index - 1]
            let upper = sections[index]
            let t = (y - lower.y) / max(upper.y - lower.y, 0.0001)
            return HeadSection(
                y: y,
                center: simd_mix(lower.center, upper.center, SIMD2(repeating: t)),
                halfSize: simd_mix(lower.halfSize, upper.halfSize, SIMD2(repeating: t))
            )
        }
        return last
    }
}

#if DEBUG
#Preview {
    HeadModelView()
        .frame(height: 360)
        .background { ImmersiveBackdrop() }
}
#endif

#if DEBUG
extension HeadModelView {
    /// A picture of a head as the stage draws it, turned by `yaw` and seen from `pitch`
    /// above, with whether it is the person's own. For looking at a model without the
    /// phone's screen: see `DebugShots`.
    static func still(
        of file: URL?,
        look: HeadLook,
        size: CGSize,
        yaw: Float,
        pitch: Float
    ) async -> (image: UIImage, isOwn: Bool)? {
        guard let assets = await HeadAssets.load(file) else { return nil }
        let stage = HeadStage(assets: assets, scanning: true, mapped: HeadStage.isMapped(assets, look: look))
        stage.scene.background.contents = UIColor(red: 0.07, green: 0.17, blue: 0.13, alpha: 1)
        let motion = HeadMotion()
        let driver = HeadDriver(stage: stage, motion: motion, look: look, isStill: true)
        driver.setFrame(stretch: 1, aspect: Float(size.width / size.height))
        motion.drag(yaw: yaw, pitch: pitch - HeadMotion.home.pitch)

        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = stage.scene
        renderer.pointOfView = stage.cameraNode
        // Twice: what a material is told before its first frame does not reach its shader.
        var image = UIImage()
        for frame in 0..<2 {
            let time = TimeInterval(frame) / 60
            driver.renderer(renderer, updateAtTime: time)
            image = renderer.snapshot(atTime: time, with: size, antialiasingMode: .multisampling4X)
        }
        return (image, assets.isOwn)
    }
}
#endif
