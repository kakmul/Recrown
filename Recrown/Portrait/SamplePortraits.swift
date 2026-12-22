#if DEBUG
import UIKit

/// A stand-in for the picture service, for looking at the pages without sending a photo or
/// paying for a drawing. It hands back the example head, laid out the way a portrait is asked
/// for. `-mockPortraits ready` draws at once, `slow` takes a minute, `fail` refuses.
nonisolated struct SamplePortraits: PortraitService {
    nonisolated enum Behavior: String {
        case ready, slow, fail
    }

    var behavior: Behavior

    /// The stand-in, when a launch argument asks for it.
    static var asked: SamplePortraits? {
        UserDefaults.standard.string(forKey: "mockPortraits")
            .flatMap(Behavior.init)
            .map { SamplePortraits(behavior: $0) }
    }

    func portrait(_ look: PortraitLook, from pictures: [Data]) async throws -> Data {
        try await Task.sleep(for: behavior == .slow ? .seconds(60) : .milliseconds(300))
        if behavior == .fail { throw PortraitServiceError.unreachable }
        return await Self.picture(look)
    }

    /// The example head on a clear picture of the size the service draws.
    @MainActor
    static func picture(_ look: PortraitLook) -> Data {
        let size = CGSize(width: 1024, height: 1536)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
            // The example's head is 0.785 / 1.75 of its picture's height; here it is made half
            // as tall as the portrait, with its shoulders running off the edges.
            let height = size.height * 0.5 / (0.785 / 1.75)
            let width = height * 1.6 / 1.75
            UIImage(named: look == .fuller ? "ExampleHeadFuller" : "ExampleHead")?.draw(in: CGRect(
                x: (size.width - width) / 2,
                y: size.height * 0.08 - height * (1 - 0.785) / 2 / 1.75,
                width: width,
                height: height
            ))
        }
    }
}
#endif
