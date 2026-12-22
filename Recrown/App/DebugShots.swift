#if DEBUG
import SwiftUI

/// `-debugShots YES` draws the head the app shows, as its screens draw it, into pictures
/// under `Library/Caches/shots`, after a picture of the screen itself (`screen.png`). They
/// can be copied off the phone and looked at there, which is the only way to see a page or
/// a real model's fit when the phone's screen is out of sight.
enum DebugShots {
    static func takeIfAsked() async {
        guard UserDefaults.standard.bool(forKey: "debugShots") else { return }
        let folder = URL.cachesDirectory.appending(path: "shots")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        // The screen itself first, once its opening animation has run, so a page that was
        // opened directly can be looked at.
        try? await Task.sleep(for: .seconds(3.5))
        try? screen()?.write(to: folder.appending(path: "screen.png"))

        let file = HeadModelBuilder.shared.ownModel
        let size = CGSize(width: 480, height: 600)
        let shots: [(name: String, look: HeadLook, yaw: Float, pitch: Float)] = [
            ("front", .transforming, 0, 0.16),
            ("month1", .thinning, 0, 0.16),
            ("month6", .regrown, 0, 0.16),
            ("side", .thinning, 1.25, 0.16),
            ("back", .thinning, .pi, 0.3),
            ("top", .thinning, 0, 1.25),
        ]
        var notes: [String] = []
        for shot in shots {
            guard let still = await HeadModelView.still(
                of: file, look: shot.look, size: size, yaw: shot.yaw, pitch: shot.pitch
            ), let data = still.image.pngData() else {
                notes.append("\(shot.name): nothing drawn")
                continue
            }
            try? data.write(to: folder.appending(path: "\(shot.name).png"))
            notes.append("\(shot.name): \(still.isOwn ? "own model" : "sample head")")
        }
        try? Data(notes.joined(separator: "\n").utf8).write(to: folder.appending(path: "done.txt"))
    }

    /// The app's window as it is drawn right now. A sheet the system puts up over the app,
    /// such as its request for a rating, is not part of it.
    private static func screen() -> Data? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first else {
            return nil
        }
        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }.pngData()
    }
}
#endif
