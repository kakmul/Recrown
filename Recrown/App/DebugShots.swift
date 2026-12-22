#if DEBUG
import SwiftUI

/// `-debugShots YES` writes a picture of the screen to `Library/Caches/shots/screen.png`,
/// which can be copied off the phone and looked at there: the only way to see a page when
/// the phone's screen is out of sight.
enum DebugShots {
    static func takeIfAsked() async {
        guard UserDefaults.standard.bool(forKey: "debugShots") else { return }
        let folder = URL.cachesDirectory.appending(path: "shots")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        // Once the screen's opening animation has run.
        try? await Task.sleep(for: .seconds(3.5))
        try? screen()?.write(to: folder.appending(path: "screen.png"))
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
