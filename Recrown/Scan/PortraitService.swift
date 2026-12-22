import Foundation

/// Something that tidies a scan's photos into the pictures the 3D model is built from: the
/// person's head and shoulders on a plain background, like a passport photo, one picture
/// for each side the head is seen from. A model built from those is a head, not a head
/// with whatever else the camera happened to see.
nonisolated protocol PortraitService: Sendable {
    /// The tidied picture of one view of the head, as a JPEG, made from the photos. The
    /// photo that shows that view comes first; the others are there to go by.
    func portrait(of view: ScanAngle, from photos: [Data]) async throws -> Data
}

nonisolated enum PortraitServiceError: LocalizedError, Equatable {
    /// The service didn't accept the API key.
    case keyRefused
    /// The account behind the key has no credit left, or has reached a spending limit.
    case outOfCredit
    /// Too many requests at once.
    case busy
    /// The service turned the request or the photos down, in its own words.
    case refused(String)
    /// The service couldn't be reached, or failed on its side.
    case unreachable
    /// The service answered with something this app can't read.
    case unreadable

    var errorDescription: String? {
        switch self {
        case .keyRefused:
            "The picture service didn’t accept this app’s API key."
        case .outOfCredit:
            "The OpenAI account behind this app has no credit left."
        case .busy:
            "The picture service is busy. Try again in a minute."
        case .refused(let reason):
            reason.isEmpty ? "The picture service turned these photos down." : reason
        case .unreachable:
            "The picture service couldn’t be reached. Check your connection and try again."
        case .unreadable:
            "The picture service sent an answer Recrown couldn’t read."
        }
    }
}

