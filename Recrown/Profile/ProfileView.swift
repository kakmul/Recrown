import StoreKit
import SwiftUI

/// The Profile tab: the plan the onboarding built, open to change, plus reminders, the
/// subscription and what happens to the person's data.
struct ProfileView: View {
    let profile: UserProfile
    var onUpdateProfile: (UserProfile) -> Void
    /// Clears everything on this phone, and the copy in the cloud, and starts over.
    var onStartOver: () -> Void

    @Environment(Store.self) private var store
    @Environment(MainModel.self) private var main
    @Environment(\.openURL) private var openURL

    @State private var editor: Editor?
    @State private var showsManageSubscription = false
    @State private var confirmsDelete = false
    @State private var notice: Notice?
    @State private var isRestoring = false
    @State private var appeared = false

    private enum Editor: String, Identifiable {
        case name, goal, cadence, span, zones, treatments

        var id: Self { self }
    }

    private struct Notice: Identifiable {
        let id = UUID()
        var title: String
        var message: String
        var offersSettings = false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                identity
                    .reveal(appeared, delay: 0)

                section("My plan", icon: "list.bullet.clipboard") {
                    SettingsRow(symbol: "target", title: "Goal", value: profile.goal?.title ?? "Not set") {
                        editor = .goal
                    }
                    RowDivider()
                    SettingsRow(symbol: "arrow.clockwise", title: "Scan rhythm", value: (profile.cadence ?? .monthly).title) {
                        editor = .cadence
                    }
                    RowDivider()
                    SettingsRow(symbol: "timer", title: "Tracking for", value: profile.trackingSpan?.title ?? "Not set") {
                        editor = .span
                    }
                    RowDivider()
                    SettingsRow(symbol: "scope", title: "Focus zones", value: profile.focusZonesSummary) {
                        editor = .zones
                    }
                    RowDivider()
                    SettingsRow(symbol: "leaf", title: "Routine", value: profile.treatmentsSummary) {
                        editor = .treatments
                    }
                }
                .padding(.top, 26)
                .reveal(appeared, delay: 0.06)

