import Foundation
import Supabase

/// What went wrong with the cloud, as far as keeping the copy up to date cares.
nonisolated enum CloudFailure: Error, Equatable {
    /// No connection, or the service is having trouble: the same thing is tried again later.
    case unreachable
    /// The service turned this one thing down, and would again. With its status, where it has one.
    case refused(Int)
    /// A service wouldn't take the sign-in. Whether it is really gone, `renew` tells.
    case signedOut
}

/// What keeping the copy needs from the database. `SupabaseBackend` is the real one; the tests
/// use a stand-in. Everything it throws is a `CloudFailure`.
nonisolated protocol CloudBackend: Sendable {
    /// Who this phone is signed in as, if anyone. Never signs in.
    func person() async throws -> UUID?
    /// The same, signing in first when the phone isn't yet. There is no name or password: the
    /// phone is given an identifier of its own, which it keeps in the Keychain.
    func signIn() async throws -> UUID
    /// The sign-in token, which the picture service asks for.
    func token() async throws -> String
    /// Asks the service whether the sign-in still stands, and renews it. Throws `signedOut`
    /// when it doesn't.
    func renew() async throws
    /// Writes rows, each over the one that was there.
    func write(_ rows: [CloudRow], to table: CloudTable) async throws
    /// Removes a scan's row and, with it, the rows of its photos and portraits.
    func removeScan(_ id: UUID) async throws
    func removeRoutineDays(_ days: [String]) async throws
    /// Removes the person and every row of theirs.
    func removeEverything() async throws
    /// Forgets the sign-in on this phone.
    func signOut() async
}

