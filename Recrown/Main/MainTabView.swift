import Observation
import SwiftUI

/// The tabs of the app.
enum MainTab: String, CaseIterable, Hashable {
    case home, progress, routine, profile

    var title: String {
        switch self {
        case .home: "Home"
        case .progress: "Progress"
        case .routine: "Routine"
        case .profile: "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .progress: "chart.line.uptrend.xyaxis"
        case .routine: "checklist"
        case .profile: "person.crop.circle"
        }
    }
}

/// What the tabs share: which one is showing, the scans on this phone and whether the
/// scanner or the offer is up.
@Observable
final class MainModel {
    var tab: MainTab
    var isScanning = false
    var showsPaywall = false
    /// Whether the streak sheet is up.
    var showsStreak = false
    /// Every scan on this phone, oldest first.
    private(set) var scans: [Scan]

    @ObservationIgnored let store: ScanStore

    init(store: ScanStore = .shared, tab: MainTab = .home) {
        self.store = store
        self.tab = tab
        scans = store.all()
    }

    /// The first scan, which every later one is compared against.
    var baseline: Scan? { scans.first }
    var latest: Scan? { scans.last }

    /// Reads the scans from the phone again, after one was taken or removed.
    func reload() {
        scans = store.all()
    }

    func delete(_ scan: Scan) {
        store.delete(scan)
        // Its copy in the cloud goes with it.
        CloudSync.shared.scanRemoved(scan, from: store)
        reload()
    }

    /// Ticks a treatment off, or takes the tick away again. When that makes the streak
    /// longer, the streak sheet comes up, a moment later so the tick is seen first.
    func toggle(_ treatment: Treatment, on day: Date, in routine: RoutineStore, daily: [Treatment]) {
        let before = routine.log.streak(daily: daily)
        routine.toggle(treatment, on: day)
        guard routine.log.streak(daily: daily) > before else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            showsStreak = true
        }
    }

    /// "Baseline" for the first scan, "Scan 3" for the third.
    func title(of scan: Scan) -> String {
        guard let index = scans.firstIndex(where: { $0.id == scan.id }) else { return "Scan" }
        return index == 0 ? "Baseline" : "Scan \(index + 1)"
    }

    /// Whether the person may take a scan now. The baseline is open to everyone; the scans
    /// after it come with Recrown Plus.
    static func mayScan(isPlus: Bool, scanCount: Int) -> Bool {
        isPlus || scanCount == 0
    }

    /// Whether the next scan has to wait. Scans are a rhythm's length apart so that they
    /// can be compared: once there is one, the scanner stays shut until the next is due.
    static func mustWait(lastScan: Date?, cadence: ScanCadence?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let lastScan else { return false }
        return !ScanSchedule(cadence: cadence ?? .monthly, lastScan: lastScan, calendar: calendar).isDue(now)
    }

    /// True while the next scan isn't due yet.
    func mustWait(cadence: ScanCadence?, now: Date = .now) -> Bool {
        Self.mustWait(lastScan: latest?.date, cadence: cadence, now: now)
    }

    /// Opens the scanner, or the offer when the scan asked for comes with Recrown Plus.
    /// Does nothing while the next scan isn't due yet.
    func startScan(isPlus: Bool, cadence: ScanCadence?, now: Date = .now) {
        guard !mustWait(cadence: cadence, now: now) else { return }
        if Self.mayScan(isPlus: isPlus, scanCount: scans.count) {
            isScanning = true
        } else {
            showsPaywall = true
        }
    }
}

/// The app itself, once the onboarding and the offer are behind: Home, Progress, Routine
/// and Profile behind a tab bar.
struct MainTabView: View {
    let profile: UserProfile
    /// Called with the profile whenever the person changes something about their plan.
    var onUpdateProfile: (UserProfile) -> Void
    /// Clears everything on this phone and starts over.
    var onStartOver: () -> Void

    @Environment(Store.self) private var store
    @State private var main: MainModel
    @State private var routine: RoutineStore

    init(
        profile: UserProfile,
        main: MainModel = MainModel(),
        routine: RoutineStore = RoutineStore(),
        onUpdateProfile: @escaping (UserProfile) -> Void,
        onStartOver: @escaping () -> Void
    ) {
        self.profile = profile
        self.onUpdateProfile = onUpdateProfile
        self.onStartOver = onStartOver
        _main = State(initialValue: main)
        _routine = State(initialValue: routine)
    }

    var body: some View {
        @Bindable var main = main
        TabView(selection: $main.tab) {
            HomeView(profile: profile)
                .tabItem { Label(MainTab.home.title, systemImage: MainTab.home.symbol) }
                .tag(MainTab.home)
            ScansView(profile: profile)
                .tabItem { Label(MainTab.progress.title, systemImage: MainTab.progress.symbol) }
                .tag(MainTab.progress)
            RoutineView(profile: profile, onUpdateProfile: onUpdateProfile)
                .tabItem { Label(MainTab.routine.title, systemImage: MainTab.routine.symbol) }
                .tag(MainTab.routine)
            ProfileView(profile: profile, onUpdateProfile: onUpdateProfile, onStartOver: onStartOver)
                .tabItem { Label(MainTab.profile.title, systemImage: MainTab.profile.symbol) }
                .tag(MainTab.profile)
        }
        .tint(Theme.brand)
        // The tabs show the first scan the way it was drawn.
        .bringsPortraits(of: main.baseline, in: main.store)
        .environment(main)
        .environment(routine)
        .fullScreenCover(isPresented: $main.isScanning) {
            ScanJourney(profile: profile, store: main.store, doneTitle: "Done") { _ in
                WindowAppearance.setDark(false)
                main.reload()
                main.isScanning = false
            }
        }
        .fullScreenCover(isPresented: $main.showsPaywall) {
            PaywallView(profile: profile, entry: .upgrade, scan: main.baseline, scans: main.store) {
                main.showsPaywall = false
            }
        }
        .sheet(isPresented: $main.showsStreak) {
            StreakSheet(log: routine.log, daily: profile.dailyTreatments)
        }
        .task(id: ReminderInputs(enabled: profile.remindersEnabled, cadence: profile.cadence, lastScan: main.latest?.date)) {
            await ScanReminders.sync(
                enabled: profile.remindersEnabled,
                cadence: profile.cadence ?? .monthly,
                lastScan: main.latest?.date
            )
        }
    }

    /// What the reminder depends on: it is set again when any of it changes.
    private struct ReminderInputs: Equatable {
        var enabled: Bool
        var cadence: ScanCadence?
        var lastScan: Date?
    }
}
