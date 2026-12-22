import Foundation

/// The screens of the onboarding, in order.
nonisolated enum OnboardingStep: Int, CaseIterable, Hashable, Sendable {
    case welcome
    case name
    /// The baseline scan, straight after the name, so its 3D model can be built while the
    /// questions go on. Left out when a scan is already on the phone.
    case scan
    // The questions. There are enough of them to take about two minutes, which is about
    // how long the scan's 3D model takes to build: by the page that shows the model, it
    // is usually there.
    case gender
    case age
    case hairType
    case hairLength
    case concerns
    case zones
    case duration
    case insight
    case familyHistory
    case stress
    case treatments
    case washRhythm
    case styling
    case scalpFeel
    case shedding
    case perspective
    case checkHabit
    case mindshare
    case goal
    case trackingSpan
    case scanExplainer
    case cadence
    case reminders
    case building
    case plan

    /// Immersive steps play on the dark evergreen stage with the 3D head.
    var isImmersive: Bool {
        self == .welcome || self == .scan || self == .scanExplainer || self == .building
    }

    /// Whether the back button and progress bar are visible.
    var showsHeader: Bool {
        !(self == .welcome || self == .building || self == .plan)
    }

    var showsFooter: Bool {
        self != .building
    }

    var isSkippable: Bool {
        self == .name
    }

    var primaryTitle: String {
        switch self {
        case .welcome: "Get started"
        case .scan: "Start scan"
        case .reminders: "Turn on reminders"
        case .plan: "Start tracking"
        default: "Continue"
        }
    }

    var secondaryTitle: String? {
        self == .reminders || self == .scan ? "Not now" : nil
    }

    var footnote: String? {
        self == .welcome ? "Takes about 4 minutes" : nil
    }

    /// Looks a step up by its case name, e.g. "zones". Used by the debug launch argument.
    static func named(_ name: String) -> OnboardingStep? {
        allCases.first { String(describing: $0) == name }
    }
}
