import Foundation

/// Where the pictures of a scan are kept in the cloud. `WorkerPhotos` is the real one; the tests
/// use a stand-in. Everything it throws is a `CloudFailure`.
nonisolated protocol CloudPhotos: Sendable {
    /// Saves one picture of a scan under the name it has on the phone.
    func save(_ picture: Data, as name: String, scan: UUID, token: String) async throws
    /// Removes every picture of a scan. Fine when there is none.
    func removeScan(_ scan: UUID, token: String) async throws
    /// Removes every picture this person has.
    func removeEverything(token: String) async throws
}

/// The pictures live in a private Cloudflare R2 bucket, behind a small Worker
/// (`cloudflare/photo-worker`) that takes the person's sign-in token and only ever reaches their
/// own folder. No key to the bucket is in the app.
nonisolated struct WorkerPhotos: CloudPhotos {
    /// Sends a request, with the body it uploads if it has one.
    typealias Transport = @Sendable (URLRequest, Data?) async throws -> (Data, URLResponse)

    var baseURL: URL
    var transport: Transport = { request, body in
        if let body {
            return try await URLSession.shared.upload(for: request, from: body)
        }
        return try await URLSession.shared.data(for: request)
    }

    func save(_ picture: Data, as name: String, scan: UUID, token: String) async throws {
        var request = request("PUT", scan: scan, file: name, token: token)
        request.setValue(name.hasSuffix(".webp") ? "image/webp" : "image/jpeg", forHTTPHeaderField: "Content-Type")
        try await send(request, body: picture)
    }

    func removeScan(_ scan: UUID, token: String) async throws {
        try await send(request("DELETE", scan: scan, file: nil, token: token))
    }

    func removeEverything(token: String) async throws {
        try await send(request("DELETE", scan: nil, file: nil, token: token))
    }

    private func request(_ method: String, scan: UUID?, file: String?, token: String) -> URLRequest {
        var url = baseURL.appending(path: "scans")
        if let scan {
            url.append(path: CloudRows.id(scan))
        }
        if let file {
            url.append(path: file)
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 120
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func send(_ request: URLRequest, body: Data? = nil) async throws {
        let response: URLResponse
        do {
            (_, response) = try await transport(request, body)
        } catch {
            // No connection, a timeout, or a request that was cut off.
            throw CloudFailure.unreachable
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300:
            return
        case 400, 413:
            // Not a picture it takes, or too large a one.
            throw CloudFailure.refused(status)
        case 401, 403:
            throw CloudFailure.signedOut
        default:
            // Trouble on its side, or the day's limit, which is a 429: what is left goes later.
            throw CloudFailure.unreachable
        }
    }
}
