import SceneKit
import XCTest
@testable import Recrown

/// How a model file is stood up and faced forward, and how the sample's density map is
/// laid on another head.
final class ModelStanceTests: XCTestCase {
    /// The corners of a rough head and shoulders that stands with +Y up and faces +Z: the
    /// same left and right, with the face ahead of the skull and the chest behind it.
    private static func bust() -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        func ring(y: Float, width: Float, depth: Float, forward: Float) {
            for step in 0..<48 {
                let angle = Float(step) / 48 * 2 * .pi
                points.append(SIMD3(cos(angle) * width / 2, y, forward + sin(angle) * depth / 2))
            }
        }
        // Crown to chin: the skull sits back, the face comes forward.
        for step in 0..<20 {
            let down = Float(step) / 19
            let round = sin(max(down, 0.08) * .pi * 0.9)
            ring(y: 0.5 - down * 0.55, width: 0.5 * round, depth: 0.6 * round, forward: -0.05 + down * 0.12)
        }
        // Neck, then shoulders: wide from side to side and set back.
        for step in 0..<6 {
            ring(y: -0.08 - Float(step) * 0.03, width: 0.3, depth: 0.3, forward: -0.02)
        }
        for step in 0..<10 {
            ring(y: -0.28 - Float(step) * 0.022, width: 0.8, depth: 0.42, forward: -0.09)
        }
        return points
    }

    private func assertClose(
        _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ message: String = "", file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertLessThan(simd_distance(a, b), 0.001, "\(a) is not \(b). \(message)", file: file, line: line)
    }

    private func turned(_ matrix: simd_float4x4, _ point: SIMD3<Float>) -> SIMD3<Float> {
        let moved = matrix * SIMD4(point, 1)
        return SIMD3(moved.x, moved.y, moved.z)
    }

    func testAModelThatStandsFacingForwardIsLeftAsItIs() {
        let upright = ModelStance.upright(up: SIMD3(0, 1, 0), points: Self.bust())

        assertClose(turned(upright, SIMD3(1, 0, 0)), SIMD3(1, 0, 0))
        assertClose(turned(upright, SIMD3(0, 1, 0)), SIMD3(0, 1, 0))
        assertClose(turned(upright, SIMD3(0, 0, 1)), SIMD3(0, 0, 1))
    }

    /// The way Tripo's converter writes a model: Z up, facing +X.
    func testAModelWrittenWithZUpAndFacingXIsStoodUpFacingForward() {
        // The bust, written that way: its front (+Z) along +X, its top (+Y) along +Z.
        let written = Self.bust().map { SIMD3($0.z, $0.x, $0.y) }

        let upright = ModelStance.upright(up: SIMD3(0, 0, 1), points: written)

        assertClose(turned(upright, SIMD3(0, 0, 1)), SIMD3(0, 1, 0), "The top goes up.")
        assertClose(turned(upright, SIMD3(1, 0, 0)), SIMD3(0, 0, 1), "The face goes forward.")
        // Every corner is back where the bust has it.
        for (point, original) in zip(written, Self.bust()).prefix(200) {
            assertClose(turned(upright, point), original)
        }
    }

    /// The way most Z-up files are written: facing -Y. Standing it up is all it needs.
    func testAModelWrittenWithZUpAndFacingMinusYIsOnlyStoodUp() {
        let written = Self.bust().map { SIMD3($0.x, -$0.z, $0.y) }

        let upright = ModelStance.upright(up: SIMD3(0, 0, 1), points: written)

        for (point, original) in zip(written, Self.bust()).prefix(200) {
            assertClose(turned(upright, point), original)
        }
    }

    func testAShapeWithNoClearFrontIsNotTurned() {
        // A ball: nothing wanders either way.
        var ball: [SIMD3<Float>] = []
        for ring in 1..<24 {
            let tilt = Float(ring) / 24 * .pi
            for step in 0..<24 {
                let angle = Float(step) / 24 * 2 * .pi
                ball.append(SIMD3(sin(tilt) * cos(angle), cos(tilt), sin(tilt) * sin(angle)))
            }
        }
        XCTAssertFalse(ModelStance.facesSideways(ball))
        XCTAssertFalse(ModelStance.facesSideways([]))
    }

    func testAFileSaysWhichWayIsUp() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "stance-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        for (axis, expected) in [("Z", SIMD3<Float>(0, 0, 1)), ("Y", SIMD3<Float>(0, 1, 0))] {
            let file = folder.appending(path: "up-\(axis).usda")
            let text = """
            #usda 1.0
            (
                defaultPrim = "root"
                metersPerUnit = 1
                upAxis = "\(axis)"
            )

            def Xform "root"
            {
                def Mesh "mesh"
                {
                    int[] faceVertexCounts = [3]
                    int[] faceVertexIndices = [0, 1, 2]
                    point3f[] points = [(0, 0, 0), (1, 0, 0), (0, 0, 1)]
                }
            }
            """
            try Data(text.utf8).write(to: file)
            let scene = try SCNScene(url: file, options: nil)

            XCTAssertEqual(ModelStance.up(of: scene), expected, "upAxis \(axis)")
            XCTAssertEqual(ModelStance.points(in: scene.rootNode).count, 3)
        }
    }

    // MARK: - The density map on another head

    /// The corners of a ball of this size around the origin, top half only.
    private static func dome(radius: Float) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        for ring in 0...60 {
            let tilt = Float(ring) / 60 * .pi / 2
            for step in 0..<240 {
                let angle = Float(step) / 240 * 2 * .pi
                points.append(SIMD3(sin(tilt) * cos(angle), cos(tilt), sin(tilt) * sin(angle)) * radius)
            }
        }
        return points
    }

    func testTheMapIsMovedOutToTheOtherHeadsSurface() {
        var surface = Self.dome(radius: 0.5)
        // A strand of hair standing well off the head, right above one of the samples.
        surface.append(SIMD3(0, 0.9, 0))

        let rows: [[Float]] = [
            [0, 0.4, 0, 0, 1, 0, 0.8],
            [0.2, 0.3, 0.1, 0, 1, 0, 0.3],
            [-0.25, 0.2, -0.2, 0, 1, 0, 0],
        ]
        let laid = ScalpMapFit.laid(rows, on: surface, around: .zero)

        XCTAssertEqual(laid.count, 3)
        for (row, original) in zip(laid, rows) {
            let point = SIMD3(row[0], row[1], row[2])
            XCTAssertEqual(simd_length(point), 0.5, accuracy: 0.005, "On the surface, not on the strand.")
            let direction = simd_normalize(SIMD3(original[0], original[1], original[2]))
            XCTAssertGreaterThan(simd_dot(simd_normalize(point), direction), 0.997, "Along the same line.")
            assertClose(SIMD3(row[3], row[4], row[5]), direction, "Facing out along it.")
            XCTAssertEqual(row[6], original[6], "As thin as it was.")
        }
    }

    func testASampleWithNoSurfaceInItsDirectionIsLeftOut() {
        let rows: [[Float]] = [
            [0, 0.4, 0, 0, 1, 0, 0.5],
            // Straight down, where the dome has nothing.
            [0, -0.4, 0, 0, -1, 0, 0.5],
        ]
        let laid = ScalpMapFit.laid(rows, on: Self.dome(radius: 0.5), around: .zero)

        XCTAssertEqual(laid.count, 1)
        XCTAssertEqual(laid.first?[1] ?? 0, 0.5, accuracy: 0.005)
        XCTAssertTrue(ScalpMapFit.laid(rows, on: [], around: .zero).isEmpty)
    }
}
