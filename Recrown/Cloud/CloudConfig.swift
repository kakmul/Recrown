import Foundation

/// Where the copy of a person's data is kept: the Supabase project with the rows, and the
/// Cloudflare Worker in front of the bucket with the pictures. The three values are set in
/// `Config/Recrown.xcconfig`. A build that leaves one of them empty keeps everything on the
/// phone and says so.
///
/// The key is the project's publishable one, which is meant to ship inside apps: what it can
/// reach is decided by row level security, which keeps each person's rows their own
/// (`supabase/migrations`). The bucket has no key in the app at all: the Worker takes the
/// person's sign-in token and only ever reaches their own folder (`cloudflare/photo-worker`).
nonisolated struct CloudConfig: Equatable, Sendable {
    /// The Supabase project.
    var database: URL
    var key: String
    /// The Worker in front of the pictures.
    var photos: URL

    /// The Info.plist entries the values are read from.
    static let databaseHostName = "CloudDatabaseHost"
    static let keyName = "CloudDatabaseKey"
    static let photoHostName = "CloudPhotoHost"

    /// What this build was given. Nil when it names no cloud.
    static var current: CloudConfig? {
        make { Bundle.main.object(forInfoDictionaryKey: $0) as? String }
    }

    static func make(_ value: (String) -> String?) -> CloudConfig? {
        func text(_ name: String) -> String {
            (value(name) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let key = text(keyName)
        guard !key.isEmpty,
              let database = url(host: text(databaseHostName)),
              let photos = url(host: text(photoHostName)) else { return nil }
        return CloudConfig(database: database, key: key, photos: photos)
    }

    private static func url(host: String) -> URL? {
        guard !host.isEmpty, !host.contains("/"), let url = URL(string: "https://\(host)"), url.host != nil else {
            return nil
        }
        return url
    }
}
