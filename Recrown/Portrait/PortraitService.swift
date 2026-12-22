import Foundation

/// The pictures drawn from a person's first scan. All show the person cut out, with nothing
/// behind them, so they stand on the dark stage by themselves. The names are also what the
/// server knows them by.
nonisolated enum PortraitLook: String, CaseIterable, Sendable {
    /// The person as the photos show them, sharp and evenly lit.
    case clear
    /// The clear portrait again with fuller hair. It is an illustration: nothing the app
    /// knows says how anyone's hair will turn out, so it is never called a prediction.
    case fuller
    /// The scan's other views, sharp and evenly lit, for the row of small pictures. The front
    /// one there is the clear portrait.
    case clearLeft, clearRight, clearTop, clearBack

    /// The drawing of one view of a scan. Nil for the front, which is the clear portrait.
    static func view(_ angle: ScanAngle) -> PortraitLook? {
        switch angle {
        case .front: nil
        case .left: .clearLeft
        case .right: .clearRight
        case .top: .clearTop
        case .back: .clearBack
        }
    }

    /// The photos a picture is drawn from: the first leads, and the others are there to go by.
    /// Empty for the fuller portrait, which is drawn from the clear one.
    var references: [ScanAngle] {
        switch self {
        case .clear: [.front, .left, .right, .top]
        case .fuller: []
        case .clearLeft: [.left, .front, .top]
        case .clearRight: [.right, .front, .top]
        case .clearTop: [.top, .front, .left]
        case .clearBack: [.back, .top, .left, .right]
        }
    }

    /// True for the two large portraits. The other views are only ever shown small.
    var isLarge: Bool {
        self == .clear || self == .fuller
    }
}

/// Something that draws portraits from a scan's photos.
nonisolated protocol PortraitService: Sendable {
    /// One picture with a transparent background, as a WebP. It is drawn from the photos in
    /// `PortraitLook.references`, in that order; the fuller one from the clear portrait.
    func portrait(_ look: PortraitLook, from pictures: [Data]) async throws -> Data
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
    /// The service answered with something this app can't use.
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
            "The picture service sent a picture Recrown couldn’t use."
        }
    }
}

