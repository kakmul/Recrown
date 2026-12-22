import SceneKit
import simd

/// How a model file has to be turned to stand the way the app's own head does: +Y up and
/// facing +Z.
///
/// The file says which way is up, and SceneKit hands the model over as it is written
/// instead of standing it up. Nothing in the file says which way the model faces, so that
/// is read from its shape: a person is the same on the left as on the right and not front
/// to back, so going down from the crown the middle of the outline stays put from side to
/// side and wanders front to back (brow, nose, chin, neck, chest). Along that line the
/// model is taken to face the positive way, as model files do: +Z in the usual file, and
/// +X in the ones Tripo's converter writes with Z up.
nonisolated enum ModelStance {
    /// The turn that stands a scene's model up and faces it forward.
    static func upright(for scene: SCNScene) -> simd_float4x4 {
        upright(up: up(of: scene), points: points(in: scene.rootNode))
    }

    /// The same, from the way that is up in the file and the model's corners as the file
    /// has them.
    static func upright(up: SIMD3<Float>, points: [SIMD3<Float>]) -> simd_float4x4 {
        let stand = standing(up)
        let stood = points.map { simd_act(stand, $0) }
        guard facesSideways(stood) else { return simd_float4x4(stand) }
        return simd_float4x4(simd_quatf(angle: -.pi / 2, axis: SIMD3(0, 1, 0)) * stand)
    }

    /// Which way is up in a scene's file. Y where the file doesn't say.
    static func up(of scene: SCNScene) -> SIMD3<Float> {
        guard let value = scene.attribute(forKey: SCNScene.Attribute.upAxis.rawValue) as? NSValue else {
            return SIMD3(0, 1, 0)
        }
        let axis = value.scnVector3Value
        let up = SIMD3(Float(axis.x), Float(axis.y), Float(axis.z))
        let length = simd_length(up)
        return length.isFinite && length > 0.5 ? up / length : SIMD3(0, 1, 0)
    }

    /// Whether a model that stands upright has its face along X instead of Z: its middle
    /// wanders clearly more along X than along Z on the way down.
    static func facesSideways(_ points: [SIMD3<Float>]) -> Bool {
        guard points.count >= 200 else { return false }
        var low = Float.infinity, high = -Float.infinity
        for point in points {
            low = min(low, point.y)
            high = max(high, point.y)
        }
        let height = high - low
        guard height.isFinite, height > 0 else { return false }

        let sliceCount = 24
        var sums = [SIMD2<Double>](repeating: .zero, count: sliceCount)
        var sizes = [Int](repeating: 0, count: sliceCount)
        for point in points {
            let index = min(sliceCount - 1, max(0, Int((high - point.y) / height * Float(sliceCount))))
            sums[index] += SIMD2(Double(point.x), Double(point.z))
            sizes[index] += 1
        }
        // A slice with a stray strand of hair in it and little else says nothing.
        let enough = max(8, points.count / (sliceCount * 20))
        var middles: [SIMD2<Double>] = []
        for index in 0..<sliceCount where sizes[index] >= enough {
            middles.append(sums[index] / Double(sizes[index]))
        }
        guard middles.count >= 6 else { return false }

        let mean = middles.reduce(SIMD2<Double>.zero, +) / Double(middles.count)
        let wander = middles.reduce(SIMD2<Double>.zero) { $0 + ($1 - mean) * ($1 - mean) }
        // A middle that barely moves at all (under a hundredth of the height) says nothing:
        // a ball has no front.
        let least = Double(height) * 0.01
        guard wander.x / Double(middles.count) > least * least else { return false }
        // Half as far again, squared: these are sums of squares.
        return wander.x > wander.y * 2.25
    }

    /// The corners of every mesh under a node, in that node's own space. Enough of them to
    /// find an outline: a dense mesh is thinned out.
    static func points(in root: SCNNode, perMesh limit: Int = 60_000) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        root.enumerateHierarchy { node, _ in
            guard let source = node.geometry?.sources(for: .vertex).first,
                  source.usesFloatComponents,
                  source.componentsPerVector >= 3,
                  source.bytesPerComponent == MemoryLayout<Float>.size else { return }
            let matrix = root.simdConvertTransform(matrix_identity_float4x4, from: node)
            let count = source.vectorCount
            let step = max(1, count / max(1, limit))
            let stride = source.dataStride
            let offset = source.dataOffset
            source.data.withUnsafeBytes { raw in
                var index = 0
                while index < count {
                    let at = offset + index * stride
                    guard at + 3 * MemoryLayout<Float>.size <= raw.count else { break }
                    let moved = matrix * SIMD4(
                        raw.loadUnaligned(fromByteOffset: at, as: Float.self),
                        raw.loadUnaligned(fromByteOffset: at + MemoryLayout<Float>.size, as: Float.self),
                        raw.loadUnaligned(fromByteOffset: at + 2 * MemoryLayout<Float>.size, as: Float.self),
                        1
                    )
                    points.append(SIMD3(moved.x, moved.y, moved.z))
                    index += step
                }
            }
        }
        return points
    }

    /// The turn that takes the file's up to +Y.
    private static func standing(_ up: SIMD3<Float>) -> simd_quatf {
        let still = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        let length = simd_length(up)
        guard length.isFinite, length > 0.5 else { return still }
        let from = up / length
        let lean = simd_dot(from, SIMD3(0, 1, 0))
        if lean > 0.999 { return still }
        // Upside down: turned over about the line of sight, which keeps the face forward.
        if lean < -0.999 { return simd_quatf(angle: .pi, axis: SIMD3(0, 0, 1)) }
        return simd_quatf(from: from, to: SIMD3(0, 1, 0))
    }
}