nonisolated struct SupabaseBackend: CloudBackend {
    private let made: Made

    /// `storage` and `session` are the Keychain and the network, unless a test brings its own.
    init(config: CloudConfig, storage: (any AuthLocalStorage)? = nil, session: URLSession = .shared) {
        made = Made {
            SupabaseClient(
                supabaseURL: config.database,
                supabaseKey: config.key,
                options: SupabaseClientOptions(
                    auth: .init(
                        storage: storage ?? AuthClient.Configuration.defaultLocalStorage,
                        // The SDK would otherwise renew the sign-in whenever the app comes to
                        // the front. It is renewed only when something is sent.
                        autoRefreshToken: false,
                        // Starts from the sign-in kept in the Keychain, even before it has been renewed.
                        emitLocalSessionAsInitialSession: true
                    ),
                    global: .init(session: session)
                )
            )
        }
    }

    /// The SDK's client, made the first time something is asked of the service and not before.
    /// A client that exists renews a sign-in it finds in the Keychain that has run out, by
    /// itself: also one left by an earlier install, before the person has agreed to anything.
    /// `CloudSync` asks for nothing until they have.
    private var client: SupabaseClient {
        made.client
    }

    private nonisolated final class Made: @unchecked Sendable {
        private let lock = NSLock()
        private let make: @Sendable () -> SupabaseClient
        private var kept: SupabaseClient?

        init(_ make: @escaping @Sendable () -> SupabaseClient) {
            self.make = make
        }

        var client: SupabaseClient {
            lock.lock()
            defer { lock.unlock() }
            if let kept { return kept }
            let client = make()
            kept = client
            return client
        }
    }

    func person() async throws -> UUID? {
        guard client.auth.currentSession != nil else { return nil }
        do {
            return try await session().user.id
        } catch CloudFailure.signedOut {
            // What is left of it on the phone is of no use any more.
            await signOut()
            return nil
        }
    }

    func signIn() async throws -> UUID {
        if let person = try await person() { return person }
        do {
            return try await client.auth.signInAnonymously().user.id
        } catch {
            throw Self.failure(error, signingIn: true)
        }
    }

    func token() async throws -> String {
        try await session().accessToken
    }

    func renew() async throws {
        do {
            try await client.auth.refreshSession()
        } catch {
            throw Self.failure(error)
        }
    }

    func write(_ rows: [CloudRow], to table: CloudTable) async throws {
        guard !rows.isEmpty else { return }
        try await holdsSignIn()
        do {
            try await client.from(table.rawValue)
                .upsert(rows, onConflict: table.key, returning: .minimal)
                .execute()
        } catch {
            throw Self.failure(error)
        }
    }

    func removeScan(_ id: UUID) async throws {
        try await holdsSignIn()
        do {
            // Row level security keeps this to the person's own scan of that id.
            try await client.from(CloudTable.scans.rawValue)
                .delete(returning: .minimal)
                .eq("id", value: CloudRows.id(id))
                .execute()
        } catch {
            throw Self.failure(error)
        }
    }

    func removeRoutineDays(_ days: [String]) async throws {
        guard !days.isEmpty else { return }
        try await holdsSignIn()
        do {
            // Row level security keeps this to the person's own days.
            try await client.from(CloudTable.routineDays.rawValue)
                .delete(returning: .minimal)
                .in("day", values: days)
                .execute()
        } catch {
            throw Self.failure(error)
        }
    }

    func removeEverything() async throws {
        try await holdsSignIn()
        do {
            try await client.rpc("delete_my_account").execute()
        } catch {
            throw Self.failure(error)
        }
    }

    func signOut() async {
        try? await client.auth.signOut(scope: .local)
    }

    /// Renews the sign-in first when it has run out, and stops there when that fails. The SDK
    /// would send the request anyway, without the person's token: the database then turns it
    /// down as nobody's, which reads like a row it won't take.
    private func holdsSignIn() async throws {
        _ = try await session()
    }

    /// The sign-in, renewed when it has run out.
    private func session() async throws -> Session {
        do {
            return try await client.auth.session
        } catch {
            throw Self.failure(error)
        }
    }

    /// Says what an error from the service means for the copy. While signing in there is no
    /// sign-in to lose, so being turned down then is only that. A sign-in counts as gone only
    /// when the service says so in as many words: the copy stops for good then.
    static func failure(_ error: any Error, signingIn: Bool = false) -> CloudFailure {
        switch error {
        case let failure as CloudFailure:
            return failure
        case let error as AuthError:
            switch error {
            case .sessionMissing:
                // Also what the SDK makes of a session or a refresh token the service no longer has.
                return .signedOut
            case .api(_, let code, _, let response):
                if code == .userNotFound || code == .userBanned { return .signedOut }
                if isPassing(response.statusCode) { return .unreachable }
                // Anything else, such as a key the project no longer takes, says nothing about
                // the person's sign-in.
                return signingIn ? .refused(response.statusCode) : .unreachable
            default:
                return signingIn ? .refused(0) : .unreachable
            }
        case let error as PostgrestError:
            // PGRST3xx: the database wouldn't take the sign-in token.
            if error.code?.hasPrefix("PGRST3") == true { return .signedOut }
            return isAboutTheRow(error) ? .refused(0) : .unreachable
        case is HTTPError:
            // An answer that isn't the database's own, as from a gateway in front of it. It
            // says nothing about the row.
            return .unreachable
        default:
            // No connection, a timeout, or a request that was cut off.
            return .unreachable
        }
    }

    /// Too many requests, a timeout or trouble on the server: none of them is about the request.
    private static func isPassing(_ status: Int) -> Bool {
        status == 408 || status == 429 || status >= 500
    }

    /// Whether the database turned the row itself down, and would again: a value it doesn't take
    /// (class 22), a rule the row breaks (class 23), or a row that isn't this person's to write
    /// (42501). Everything else is trouble that passes: a database that can't be reached, is out
    /// of room or read-only for a while, or a gateway in front of it that answers in its place
    /// with no code at all.
    private static func isAboutTheRow(_ error: PostgrestError) -> Bool {
        guard let code = error.code else { return false }
        return code.hasPrefix("22") || code.hasPrefix("23") || code == "42501"
    }
}