                section("Reminders", icon: "bell") {
                    Toggle(isOn: Binding(
                        get: { profile.remindersEnabled },
                        set: { setReminders($0) }
                    )) {
                        HStack(spacing: 14) {
                            SymbolBadge(symbol: "bell")
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Scan reminders")
                                    .font(.system(.body, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text(reminderDetail)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .tint(Theme.brand)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .padding(.top, 26)
                .reveal(appeared, delay: 0.12)

                section("Recrown Plus", icon: "checkmark.seal") {
                    if store.isPlus {
                        SettingsRow(symbol: "checkmark.seal.fill", title: "Recrown Plus is active", value: "Manage subscription") {
                            showsManageSubscription = true
                        }
                    } else {
                        SettingsRow(symbol: "sparkles", title: "Get Recrown Plus", value: "Scans on your rhythm, compared against your baseline", tint: Theme.gold) {
                            main.showsPaywall = true
                        }
                    }
                    RowDivider()
                    SettingsRow(symbol: "arrow.triangle.2.circlepath", title: "Restore purchases", value: isRestoring ? "Checking…" : nil, showsChevron: false) {
                        restore()
                    }
                    .disabled(isRestoring)
                }
                .padding(.top, 26)
                .reveal(appeared, delay: 0.18)

                section("Your data", icon: "lock") {
                    HStack(alignment: .top, spacing: 14) {
                        SymbolBadge(symbol: "iphone")
                        Text(Self.dataNote(inCloud: CloudSync.shared.keepsCopy, lostEarlier: CloudSync.shared.hasLostCopy))
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    RowDivider()
                    SettingsRow(symbol: "trash", title: "Delete all my data", value: nil, tint: .red, showsChevron: false) {
                        confirmsDelete = true
                    }
                }
                .padding(.top, 26)
                .reveal(appeared, delay: 0.24)

                section("About", icon: "info.circle") {
                    SettingsRow(symbol: "doc.text", title: "Terms of use", value: nil, showsChevron: true) {
                        openURL(AppLinks.terms)
                    }
                    if let privacy = AppLinks.privacy {
                        RowDivider()
                        SettingsRow(symbol: "hand.raised", title: "Privacy policy", value: nil, showsChevron: true) {
                            openURL(privacy)
                        }
                    }
                    RowDivider()
                    HStack(spacing: 14) {
                        SymbolBadge(symbol: "number")
                        Text("Version")
                            .font(.system(.body, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Text(Self.version)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
                .padding(.top, 26)
                .reveal(appeared, delay: 0.3)

                Text("Recrown tracks changes over time. It doesn’t diagnose or treat any condition.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 22)
                    .reveal(appeared, delay: 0.34)

                #if DEBUG
                Button("Restart onboarding", action: onStartOver)
                    .buttonStyle(QuietButtonStyle())
                    .padding(.top, 14)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .tabPage()
        .onAppear { appeared = true }
        .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
        .sheet(item: $editor) { editor in
            sheet(for: editor)
        }
        .confirmationDialog("Delete all your data?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive, action: onStartOver)
        } message: {
            Text(Self.deleteNote(inCloud: CloudSync.shared.keepsCopy, lostEarlier: CloudSync.shared.hasLostCopy))
        }
        .alert(item: $notice) { notice in
            if notice.offersSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Alert(
                    title: Text(notice.title),
                    message: Text(notice.message),
                    primaryButton: .default(Text("Open Settings")) { openURL(url) },
                    secondaryButton: .cancel(Text("Not now"))
                )
            } else {
                Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
            }
        }
    }

    // MARK: - Identity

    private var identity: some View {
        HStack(spacing: 16) {
            Avatar(name: profile.firstName, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(profile.firstName.isEmpty ? "Your profile" : profile.firstName)
                        .font(.serif(.title))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if store.isPlus {
                        PlusBadge()
                    }
                }
                Text(sinceLine)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button {
                editor = .name
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.ink.opacity(0.06), in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Edit name")
        }
    }

    private var sinceLine: String {
        if let baseline = main.baseline {
            return "Tracking since \(baseline.date.formatted(date: .abbreviated, time: .omitted))"
        }
        return "No scans yet"
    }

    private var reminderDetail: String {
        guard profile.remindersEnabled else { return "Off" }
        guard let latest = main.latest else { return "On. The first one comes after your baseline scan." }
        let due = ScanSchedule(cadence: profile.cadence ?? .monthly, lastScan: latest.date).due
        return "On the day your next scan is due: \(due.formatted(date: .abbreviated, time: .omitted))."
    }

    /// Where the person's data is, said in full. `inCloud` once they have agreed to the copy
    /// `CloudSync` keeps. `lostEarlier` when a copy it kept before may still be there, out of
    /// this phone's reach.
    static func dataNote(inCloud: Bool, lostEarlier: Bool = false) -> String {
        let place = inCloud
            ? "Your photos, name, answers, plan and routine log are stored on this iPhone and in Recrown’s cloud storage. There’s no account to sign in to."
            : "Your photos, plan and routine log are stored on this iPhone, and there’s no account."
        let lost = lostEarlier ? " \(CloudSync.lostNote)" : ""
        return place + " The photos of your first scan are sent to OpenAI to draw your AI portraits." + lost
    }

    /// What "Delete all my data" removes, said before it does. The copy in the cloud can only
    /// go while the phone is online, and only this app can ask for it.
    static func deleteNote(inCloud: Bool, lostEarlier: Bool = false) -> String {
        let place = inCloud ? "this iPhone and from Recrown’s cloud storage" : "this iPhone"
        let offline = inCloud ? " \(CloudSync.offlineNote)" : ""
        // What this phone can't reach, it can't remove.
        let lost = lostEarlier
            ? " An earlier copy that may still be in Recrown’s cloud storage can’t be reached from this iPhone, so this doesn’t remove it. To have it removed, write to us. The privacy policy says how."
            : ""
        return "Your scans, plan and routine log are removed from \(place), and Recrown starts over. This can’t be undone.\(offline)\(lost) A subscription isn’t cancelled by this."
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    // MARK: - Sections

    private func section<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, icon: icon)
            VStack(spacing: 0) {
                content()
            }
            .card(padding: 0)
        }
    }

    // MARK: - Editors

    @ViewBuilder
    private func sheet(for editor: Editor) -> some View {
        switch editor {
        case .name:
            NameEditor(name: profile.name) { name in
                update { $0.name = name }
            }
        case .goal:
            ChoiceEditor(title: "Your goal", options: Goal.allCases, selection: profile.goal) { goal in
                update { $0.goal = goal }
            }
        case .cadence:
            ChoiceEditor(
                title: "Scan rhythm",
                note: "Your next scan is counted from your latest one.",
                options: ScanCadence.allCases,
                selection: profile.cadence ?? .monthly
            ) { cadence in
                update { $0.cadence = cadence }
            }
        case .span:
            ChoiceEditor(title: "Tracking for", options: TrackingSpan.allCases, selection: profile.trackingSpan) { span in
                update { $0.trackingSpan = span }
            }
        case .zones:
            ZonesEditor(zones: profile.zones, unsure: profile.zonesUnsure) { zones, unsure in
                update {
                    $0.zones = zones
                    $0.zonesUnsure = unsure
                }
            }
        case .treatments:
            TreatmentsEditor(treatments: profile.treatments) { treatments in
                update { $0.treatments = treatments }
            }
        }
    }

    private func update(_ change: (inout UserProfile) -> Void) {
        var changed = profile
        change(&changed)
        onUpdateProfile(changed)
    }

    // MARK: - Actions

    private func setReminders(_ isOn: Bool) {
        guard isOn else {
            update { $0.remindersEnabled = false }
            return
        }
        Task {
            if await ScanReminders.request() {
                update { $0.remindersEnabled = true }
            } else {
                notice = Notice(
                    title: "Notifications are off",
                    message: "Allow notifications for Recrown in Settings to get a reminder when a scan is due.",
                    offersSettings: true
                )
            }
        }
    }

    private func restore() {
        isRestoring = true
        Task {
            defer { isRestoring = false }
            do {
                let isPlus = try await store.restore()
                notice = isPlus
                    ? Notice(title: "Recrown Plus is active", message: "Your subscription was found.")
                    : Notice(title: "Nothing to restore", message: "No Recrown Plus subscription was found for this Apple Account.")
            } catch {
                notice = Notice(title: "Couldn’t restore", message: error.localizedDescription)
            }
        }
    }
}

// MARK: - Rows

/// A row of a settings card: a symbol, a title, what is set now and a chevron.
struct SettingsRow: View {
    let symbol: String
    let title: String
    let value: String?
    var tint: Color = Theme.brand
    var showsChevron = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SymbolBadge(symbol: symbol, color: tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(tint == .red ? Color.red : Theme.ink)
                    if let value {
                        Text(value)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.inkTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Editors

/// A sheet for picking one answer out of a list.
struct ChoiceEditor<Option: ChoiceOption>: View {
    let title: String
    var note: String? = nil
    let options: [Option]
    var onSave: (Option) -> Void

    @State private var selection: Option?

    init(title: String, note: String? = nil, options: [Option], selection: Option?, onSave: @escaping (Option) -> Void) {
        self.title = title
        self.note = note
        self.options = options
        self.onSave = onSave
        _selection = State(initialValue: selection)
    }

    var body: some View {
        EditorSheet(title: title, canSave: selection != nil, onSave: {
            if let selection {
                onSave(selection)
            }
        }) {
            if let note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 10) {
                ForEach(options) { option in
                    OptionRow(
                        title: option.title,
                        subtitle: option.subtitle,
                        isSelected: selection == option
                    ) {
                        selection = option
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A sheet for choosing the focus zones on the scalp map.
struct ZonesEditor: View {
    var onSave: (Set<ScalpZone>, Bool) -> Void

    @State private var zones: Set<ScalpZone>
    @State private var unsure: Bool

    init(zones: Set<ScalpZone>, unsure: Bool, onSave: @escaping (Set<ScalpZone>, Bool) -> Void) {
        self.onSave = onSave
        _zones = State(initialValue: zones)
        _unsure = State(initialValue: unsure)
    }

    var body: some View {
        EditorSheet(title: "Focus zones", onSave: { onSave(zones, unsure) }) {
            Text("Tap every area you want your scans to focus on.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 8) {
                orientation("Front")
                ScalpMapView(selected: zones) { zone in
                    unsure = false
                    if zones.contains(zone) {
                        zones.remove(zone)
                    } else {
                        zones.insert(zone)
                    }
                }
                .frame(maxWidth: 270)
                orientation("Back")
            }
            .frame(maxWidth: .infinity)
            OptionRow(
                title: "My whole scalp",
                subtitle: "Track every zone evenly",
                isSelected: unsure || zones.isEmpty,
                style: .multiple
            ) {
                unsure.toggle()
                if unsure {
                    zones = []
                }
            }
        }
        .sensoryFeedback(.selection, trigger: zones)
    }

    private func orientation(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.inkTertiary)
            .accessibilityHidden(true)
    }
}

/// A sheet for changing the first name the app greets the person by.
struct NameEditor: View {
    var onSave: (String) -> Void

    @State private var name: String
    @FocusState private var isFocused: Bool

    init(name: String, onSave: @escaping (String) -> Void) {
        self.onSave = onSave
        _name = State(initialValue: name)
    }

    var body: some View {
        EditorSheet(title: "Your name", onSave: { onSave(name.trimmingCharacters(in: .whitespacesAndNewlines)) }) {
            TextField("First name", text: $name)
                .font(.system(.title3, weight: .medium))
                .foregroundStyle(Theme.ink)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isFocused)
                .padding(.horizontal, 18)
                .frame(minHeight: 58)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isFocused ? Theme.brand : Theme.stroke, lineWidth: isFocused ? 1.5 : 1)
                }
            Text(Self.note(inCloud: CloudSync.shared.keepsCopy, asksLater: CloudSync.shared.isAvailable))
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { isFocused = true }
        .presentationDetents([.medium])
    }

    /// Where the name is kept. `asksLater` in a build that keeps a copy in the cloud, before
    /// the person has agreed to it: it stays on the phone only until their next scan.
    static func note(inCloud: Bool, asksLater: Bool = false) -> String {
        if inCloud {
            return "It’s stored with your plan, on this iPhone and in Recrown’s cloud storage."
        }
        return asksLater
            ? "It’s stored on this iPhone. Once you take a scan, a copy is kept in Recrown’s cloud storage too."
            : "It stays on this iPhone."
    }
}

#if DEBUG
#Preview {
    ProfileView(profile: .sample, onUpdateProfile: { _ in }, onStartOver: {})
        .environment(Store(mock: .ready))
        .environment(MainModel())
}
#endif