/// Lays the sample head's density map on another head of about the same size that stands
/// in the same place.
nonisolated enum ScalpMapFit {
    /// Moves each sample (x, y, z, normal x, y, z, thinning) along its line from the
    /// middle of the head until it lies on the other head, and turns it to face out along
    /// that line. A sample with nothing of the other head in its direction is left out.
    static func laid(_ rows: [[Float]], on surface: [SIMD3<Float>], around center: SIMD3<Float>) -> [[Float]] {
        guard !rows.isEmpty, surface.count >= 100 else { return [] }

        // The other head's corners, sorted by the direction they lie in.
        let cells: Float = 40
        func cell(_ direction: SIMD3<Float>) -> SIMD3<Int> {
            let scaled = (direction + 1) * (cells / 2)
            return SIMD3(Int(scaled.x), Int(scaled.y), Int(scaled.z))
        }
        func key(_ cell: SIMD3<Int>) -> Int {
            (cell.x * 64 + cell.y) * 64 + cell.z
        }
        var directions = [SIMD3<Float>](repeating: .zero, count: surface.count)
        var distances = [Float](repeating: 0, count: surface.count)
        var sorted: [Int: [Int]] = [:]
        for (index, point) in surface.enumerated() {
            let offset = point - center
            let distance = simd_length(offset)
            guard distance.isFinite, distance > 0.01 else { continue }
            directions[index] = offset / distance
            distances[index] = distance
            sorted[key(cell(directions[index])), default: []].append(index)
        }

        // Within about four degrees of the sample's own direction.
        let near: Float = 0.9976
        var laid: [[Float]] = []
        laid.reserveCapacity(rows.count)
        for row in rows where row.count >= 7 {
            let offset = SIMD3(row[0], row[1], row[2]) - center
            let length = simd_length(offset)
            guard length.isFinite, length > 0.01 else { continue }
            let direction = offset / length
            let home = cell(direction)

            var found: [Int] = []
            for x in -1...1 {
                for y in -1...1 {
                    for z in -1...1 {
                        found += sorted[key(home &+ SIMD3(x, y, z))] ?? []
                    }
                }
            }
            guard found.count >= 3 else { continue }
            // The surface is where most of them are. A stray strand of hair standing off
            // the head is not it.
            let middle = found.map { distances[$0] }.sorted()[found.count / 2]
            var best: Int?
            var bestAim = near
            for index in found where abs(distances[index] - middle) <= 0.06 {
                let aim = simd_dot(directions[index], direction)
                if aim >= bestAim {
                    bestAim = aim
                    best = index
                }
            }
            guard let best else { continue }
            let point = surface[best]
            laid.append([point.x, point.y, point.z, direction.x, direction.y, direction.z, row[6]])
        }
        return laid
    }
}