/// OpenAI's image edits: pictures go in as references and one picture comes back.
///
/// The picture is drawn by a model, not cut out of a photo. It is asked to leave the person
/// as they are, and it can still change details of a face or a hairline: nothing measured
/// should ever be read off it, and scans are only ever compared by their photos.
///
/// The key travels inside the app, where anyone with the app can read it and spend the
/// account's credit. That is acceptable for testing and nowhere else, so only debug builds
/// use it: a release build goes through `PortraitRelay`. The words below are also in the
/// server's `web/lib/relay/prompts.ts`; change them in both.
nonisolated struct OpenAIPortraitClient: PortraitService {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    static func prompt(for look: PortraitLook) -> String {
        switch look {
        case .clear: clearPrompt
        case .fuller: fullerPrompt
        case .clearLeft, .clearRight: sidePrompt
        case .clearTop: topPrompt
        case .clearBack: backPrompt
        }
    }

    private static let clearPrompt = """
    These photos show one person's head: the first from the front, the others from the left \
    side, the right side and above. Make one sharp, clear studio photograph of this same person \
    from the front: facing the camera straight on with the head level and the eyes on the camera, \
    a neutral expression and the mouth closed, in soft, even light with no hard shadows on the \
    face. Cut the person out: the background is fully transparent, with nothing behind them, no \
    backdrop, no shadow and no outline, and with clean edges around the hair.

    Frame it upright with the head centered and about half as tall as the picture, a little empty \
    space above the hair, and the neck, shoulders and upper chest below, running off the bottom \
    edge. The whole head, all of the hair and both ears are inside the picture.

    Keep the person exactly as they are in the photos: the same face and facial features, skin, \
    age, hairline, hair color, hair length, hairstyle and hair density, including any thin or \
    bald areas, and the same clothing. Do not retouch, beautify, smooth or slim anything, and do \
    not add hair. Glasses, earphones or jewellery the person is wearing stay as they are. Leave \
    out hands, anyone else in the photos and everything that was behind the person.
    """

    private static let fullerPrompt = """
    This picture shows one person, cut out on a transparent background. Make the same picture \
    again with one change: the person's hair is fuller. Where the hair is thin or has receded, at \
    the hairline, the temples and on top, fill it in with the person's own hair, in the same \
    color, texture, length and style, so that it looks natural and believable for them. Do not \
    give them a different haircut.

    Keep everything else exactly as it is: the same face and facial features, expression, skin, \
    age, facial hair, clothing and light, and the same size and place of the head in the picture. \
    Do not retouch, beautify, smooth or slim anything. The background stays fully transparent, \
    with nothing behind the person and clean edges around the hair.
    """

    private static let sidePrompt = """
    Make a new studio photograph of the person in these photos: an exact side profile, like the \
    side view in a set of medical reference pictures. The first photo shows the side to \
    photograph; the others show the same person from the front and from above. Use the photos \
    only for who the person is and what their hair looks like. Do not copy the pose, the tilt of \
    the head or the camera angle of any of them.

    The pose: head and body are both turned exactly 90 degrees away from the camera, facing the \
    same edge of the picture as the face in the first photo. Only one eye, one eyebrow and one \
    ear can be seen, nothing of the far side of the face shows, and the forehead, the nose, the \
    lips and the chin form one clean outline against the background. The camera is level with \
    the eyes and does not look up or down. The head is upright, neither raised nor lowered nor \
    leaning, the eye looks straight ahead, the expression is neutral and the mouth is closed. \
    The shoulders are seen from the side as well. The light is soft and even, with no hard \
    shadows.

    Cut the person out: the background is fully transparent, with nothing behind them, no \
    backdrop, no shadow and no outline, and with clean edges around the hair. Frame it upright \
    with the head centered and about three fifths as tall as the picture, the whole head and all \
    of the hair inside it, a little empty space above the hair, and the neck and shoulders \
    below, running off the bottom edge.

    Keep the person themselves exactly as they are in the photos: the same face, skin, age and \
    ear, the hairline at the temple, hair color, hair length, hairstyle and hair density, \
    including any thin or bald areas, and the same clothing. Do not retouch, beautify, smooth or \
    slim anything, do not add, thicken or tidy hair, and do not mirror the person. Glasses, \
    earphones or jewellery the person is wearing stay as they are. Leave out hands, anyone else \
    in the photos and everything that was behind the person.
    """

    private static let topPrompt = """
    Make a new studio photograph of the top of the head of the person in these photos, the way a \
    camera hanging straight above them sees it. The first photo shows the top of the head, often \
    at a slant; the others show the same person from the front and from one side. Use the photos \
    only for what the hair and the scalp look like. Do not copy the pose, the tilt of the head \
    or the camera angle of any of them.

    The pose: the head is upright and the camera looks straight down on the middle of it, so the \
    head is one even, slightly oval shape in the middle of the picture, the same on the left and \
    the right. The back of the head points to the top edge of the picture and the front hairline \
    to the bottom edge, and everything from the crown to the front hairline can be seen at once. \
    Show the head and its hair only: no face, no neck, no shoulders and no clothing. The light \
    is soft and even, with no hard shadows, and the single hairs and the scalp are in focus.

    Cut the head out: the background is fully transparent, with nothing behind or around it, no \
    backdrop, no shadow and no outline, and with clean edges around the hair. The head is \
    centered and about four fifths as wide as the picture, with all of the hair inside it.

    Keep the hair itself exactly as it is in the photos: the same color, length, style, parting, \
    swirl at the crown and density, including every thin or bald area and the scalp that shows \
    through, in the same places on the head. Do not retouch or smooth anything, and do not add, \
    thicken or tidy hair. Leave out hands, arms, anyone else in the photos and everything that \
    was behind the person.
    """

    private static let backPrompt = """
    These photos show one person's head. The first shows it from behind, the second from above, \
    and the others from the sides. Make one sharp, clear studio photograph of this same person \
    seen from directly behind, with the camera level with the ears: the head upright and level, \
    with no part of the face showing, in soft, even light with no hard shadows. Cut the person \
    out: the background is fully transparent, with nothing behind them, no backdrop, no shadow \
    and no outline, and with clean edges around the hair.

    Frame it upright with the head centered and about three fifths as tall as the picture, the \
    whole head and all of the hair inside it, a little empty space above the hair, and the neck \
    and shoulders below, running off the bottom edge.

    Keep the person exactly as they are in the photos: the same ears, skin and clothing, hair \
    color, hair length, hairstyle and hair density, including the swirl at the crown and any \
    thin or bald areas on the crown and the back of the head, as the first two photos show them. \
    Do not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, \
    arms, anyone else in the photos and everything that was behind the person.
    """

    var apiKey: String
    /// The model the docs name for fine detail, which a face needs. It also draws
    /// transparent backgrounds, which not every model does.
    var model = "gpt-image-2.6-sunburst"
    var baseURL = URL(string: "https://api.openai.com/v1")!
    var transport: Transport = { try await URLSession.shared.data(for: $0) }

    func portrait(_ look: PortraitLook, from pictures: [Data]) async throws -> Data {
        let body = EditBody(
            model: model,
            prompt: Self.prompt(for: look),
            images: pictures.map {
                EditBody.Image(imageUrl: "data:\(Self.mediaType(of: $0));base64,\($0.base64EncodedString())")
            },
            // The small ones cost a fraction this way, and nobody sees them large.
            quality: look.isLarge ? "high" : "medium"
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
        return try await Self.answer(to: request, over: transport)
    }

    /// Sends a request and reads the picture out of the answer. The server answers the way
    /// OpenAI does, so both clients read it here.
    static func answer(to request: URLRequest, over transport: Transport) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw PortraitServiceError.unreachable
        }
        guard let http = response as? HTTPURLResponse else { throw PortraitServiceError.unreadable }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(for: http.statusCode, data)
        }
        return try picture(from: data)
    }

    /// The scan's photos are JPEGs; a portrait that goes back in is a WebP.
    static func mediaType(of picture: Data) -> String {
        picture.starts(with: Data("RIFF".utf8)) ? "image/webp" : "image/jpeg"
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
        var quality: String
        /// WebP and PNG are the formats with a transparent background; a WebP is far smaller.
        var outputFormat = "webp"
        var outputCompression = 95
        var background = "transparent"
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
