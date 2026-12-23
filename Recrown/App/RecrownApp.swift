import SwiftUI
import UserNotifications

@main
struct RecrownApp: App {
    @State private var store = DebugOptions.makeStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .task {
                    await store.start()
                }
        }
    }
}

/// What follows the onboarding, one screen at a time.
enum FollowUp {
    /// The scanner and then its summary, for a launch sent straight to it.
    case scan
    /// The summary of the baseline scan that was taken during the onboarding.
    case summary
    /// The page that asks for a rating and shows reviews. It comes once, before the offer.
    case rating
    /// The Recrown Plus offer.
    case offer

    /// What follows the scan's summary, or the onboarding when it ended without a scan.
    /// Someone who already subscribed (a reinstall, say) goes straight in. Anyone else
    /// gets the offer, and the first time, the rating page before it.
    static func afterSummary(isPlus: Bool, hasSeenRating: Bool) -> FollowUp? {
        if isPlus { return nil }
        return hasSeenRating ? .offer : .rating
    }
}

/// The screen someone who has been through the onboarding rests on, between follow-ups:
/// at launch, and whenever the offer is closed.
enum Landing: Equatable {
    /// It isn't known yet whether the person has subscribed. Nothing shows for that moment.
    case waiting
    /// The summary of their scan, whose button brings the offer up. The app itself is for
    /// subscribers.
    case summary
    /// The app. Also where someone without a scan lands, subscribed or not: there is no
    /// summary to show them, and Home has the scan to take.
    case home

    static func current(isPlus: Bool, hasCheckedPlus: Bool, hasScan: Bool) -> Landing {
        if isPlus { return .home }
        if !hasCheckedPlus { return .waiting }
        return hasScan ? .summary : .home
    }
}

