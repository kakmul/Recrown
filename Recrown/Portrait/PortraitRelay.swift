import Foundation
import ImageIO
import StoreKit
import UIKit

/// Recrown's own server, which passes a scan's photos on to OpenAI. The API key stays there:
/// a key inside the app can be read by anyone who has the app. The server keeps none of the
/// pictures. Its code is in `web/app/api/portraits`.
///
/// Each request carries the App Store's signed record of this copy of the app, so the server
/// can tell the app from anyone else who finds its address.
nonisolated enum PortraitRelay {
    /// The Info.plist entry with the server's host name, set in `Config/Recrown.xcconfig`.
    static let hostKeyName = "ScanServiceHost"

    /// Nil when this build names no server; it then draws no portraits.
    static var baseURL: URL? {
        baseURL(host: Bundle.main.object(forInfoDictionaryKey: hostKeyName) as? String)
    }

    static func baseURL(host: String?) -> URL? {
        let host = (host ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return host.isEmpty ? nil : URL(string: "https://\(host)/api")
    }

    /// The App Store's signed record of this copy of the app. It says which app it is and when
    /// it was installed, and holds no name.
    static let appRecord: @Sendable () async throws -> String = {
        try await AppTransaction.shared.jwsRepresentation
    }

    /// Sends a request with that record in place of an API key.
    static func transport(
        record: @escaping @Sendable () async throws -> String = appRecord,
        send: @escaping OpenAIPortraitClient.Transport = { try await URLSession.shared.data(for: $0) }
    ) -> OpenAIPortraitClient.Transport {
        { request in
            var request = request
            request.setValue("Bearer \(try await record())", forHTTPHeaderField: "Authorization")
            return try await send(request)
        }
    }
}

/// OpenAI's drawings by way of the server. The app says which picture it wants and sends what
/// it is drawn from; the server holds the words the picture model is asked with.
nonisolated struct RelayPortraitClient: PortraitService {
    /// The photos of one request together, before they are written as text, which makes them a
    /// third larger. The server takes 4.5 MB in all.
    static let mostBytes = 3_200_000

    var baseURL: URL
    var transport: OpenAIPortraitClient.Transport = PortraitRelay.transport()

    func portrait(_ look: PortraitLook, from pictures: [Data]) async throws -> Data {
        var request = URLRequest(url: baseURL.appending(path: "portraits"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // A picture can take a couple of minutes to draw.
        request.timeoutInterval = 290
        // Only photos are made smaller: a portrait would lose its transparent background.
        let sent = look == .fuller ? pictures : Self.fitting(pictures)
        request.httpBody = try JSONEncoder().encode(
            Body(view: look.rawValue, photos: sent.map { $0.base64EncodedString() })
        )
        return try await OpenAIPortraitClient.answer(to: request, over: transport)
    }

    private struct Body: Encodable {
        var view: String
        var photos: [String]
    }

    /// The photos as they are when they fit in one request, and otherwise all made smaller by
    /// the same step, as few steps as it takes.
    static func fitting(_ photos: [Data], within most: Int = mostBytes) -> [Data] {
        var photos = photos
        for (pixels, quality) in [(2048, 0.75), (1536, 0.8), (1536, 0.65), (1024, 0.7), (1024, 0.4)] {
            guard photos.reduce(0, { $0 + $1.count }) > most else { break }
            photos = photos.map { smaller($0, pixels: pixels, quality: quality) }
        }
        return photos
    }

    private static func smaller(_ photo: Data, pixels: Int, quality: Double) -> Data {
        guard let source = CGImageSourceCreateWithData(photo as CFData, nil),
              let image = ShotProcessor.thumbnail(source, maxPixel: pixels),
              let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: quality),
              jpeg.count < photo.count else { return photo }
        return jpeg
    }
}

/// Which picture service this build uses.
nonisolated enum PortraitConfiguration {
    /// The Info.plist entry the picture service's key is read from. It is filled in at build
    /// time from `OPENAI_API_KEY`, which `Config/Secrets.xcconfig` sets. Always empty in a
    /// release build.
    static let keyName = "OpenAIAPIKey"

    static func service() -> (any PortraitService)? {
        #if DEBUG
        let key = (Bundle.main.object(forInfoDictionaryKey: keyName) as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            return OpenAIPortraitClient(apiKey: key)
        }
        #endif
        return PortraitRelay.baseURL.map { RelayPortraitClient(baseURL: $0) }
    }
}
