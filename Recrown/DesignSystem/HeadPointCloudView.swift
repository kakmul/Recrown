import SwiftUI

/// One sample on the surface of the stylised head.
nonisolated struct HeadPoint: Sendable {
    var x: Float
    var y: Float
    var z: Float
    /// Whether the point sits on the hair-bearing scalp (as opposed to face, neck or shoulders).
    var isScalp: Bool
    /// 0 = thinning, 1 = dense. Only meaningful for scalp points.
    var density: Float
    /// Extra opacity multiplier, used to fade the shoulders out.
    var fade: Float
}

/// Builds the point cloud once. The head is described by horizontal cross-sections
/// (half-width, front depth, back depth at every height), then dressed with a nose,
/// brow, ears, a neck and the top of the shoulders.
/// Axes: +y is up (chin at -1, top of the head at +1), +z is toward the face.
nonisolated enum HeadGeometry {
    static let points: [HeadPoint] = build()

    typealias Key = (at: Float, value: Float)

    // Cross-section of the lower head, from under the chin up to the widest part of the skull.
    private static let widthKeys: [Key] = [
        (-1.00, 0.12), (-0.85, 0.33), (-0.70, 0.45), (-0.50, 0.555),
        (-0.30, 0.62), (-0.10, 0.665), (0.10, 0.685), (0.30, 0.69),
    ]
    private static let frontKeys: [Key] = [
        (-1.00, 0.52), (-0.85, 0.71), (-0.70, 0.78), (-0.50, 0.83),
        (-0.30, 0.86), (-0.10, 0.86), (0.10, 0.85), (0.30, 0.84),
    ]
    private static let backKeys: [Key] = [
        (-1.00, 0.30), (-0.85, 0.38), (-0.70, 0.44), (-0.50, 0.56),
        (-0.30, 0.72), (-0.10, 0.86), (0.10, 0.93), (0.30, 0.95),
    ]
    /// Height of the hairline by angle away from the front (degrees): high over the
    /// forehead, dipping at the temples, over the ears and down to the nape.
    private static let hairlineKeys: [Key] = [
        (0, 0.62), (30, 0.61), (55, 0.45), (72, 0.16),
        (100, 0.14), (118, -0.22), (150, -0.42), (180, -0.45),
    ]

    private static let neckRadius: Float = 0.40
    private static let neckCenterZ: Float = -0.06

    /// Half-width, front depth and back depth of the head at height `y`.
    static func section(at y: Float) -> (width: Float, front: Float, back: Float) {
        if y >= 0.3 {
            // The skull above its widest point is a slightly squared-off dome.
            let u = min((y - 0.3) / 0.7, 1)
            let cap = pow(max(0, 1 - pow(u, 2.2)), 1 / 2.2)
            return (0.69 * cap, 0.84 * cap, 0.95 * cap)
        }
        return (spline(widthKeys, y), spline(frontKeys, y), spline(backKeys, y))
    }

    /// Smooth interpolation through `keys` (sorted by `at`), clamped at both ends.
    private static func spline(_ keys: [Key], _ position: Float) -> Float {
        guard let first = keys.first, let last = keys.last else { return 0 }
        if position <= first.at { return first.value }
        if position >= last.at { return last.value }
        var index = 0
        while index < keys.count - 2 && keys[index + 1].at <= position {
            index += 1
        }
        func tangent(_ i: Int) -> Float {
            let lower = keys[max(i - 1, 0)]
            let upper = keys[min(i + 1, keys.count - 1)]
            return (upper.value - lower.value) / (upper.at - lower.at)
        }
        let start = keys[index]
        let end = keys[index + 1]
        let span = end.at - start.at
        let t = (position - start.at) / span
        let t2 = t * t
        let t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * start.value
            + (t3 - 2 * t2 + t) * span * tangent(index)
            + (-2 * t3 + 3 * t2) * end.value
            + (t3 - t2) * span * tangent(index + 1)
    }

    /// A soft spot around `center` that fades out over `radius`.
    private static func spot(_ point: SIMD3<Float>, around center: SIMD3<Float>, radius: Float) -> Float {
        let delta = point - center
        return exp(-(delta * delta).sum() / (radius * radius))
    }

    private static func build() -> [HeadPoint] {
        var points: [HeadPoint] = []
        points.reserveCapacity(3600)

        let count = 2700
        let goldenAngle = Float.pi * (3 - Float(5).squareRoot())

        // Where the demo density map thins: the crown and both temples.
        let crown = SIMD3<Float>(0, 0.80, -section(at: 0.80).back)
        let templeSection = section(at: 0.56)
        let templeAngle: Float = 40 * .pi / 180
        let templeRight = SIMD3<Float>(
            templeSection.width * sin(templeAngle),
            0.56,
            templeSection.front * cos(templeAngle)
        )
        let templeLeft = SIMD3<Float>(-templeRight.x, templeRight.y, templeRight.z)

        // Head: one point per height on a golden-angle spiral, which spreads them evenly.
        for index in 0..<count {
            let y = 1 - 2 * (Float(index) + 0.5) / Float(count)
            if y < -0.94 { continue }
            let phi = goldenAngle * Float(index)
            let sinPhi = sin(phi)
            let cosPhi = cos(phi)
            let shape = section(at: y)
            var x = shape.width * sinPhi
            var z = (cosPhi >= 0 ? shape.front : shape.back) * cosPhi

            // The nape disappears into the neck.
            if y < -0.6 {
                let nx = x / neckRadius
                let nz = (z - neckCenterZ) / neckRadius
                if nx * nx + nz * nz < 0.9 { continue }
            }

            if cosPhi > 0 {
                let nose = exp(-pow(x / 0.085, 2) - pow((y + 0.20) / 0.15, 2))
                let bridge = exp(-pow(x / 0.07, 2) - pow((y - 0.02) / 0.20, 2))
                let eyes = exp(-pow((abs(x) - 0.27) / 0.11, 2) - pow((y - 0.03) / 0.08, 2))
                let brow = exp(-pow((y - 0.17) / 0.07, 2)) * cosPhi
                let lips = exp(-pow(x / 0.16, 2) - pow((y + 0.52) / 0.06, 2))
                let chin = exp(-pow(x / 0.16, 2) - pow((y + 0.84) / 0.09, 2))
                z += 0.17 * nose + 0.04 * bridge - 0.055 * eyes + 0.03 * brow + 0.025 * lips + 0.035 * chin
            }
            if abs(sinPhi) > 0.8 {
                let ear = exp(-pow((y + 0.08) / 0.16, 2) - pow((z + 0.10) / 0.10, 2))
                x += (sinPhi > 0 ? 1 : -1) * 0.11 * ear
            }

            let angleFromFront = abs(atan2(sinPhi, cosPhi)) * 180 / .pi
            let isScalp = y > spline(hairlineKeys, angleFromFront)

            var density: Float = 1
            if isScalp {
                let position = SIMD3<Float>(x, y, z)
                let speckle = Float((index &* 2_654_435_761) % 1000) / 1000 - 0.5
                density = 1
                    - 0.85 * spot(position, around: crown, radius: 0.33)
                    - 0.70 * spot(position, around: templeLeft, radius: 0.22)
                    - 0.70 * spot(position, around: templeRight, radius: 0.22)
                    + 0.12 * speckle
                density = min(max(density, 0), 1)
            }

            points.append(HeadPoint(x: x, y: y, z: z, isScalp: isScalp, density: density, fade: 1))
        }

        // Neck, widening into the top of the shoulders and fading out.
        var y: Float = -0.62
        var ringIndex = 0
        while y > -1.46 {
            let shoulder = min(max((-1.02 - y) / 0.43, 0), 1)
            let radiusX = neckRadius + 0.85 * pow(shoulder, 1.6)
            let radiusZ = neckRadius + 0.14 * shoulder
            let fade = 1 - 0.92 * min(max((-0.95 - y) / 0.5, 0), 1)
            let samples = Int(Float.pi * (radiusX + radiusZ) / 0.062)
            let head = y > -0.94 ? section(at: y) : nil
            let stagger: Float = ringIndex % 2 == 0 ? 0 : 0.5

            for sample in 0..<samples {
                let angle = (Float(sample) + stagger) / Float(samples) * 2 * .pi
                let x = cos(angle) * radiusX
                let z = sin(angle) * radiusZ + neckCenterZ
                if let head {
                    // Skip the part of the neck hidden inside the jaw.
                    let hx = x / head.width
                    let hz = z / (z >= 0 ? head.front : head.back)
                    if hx * hx + hz * hz < 1 { continue }
                }
                points.append(HeadPoint(x: x, y: y, z: z, isScalp: false, density: 1, fade: fade))
            }
            y -= 0.052
            ringIndex += 1
        }

        return points
    }
}