/// Shows the onboarding until it has been completed, then the summary of the baseline scan
/// taken along the way and the Recrown Plus offer. Someone who hasn't subscribed stays
/// with the summary, at every launch and whenever the offer is closed; subscribing leads
/// into the app itself.
struct RootView: View {
    @AppStorage("recrown.hasOnboarded") private var hasOnboarded = false
    /// True once the rating page has been shown and left.
    @AppStorage("recrown.hasSeenRating") private var hasSeenRating = false
    @Environment(Store.self) private var store
    @State private var profile: UserProfile? = DebugOptions.startProfileOverride ?? ProfileStore.loadAddingCare()
    /// Where the person is after onboarding. It isn't remembered: quitting partway lands on
    /// Home, which offers the baseline scan again if it wasn't taken.
    @State private var followUp: FollowUp? = DebugOptions.startFollowUp
    /// The scan the onboarding ended with, for its summary.
    @State private var baseline: Scan?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if followUp == .scan {
                scan
                    .transition(.opacity)
            } else if followUp == .summary, let scan = summaryScan {
                summary(of: scan)
                    .transition(.opacity)
            } else if followUp == .rating {
                RatingView {
                    hasSeenRating = true
                    show(.offer)
                }
                .transition(.opacity)
            } else if followUp == .offer {
                PaywallView(profile: profile, entry: .afterOnboarding, scan: summaryScan) {
                    show(nil)
                }
                .transition(.opacity)
            } else if hasOnboarded || DebugOptions.screen != nil, let profile {
                switch landing {
                case .waiting:
                    Theme.bg.ignoresSafeArea()
                case .summary:
                    if let scan = summaryScan {
                        summary(of: scan)
                            .transition(.opacity)
                    }
                case .home:
                    home(for: profile)
                        .transition(.opacity)
                }
            } else {
                OnboardingFlowView(
                    startAt: DebugOptions.startStep,
                    profile: DebugOptions.startProfile
                ) { answered, scan in
                    // The answers on washing and styling decide which care items start
                    // out in the routine.
                    var finished = answered
                    finished.addCareOnce()
                    ProfileStore.save(finished)
                    profile = finished
                    baseline = scan
                    withAnimation(.easeInOut(duration: 0.45)) {
                        // The scan's summary comes first; the rating page and the offer
                        // follow it. Someone who put the scan off goes straight to those;
                        // Home has the scan.
                        followUp = scan != nil
                            ? .summary
                            : FollowUp.afterSummary(isPlus: store.isPlus, hasSeenRating: hasSeenRating)
                        hasOnboarded = true
                    }
                    CloudSync.shared.kick()
                }
                .transition(.opacity)
            }
        }
        // What changed while the app was away, or couldn't be sent then, goes when it is opened.
        // It does nothing for someone who hasn't agreed to a copy in the cloud.
        .task {
            CloudSync.shared.kick()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                CloudSync.shared.kick()
            }
        }
        .onChange(of: hasSeenRating) {
            CloudSync.shared.kick()
        }
        #if DEBUG
        .task {
            await DebugShots.takeIfAsked()
        }
        #endif
    }

    @ViewBuilder
    private var scan: some View {
        #if DEBUG
        if DebugOptions.screen == "summary", let sample = DebugOptions.sampleScan {
            ScanJourney(profile: profile, store: sample.store, showing: sample.scan) { _ in
                scanEnded()
            }
        } else {
            ScanJourney(profile: profile) { _ in
                scanEnded()
            }
        }
        #else
        ScanJourney(profile: profile) { _ in
            scanEnded()
        }
        #endif
    }

    /// The app itself, behind its tab bar.
    @ViewBuilder
    private func home(for profile: UserProfile) -> some View {
        #if DEBUG
        if let sample = DebugOptions.sampleLibrary {
            // Sample scans and a routine log that is never saved, for looking at the tabs.
            MainTabView(
                profile: profile,
                main: MainModel(store: sample.store, tab: DebugOptions.startTab),
                routine: RoutineStore(defaults: nil, log: sample.routine),
                onUpdateProfile: { self.profile = $0 },
                onStartOver: restartOnboarding
            )
        } else {
            MainTabView(
                profile: profile,
                main: MainModel(tab: DebugOptions.startTab),
                onUpdateProfile: updateProfile,
                onStartOver: restartOnboarding
            )
        }
        #else
        MainTabView(profile: profile, onUpdateProfile: updateProfile, onStartOver: restartOnboarding)
        #endif
    }

    private func updateProfile(_ changed: UserProfile) {
        ProfileStore.save(changed)
        profile = changed
        CloudSync.shared.kick()
    }

    /// The scan the summary is of: the one the onboarding ended with, or after a launch,
    /// the first one kept.
    private var summaryScan: Scan? {
        baseline ?? ScanStore.shared.baseline
    }

    /// Where the person rests when no follow-up is up. A launch sent straight to Home
    /// shows Home.
    private var landing: Landing {
        if DebugOptions.screen == "home" { return .home }
        return Landing.current(isPlus: store.isPlus, hasCheckedPlus: store.hasCheckedPlus, hasScan: summaryScan != nil)
    }

    private func summary(of scan: Scan) -> some View {
        ScanSummaryView(scan: scan, profile: profile, onRestartOnboarding: restartOnboarding) {
            scanEnded()
        }
    }

    /// The scan's summary was read, or the scan put off: the offer is next, with the rating
    /// page before it the first time.
    private func scanEnded() {
        show(FollowUp.afterSummary(isPlus: store.isPlus, hasSeenRating: hasSeenRating))
    }

    private func show(_ next: FollowUp?) {
        withAnimation(.easeInOut(duration: 0.45)) {
            followUp = next
        }
    }

    /// Clears everything the app keeps on this phone, and the copy of it in the cloud, and
    /// shows the onboarding again.
    private func restartOnboarding() {
        PortraitStudio.shared.reset()
        ScanStore.shared.clear()
        ProfileStore.clear()
        RoutineStore.clearSaved()
        CloudSync.shared.eraseEverything()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [ScanReminders.identifier])
        profile = nil
        baseline = nil
        hasSeenRating = false
        withAnimation(.easeInOut(duration: 0.45)) {
            followUp = nil
            hasOnboarded = false
        }
    }
}

