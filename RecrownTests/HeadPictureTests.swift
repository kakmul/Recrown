import UIKit
import XCTest
@testable import Recrown

/// The example head: its pictures, where they go in a frame and what the scan over them does.
@MainActor
final class HeadPictureTests: XCTestCase {
    func testThePicturesShipWithTheAppAndAreLaidOutAlike() throws {
        for name in ["ExampleHead", "ExampleHeadFuller", "ExampleHeadTurned"] {
            let image = try XCTUnwrap(UIImage(named: name), name)
            XCTAssertEqual(image.size.width / image.size.height, HeadPlace.aspect, accuracy: 0.001, name)
        }
    }

    func testTheHeadFillsAWideFrameAndIsMadeSmallerInANarrowOne() {
        let wide = HeadPlace(width: 400, height: 300)
        XCTAssertEqual(wide.frameHeight, 300, accuracy: 0.01)
        XCTAssertEqual(wide.picture.minY, 0, accuracy: 0.01)
        XCTAssertEqual(wide.picture.midX, 200, accuracy: 0.01)
        // The shoulders reach far enough down to fill what the screens let them spill into.
        XCTAssertGreaterThan(wide.picture.maxY, 300 + 110)

        let narrow = HeadPlace(width: 180, height: 400)
        XCTAssertEqual(narrow.frameHeight, 200, accuracy: 0.01)
        XCTAssertEqual(narrow.picture.minY, 100, accuracy: 0.01, "It stays in the middle of the frame.")
    }

    func testTheScanStaysOnTheHairAndTheHairFillsInAfterIt() {
        for tenth in 0..<100 {
            let time = Double(tenth) / 10
            for look in [HeadLook.thinning, .fuller, .transforming, .turned] {
                let moment = HeadMoment.at(time, look: look, isStill: false)
                XCTAssertTrue(HeadMoment.range.contains(moment.height), "\(look) at \(time)")
                XCTAssertTrue((0...1).contains(moment.grown), "\(look) at \(time)")
                XCTAssertTrue((0...1).contains(moment.scan), "\(look) at \(time)")
            }
        }
        XCTAssertEqual(HeadMoment.at(1, look: .transforming, isStill: false).grown, 0)
        XCTAssertEqual(HeadMoment.at(3.5, look: .transforming, isStill: false).grown, 1)
        XCTAssertEqual(HeadMoment.at(3.5, look: .transforming, isStill: false).scan, 0)
        XCTAssertEqual(HeadMoment.at(1, look: .thinning, isStill: false).grown, 0)
    }

    func testNothingTravelsWithReducedMotion() {
        let first = HeadMoment.at(0, look: .turned, isStill: true)
        XCTAssertEqual(HeadMoment.at(2.7, look: .turned, isStill: true), first)
        XCTAssertEqual(HeadMoment.at(2.7, look: .transforming, isStill: true).height, first.height)
    }
}