/// A slowly turning 3D point cloud of a head with a density map on the scalp
/// (mint = dense, gold = thinning) and a scan plane sweeping over it.
/// Designed for dark backgrounds: points are drawn with additive blending.
struct HeadPointCloudView: View {
    var scanning = true
    var spinSpeed = 0.42

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        // 60 fps is plenty for a slow turn; ProMotion's 120 would double the work for nothing.
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 2.2 : timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                render(&context, size: size, time: time)
            }
        }
        .accessibilityHidden(true)
    }

    private func render(_ context: inout GraphicsContext, size: CGSize, time: Double) {
        let scale = Float(min(size.height * 0.37, size.width * 0.40))
        guard scale > 1 else { return }
        let dotScale = CGFloat(min(max(scale / 150, 0.62), 1.25))
        let midX = Float(size.width) * 0.5
        let midY = Float(size.height) * 0.5

        let yaw = Float(time * spinSpeed) + 0.55
        let pitch: Float = 0.30
        let cosYaw = cos(yaw), sinYaw = sin(yaw)
        let cosPitch = cos(pitch), sinPitch = sin(pitch)
        let camera: Float = 4.8

        let scanActive = scanning && !reduceMotion
        let scanY: Float = 0.04 + 0.96 * Float(sin(time * 0.9))

        // Model space -> screen space, looking slightly down at the top of the head.
        func project(_ x: Float, _ y: Float, _ z: Float) -> (point: CGPoint, depth: Float) {
            let x1 = x * cosYaw + z * sinYaw
            let z1 = -x * sinYaw + z * cosYaw
            let y2 = y * cosPitch - z1 * sinPitch
            let z2 = y * sinPitch + z1 * cosPitch
            let perspective = camera / (camera - z2)
            let point = CGPoint(
                x: CGFloat(midX + x1 * perspective * scale),
                y: CGFloat(midY - (y2 + 0.2) * perspective * scale)
            )
            return (point, z2)
        }

        context.blendMode = .plusLighter

        // The scan plane: a ring hugging the head at the current scan height.
        if scanActive, scanY > -0.9, scanY < 0.985 {
            let shape = HeadGeometry.section(at: scanY)
            var ringPath = Path()
            let segments = 72
            for segment in 0...segments {
                let angle = Float(segment) / Float(segments) * 2 * .pi
                let sinAngle = sin(angle)
                let cosAngle = cos(angle)
                let projected = project(
                    (shape.width + 0.08) * sinAngle,
                    scanY,
                    ((cosAngle >= 0 ? shape.front : shape.back) + 0.08) * cosAngle
                )
                if segment == 0 {
                    ringPath.move(to: projected.point)
                } else {
                    ringPath.addLine(to: projected.point)
                }
            }
            context.stroke(
                ringPath,
                with: .color(Color(red: 0.95, green: 0.84, blue: 0.6).opacity(0.45)),
                lineWidth: 1
            )
        }

        // Thousands of separate fills per frame would be wasteful, so dots that share a
        // color and a similar opacity are collected into one path and filled together.
        // Only the few dots lit by the scan plane are drawn one by one.
        let tones = Self.tones
        var batches = [Path](repeating: Path(), count: tones.count * Self.alphaSteps)

        for point in HeadGeometry.points {
            let projected = project(point.x, point.y, point.z)
            let depth = min(max((projected.depth + 1.2) / 2.4, 0), 1)
            let lit = Double(depth * depth)

            let tone: Int
            var alpha: Double
            var radius: CGFloat

            if point.isScalp {
                tone = min(Int(point.density * Float(Self.densitySteps)), Self.densitySteps - 1)
                alpha = 0.14 + 0.86 * lit
                radius = 0.9 + 1.5 * CGFloat(depth)
            } else {
                tone = Self.densitySteps
                alpha = (0.08 + 0.44 * lit) * Double(point.fade)
                radius = 0.6 + 0.95 * CGFloat(depth)
            }

            var glow = 0.0
            if scanActive {
                let distance = (point.y - scanY) / 0.075
                glow = Double(exp(-distance * distance)) * Double(point.fade)
            }

            if glow > 0.04 {
                let base = tones[tone]
                radius = (radius + CGFloat(glow) * 1.1) * dotScale
                alpha = min(1, alpha + glow * 0.7 * (0.35 + 0.65 * Double(depth)))
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: projected.point.x - radius,
                        y: projected.point.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )),
                    with: .color(Color(
                        red: base.red + (1.0 - base.red) * glow * 0.75,
                        green: base.green + (0.96 - base.green) * glow * 0.75,
                        blue: base.blue + (0.86 - base.blue) * glow * 0.75,
                        opacity: alpha
                    ))
                )
            } else {
                radius *= dotScale
                let step = min(Int(alpha * Double(Self.alphaSteps)), Self.alphaSteps - 1)
                batches[tone * Self.alphaSteps + step].addEllipse(in: CGRect(
                    x: projected.point.x - radius,
                    y: projected.point.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }
        }

        for tone in tones.indices {
            let color = tones[tone]
            for step in 0..<Self.alphaSteps {
                let path = batches[tone * Self.alphaSteps + step]
                if path.isEmpty { continue }
                let alpha = (Double(step) + 0.5) / Double(Self.alphaSteps)
                context.fill(
                    path,
                    with: .color(Color(red: color.red, green: color.green, blue: color.blue, opacity: alpha))
                )
            }
        }
    }

    private static let densitySteps = 6
    private static let alphaSteps = 12

    /// The palette of the cloud: `densitySteps` scalp tones running from gold (thinning)
    /// to mint (dense), followed by one neutral tone for face, neck and shoulders.
    private static let tones: [(red: Double, green: Double, blue: Double)] = {
        var result: [(red: Double, green: Double, blue: Double)] = []
        for step in 0..<densitySteps {
            let density = (Double(step) + 0.5) / Double(densitySteps)
            result.append((
                red: 0.97 + (0.56 - 0.97) * density,
                green: 0.76 + (0.87 - 0.76) * density,
                blue: 0.38 + (0.75 - 0.38) * density
            ))
        }
        result.append((red: 0.80, green: 0.88, blue: 0.84))
        return result
    }()
}

/// Explains the two colors of the density map.
struct DensityLegend: View {
    var body: some View {
        HStack(spacing: 18) {
            item("Dense", color: Theme.brand)
            item("Thinning", color: Theme.gold)
        }
        .font(.system(.caption, weight: .medium))
        .foregroundStyle(Theme.inkSecondary)
        // The legend can sit on top of the head, so it brings its own dark backing.
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.black.opacity(0.32), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Density map. Green is dense, gold is thinning.")
    }

    private func item(_ label: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
        }
    }
}
