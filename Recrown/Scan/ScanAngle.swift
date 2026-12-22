import Foundation

/// The five views that make up a scan, in the order they are taken.
nonisolated enum ScanAngle: String, Codable, CaseIterable, Identifiable, Sendable {
    case front, left, right, top, back

    var id: Self { self }

    var title: String {
        switch self {
        case .front: "Front"
        case .left: "Left side"
        case .right: "Right side"
        case .top: "Top"
        case .back: "Back"
        }
    }

    /// What the view shows, for the list before the scan starts.
    var shows: String {
        switch self {
        case .front: "Hairline and temples"
        case .left: "Left temple"
        case .right: "Right temple"
        case .top: "Top and crown"
        case .back: "Back of the head"
        }
    }

    /// How to take it, shown above the camera.
    var instruction: String {
        switch self {
        case .front: "Face the camera and lift your hair off your forehead."
        case .left: "Turn your head so the camera sees your left side, from temple to ear."
        case .right: "Turn the other way so the camera sees your right side, from temple to ear."
        case .top: "Hold the phone above your head, pointing down at your crown."
        case .back: "Hold the phone behind your head, about an arm’s length away."
        }
    }

    /// Whether the camera draws an outline to line the head up with. The side views go
    /// without one.
    var showsOutline: Bool {
        self != .left && self != .right
    }

    /// The views nobody can frame by eye start with the timer on.
    var startsWithTimer: Bool {
        self == .top || self == .back
    }

    /// The views a tidy picture of the head is drawn for when a 3D model is built from
    /// drawn pictures, the front first. The view from above is not one of them, since no
    /// model service has a place for it: it goes along with the others as a reference.
    static let drawnViews: [ScanAngle] = [.front, .left, .right, .back]

    /// The photos a drawing of this view is made from, the one that shows the view first.
    /// The photo from above goes with every view: it alone shows how thin the hair is on top.
    var references: [ScanAngle] {
        switch self {
        case .front: [.front, .left, .right, .top]
        case .left: [.left, .front, .top]
        case .right: [.right, .front, .top]
        case .back: [.back, .top, .left, .right]
        case .top: [.top]
        }
    }

    /// Its place in the scan, counting from 1.
    var number: Int {
        (Self.allCases.firstIndex(of: self) ?? 0) + 1
    }

    var next: ScanAngle? {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self), index + 1 < all.count else { return nil }
        return all[index + 1]
    }
}