/// OpenAI's image edits: photos of the scan go in as references and one picture of the
/// head comes back, from the front, from a side or from behind.
///
/// The picture is drawn by a model, not cut out of a photo. It is asked to leave the
/// person as they are, and it can still change details of a face or a hairline: nothing
/// measured should ever be read off it.
///
/// The key travels inside the app, where anyone with the app can read it and spend the
/// account's credit. That is acceptable for testing on your own phone and nowhere else, so
/// only debug builds use it: a release build goes through `ScanRelay`. The words below are
/// also in the server's `web/lib/relay/prompts.ts`; change them in both.
nonisolated struct OpenAIPortraitClient: PortraitService {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// The most reference pictures one request takes.
    static let maxImages = 16

    /// What the picture model is asked for, for each view of the head.
    static func prompt(for view: ScanAngle) -> String {
        switch view {
        case .front, .top: frontPrompt
        case .left, .right: sidePrompt
        case .back: backPrompt
        }
    }

    private static let frontPrompt = """
    These photos show one person's head: the first from the front, the others from the left \
    side, the right side and above. Make one photograph of this same person as a passport-style \
    portrait: head, neck and the top of the shoulders only, centered, facing the camera straight \
    on with the head level and the eyes on the camera, a neutral expression and the mouth closed. \
    Use a plain light grey background and soft, even light with no hard shadows on the face.

    Keep the person exactly as they are in the photos: the same face and facial features, skin, \
    age, hairline, hair color, hair length, hairstyle and hair density, including any thin or \
    bald areas. Do not retouch, beautify, smooth or slim anything, and do not add hair. Glasses, \
    earphones or jewellery the person is wearing stay as they are. Leave out hands, arms, the \
    body below the shoulders, anyone else in the photos and everything that was behind the person.
    """

    /// A side is drawn facing whichever way its photo faces. Which side of the head that
    /// makes it is read off the finished picture: see `PortraitFacing`.
    private static let sidePrompt = """
    These photos show one person's head. The first shows it from one side; the others show the \
    same person from the front and from above. Make one photograph of this same person in strict \
    profile from that side, with the camera level with the ears: the head upright and level, the \
    face pointing straight at the same edge of the picture as in the first photo, a neutral \
    expression and the mouth closed. Show the head, the neck and the top of the shoulders only, \
    centered, with the whole head and all of the hair inside the picture, framed like a passport \
    photo. Use a plain light grey background and soft, even light with no hard shadows.

    Keep the person exactly as they are in the photos: the same face, skin, age and ear, the \
    hairline at the temple, hair color, hair length, hairstyle and hair density, including any \
    thin or bald areas, as the first photo shows them on this side and the photo from above shows \
    them on top. Do not retouch, beautify, smooth or slim anything, do not add, thicken or tidy \
    hair, and do not mirror the person. Glasses, earphones or jewellery the person is wearing stay \
    as they are. Leave out hands, arms, the body below the shoulders, anyone else in the photos \
    and everything that was behind the person.
    """

    private static let backPrompt = """
    These photos show one person's head. The first shows it from behind, the second from above, \
    and the others from the sides. Make one photograph of this same person seen from directly \
    behind, with the camera level with the ears: the back of the head, the neck and the top of the \
    shoulders only, upright and centered, with no part of the face showing and the whole head and \
    all of the hair inside the picture, framed like a passport photo taken from behind. Use a \
    plain light grey background and soft, even light with no hard shadows.

    Keep the person exactly as they are in the photos: the same ears, skin and clothing, hair \
    color, hair length, hairstyle and hair density, including the swirl at the crown and any thin \
    or bald areas on the crown and the back of the head, as the first two photos show them. Do \
    not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, arms, \
    the body below the shoulders, anyone else in the photos and everything that was behind the \
    person.
    """

    var apiKey: String
    /// The model the docs name for fine detail, which a face needs.
    var model = "gpt-image-2.6-sunburst"
    var baseURL = URL(string: "https://api.openai.com/v1")!
    var transport: Transport = { try await URLSession.shared.data(for: $0) }

    func portrait(of view: ScanAngle, from photos: [Data]) async throws -> Data {
        let body = EditBody(
            model: model,
            prompt: Self.prompt(for: view),
            images: photos.prefix(Self.maxImages).map {
                EditBody.Image(imageUrl: "data:image/jpeg;base64," + $0.base64EncodedString())
            }
        )
        var request = URLRequest(url: baseURL.appending(path: "images/edits"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // A picture can take a couple of minutes to draw.
        request.timeoutInterval = 240
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw PortraitServiceError.unreachable
        }
        guard let http = response as? HTTPURLResponse else { throw PortraitServiceError.unreadable }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(for: http.statusCode, data)
        }
        return try Self.picture(from: data)
    }

    // MARK: - Request and answers

    private struct EditBody: Encodable {
        struct Image: Encodable {
            /// The picture itself, as a data URL.
            var imageUrl: String
        }

        var model: String
        var prompt: String
        var images: [Image]
        /// Upright, like the photos.
        var size = "1024x1536"
        var quality = "high"
        var outputFormat = "jpeg"
        var background = "opaque"
        var n = 1
    }

    private struct AnswerBody: Decodable {
        struct Picture: Decodable {
            var b64Json: String?
        }

        var data: [Picture]?
    }

    private struct ErrorBody: Decodable {
        struct Problem: Decodable {
            var message: String?
            var code: String?
        }

        var error: Problem?
    }

    static func picture(from data: Data) throws -> Data {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let body = try? decoder.decode(AnswerBody.self, from: data),
              let encoded = body.data?.first?.b64Json,
              let picture = Data(base64Encoded: encoded), !picture.isEmpty else {
            throw PortraitServiceError.unreadable
        }
        return picture
    }

    static func error(for statusCode: Int, _ data: Data) -> PortraitServiceError {
        let problem = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
        let code = problem?.code ?? ""
        switch statusCode {
        case 401:
            return .keyRefused
        case 429 where code == "credit_balance_exhausted" || code == "insufficient_quota"
            || code.hasSuffix("_limit_exceeded") && code != "rate_limit_exceeded":
            return .outOfCredit
        case 429:
            return .busy
        case 500...:
            return .unreachable
        default:
            return .refused(problem?.message ?? "")
        }
    }
}

nonisolated extension HeadModelConfiguration {
    /// The Info.plist entry the picture service's key is read from. It is filled in at
    /// build time from `OPENAI_API_KEY`, which `Config/Secrets.xcconfig` sets. Empty in a
    /// release build.
    static let portraitKeyName = "OpenAIAPIKey"

    /// The service that tidies the photos before a model is built from them, if this build
    /// has one. Without it the model service gets the front photo as it was taken.
    static func portraitService() -> (any PortraitService)? {
        #if DEBUG
        // The stand-in model service takes no photos, so there is nothing to tidy for it.
        if mockModel != nil {
            return nil
        }
        #endif
        #if DEBUG
        let key = (Bundle.main.object(forInfoDictionaryKey: portraitKeyName) as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            return OpenAIPortraitClient(apiKey: key)
        }
        #endif
        return ScanRelay.baseURL.map { RelayPortraitClient(baseURL: $0) }
    }
}