/// Launch arguments for development, ignored in release builds:
/// - `-debugStep zones` opens the onboarding at that step with a sample profile. Where the
///   onboarding has already been completed, add `-recrown.hasOnboarded NO`: it shows the
///   onboarding for that launch and leaves what is saved alone.
/// - `-debugScreen paywall` (or `home`, `scan`, `summary`, `rating`) opens that screen with the saved
///   profile, or a sample one before the onboarding has been through. `summary` shows a
///   drawn sample scan kept in a temporary folder.
/// - `-debugTab progress` (or `home`, `routine`, `profile`) opens the app on that tab.
/// - `-debugScans 3` shows the app with that many drawn sample scans, a month apart, kept
///   in a temporary folder, and a sample routine log that is never saved. The person's
///   own scans and log are left alone.
/// - A debug build has Recrown Plus already active, so no paywall comes up while trying
///   the app. `-mockStore ready` (or `noTrial`, `loading`, `unavailable`) brings the
///   paywall back with stand-in plans, without a StoreKit configuration, and
///   `-mockStore real` talks to the App Store as a release build does.
/// - `-mockPortraits ready` (or `slow`, `fail`) replaces the AI picture service with a
///   stand-in that sends nothing and hands back the example head. With
///   `-mockPortraitAgreed YES` it draws from a scan that is already there.
/// - `-debugShots YES` writes a picture of the screen to `Library/Caches/shots`, for looking
///   at a page without the phone's screen.
enum DebugOptions {
    static var startStep: OnboardingStep {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "debugStep"),
           let step = OnboardingStep.named(name) {
            return step
        }
        #endif
        return .welcome
    }

    static var startProfile: UserProfile {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "debugStep") != nil {
            return .sample
        }
        #endif
        return UserProfile()
    }

    /// "paywall", "home", "scan", "summary" or "rating" when a screen was asked for directly.
    static var screen: String? {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "debugScreen"),
           ["paywall", "home", "scan", "summary", "rating"].contains(name) {
            return name
        }
        #endif
        return nil
    }

    /// The follow-up to open on, when one was asked for directly.
    static var startFollowUp: FollowUp? {
        switch screen {
        case "paywall": .offer
        case "rating": .rating
        case "scan", "summary": .scan
        default: nil
        }
    }

    #if DEBUG
    /// The sample scan behind `-debugScreen summary`, made once.
    static let sampleScan = ScanSamples.storedScan()

    /// The sample scans and routine log behind `-debugScans`, made once.
    static let sampleLibrary: (store: ScanStore, routine: RoutineLog)? = {
        let count = UserDefaults.standard.integer(forKey: "debugScans")
        guard count > 0, let store = ScanSamples.storedLibrary(count: min(count, 6)) else { return nil }
        return (store, ScanSamples.routineLog())
    }()
    #endif

    /// The tab to open the app on.
    static var startTab: MainTab {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "debugTab"), let tab = MainTab(rawValue: name) {
            return tab
        }
        #endif
        return .home
    }

    /// The profile for a screen that was asked for directly: the person's own when the
    /// onboarding has been through, so the screen says their name, and the sample otherwise.
    static var startProfileOverride: UserProfile? {
        #if DEBUG
        if screen != nil {
            return ProfileStore.load() ?? .sample
        }
        #endif
        return nil
    }

    static func makeStore() -> Store {
        #if DEBUG
        let name = UserDefaults.standard.string(forKey: "mockStore")
        if name == "real" {
            return Store()
        }
        return Store(mock: name.flatMap(Store.MockBehavior.init(rawValue:)) ?? .plus)
        #else
        return Store()
        #endif
    }
}
