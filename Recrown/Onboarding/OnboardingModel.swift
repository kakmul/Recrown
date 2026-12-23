import Observation
import SwiftUI
import UIKit
import UserNotifications

/// State and navigation of the onboarding flow.
@Observable
final class OnboardingModel {
    private(set) var step: OnboardingStep
    var profile: UserProfile

    /// Drive the fade-through between steps; applied to the step content by the flow view.
    private(set) var contentOpacity = 1.0
    private(set) var contentOffset: CGFloat = 0
    /// Opacity of the header and footer; they fade with the content whenever the stage
    /// changes between light and dark, so nothing is seen switching color scheme.
    private(set) var chromeOpacity = 1.0
    private(set) var isTransitioning = false

    /// The baseline scan: taken in this onboarding, or found on the phone from an earlier try.
    private(set) var scan: Scan?
    /// True while the scanner is up, over the scan step.
    var isScanning = false
    /// What the words above "Start scan" said when it was tapped: the scanner opens under them.
    @ObservationIgnored var scanAgreement = ScanAgreement()

    @ObservationIgnored var onFinish: (UserProfile) -> Void = { _ in }
    @ObservationIgnored let scans: ScanStore

    init(
        step: OnboardingStep = .welcome,
        profile: UserProfile = UserProfile(),
        scans: ScanStore = .shared
    ) {
        self.step = step
        self.profile = profile
        self.scans = scans
        scan = scans.baseline
    }

    // MARK: - Derived state

    /// Progress through the questions, shown in the header.
    var progress: Double {
        Double(step.rawValue) / Double(OnboardingStep.building.rawValue)
    }

    var canContinue: Bool {
        switch step {
        case .name: !profile.firstName.isEmpty
        case .gender: profile.gender != nil
        case .age: profile.age != nil
        case .concerns: !profile.concerns.isEmpty
        case .zones: !profile.zones.isEmpty || profile.zonesUnsure
        case .duration: profile.duration != nil
        case .familyHistory: profile.familyHistory != nil
        case .treatments: !profile.treatments.isEmpty
        case .goal: profile.goal != nil
        case .cadence: profile.cadence != nil
        case .hairType: profile.hairType != nil
        case .hairLength: profile.hairLength != nil
        case .stress: profile.stress != nil
        case .washRhythm: profile.washRhythm != nil
        case .styling: !profile.styling.isEmpty
        case .scalpFeel: !profile.scalpFeel.isEmpty
        case .shedding: profile.shedding != nil
        case .checkHabit: profile.checkHabit != nil
        case .mindshare: profile.mindshare != nil
        case .trackingSpan: profile.trackingSpan != nil
        case .welcome, .scan, .insight, .perspective, .scanExplainer, .reminders, .building, .plan: true
        }
    }

    /// Someone who only wants to monitor has no loss to locate or date.
    private var isMonitoringOnly: Bool {
        profile.concerns == [.monitoring]
    }

    // MARK: - Answers

    func toggle(_ concern: Concern) {
        if profile.concerns.contains(concern) {
            profile.concerns.remove(concern)
        } else if concern == .monitoring {
            profile.concerns = [.monitoring]
        } else {
            profile.concerns.remove(.monitoring)
            profile.concerns.insert(concern)
        }
    }

    func toggle(_ treatment: Treatment) {
        if profile.treatments.contains(treatment) {
            profile.treatments.remove(treatment)
        } else if treatment == .nothing {
            profile.treatments = [.nothing]
        } else {
            profile.treatments.remove(.nothing)
            profile.treatments.insert(treatment)
        }
    }

    func toggle(_ habit: StylingHabit) {
        if profile.styling.contains(habit) {
            profile.styling.remove(habit)
        } else if habit == .noneOfThese {
            profile.styling = [.noneOfThese]
        } else {
            profile.styling.remove(.noneOfThese)
            profile.styling.insert(habit)
        }
    }

    func toggle(_ feel: ScalpFeel) {
        if profile.scalpFeel.contains(feel) {
            profile.scalpFeel.remove(feel)
        } else if feel == .comfortable {
            profile.scalpFeel = [.comfortable]
        } else {
            profile.scalpFeel.remove(.comfortable)
            profile.scalpFeel.insert(feel)
        }
    }

    func toggle(_ zone: ScalpZone) {
        profile.zonesUnsure = false
        if profile.zones.contains(zone) {
            profile.zones.remove(zone)
        } else {
            profile.zones.insert(zone)
        }
    }

    func toggleZonesUnsure() {
        profile.zonesUnsure.toggle()
        if profile.zonesUnsure {
            profile.zones = []
        }
    }

    // MARK: - Navigation

    func primaryTapped() {
        guard !isTransitioning, canContinue else { return }
        switch step {
        case .scan:
            isScanning = true
        case .reminders:
            Task {
                await requestReminders()
                advance()
            }
        case .plan:
            onFinish(profile)
        default:
            advance()
        }
    }

    func secondaryTapped() {
        advance()
    }

    /// The scanner saved a scan. The questions carry on underneath the scanner while it leaves.
    ///
    /// There is one baseline, so a new one takes the place of a scan from an earlier try. More
    /// than one other scan means someone has been using the app, and those are left alone.
    func scanFinished(_ saved: Scan) {
        let others = scans.all().filter { $0.id != saved.id }
        if others.count == 1, let earlier = others.first {
            PortraitStudio.shared.drop(earlier)
            scans.delete(earlier)
            CloudSync.shared.scanRemoved(earlier, from: scans)
        }
        scan = saved
        isScanning = false
        if step == .scan, let next = step(after: .scan) {
            jump(to: next)
        }
    }

    /// The scanner was closed without a scan: back to the step that offers it.
    func scanCanceled() {
        isScanning = false
    }

    func skip() {
        if step == .name {
            profile.name = ""
        }
        advance()
    }

    func advance() {
        guard let next = step(after: step) else {
            onFinish(profile)
            return
        }
        prepare(for: next)
        move(to: next, forward: true)
    }

    func back() {
        guard let previous = step(before: step) else { return }
        move(to: previous, forward: false)
    }

    private func isIncluded(_ candidate: OnboardingStep) -> Bool {
        switch candidate {
        case .zones, .duration: !isMonitoringOnly
        default: true
        }
    }

    func step(after current: OnboardingStep) -> OnboardingStep? {
        var raw = current.rawValue + 1
        while let candidate = OnboardingStep(rawValue: raw) {
            if isIncluded(candidate) { return candidate }
            raw += 1
        }
        return nil
    }

    func step(before current: OnboardingStep) -> OnboardingStep? {
        var raw = current.rawValue - 1
        while let candidate = OnboardingStep(rawValue: raw) {
            // The plan-building animation is never revisited.
            if isIncluded(candidate) && candidate != .building { return candidate }
            raw -= 1
        }
        return nil
    }

    private func prepare(for next: OnboardingStep) {
        guard next == .zones, profile.zones.isEmpty, !profile.zonesUnsure else { return }
        // Start the scalp map from what the person already told us.
        if profile.concerns.contains(.recedingHairline) {
            profile.zones.formUnion([.hairline, .temples])
        }
        if profile.concerns.contains(.crownThinning) {
            profile.zones.insert(.crown)
        }
        if profile.concerns.contains(.wideningPart) {
            profile.zones.insert(.midScalp)
        }
    }

    /// Changes the step at once, for when something else covers the screen and there is
    /// nothing to fade.
    private func jump(to next: OnboardingStep) {
        prepare(for: next)
        step = next
        contentOpacity = 1
        contentOffset = 0
        chromeOpacity = 1
    }

    /// Fades the current step out, swaps it while invisible, then fades the next one in.
    private func move(to next: OnboardingStep, forward: Bool) {
        guard !isTransitioning else { return }
        isTransitioning = true
        let travel: CGFloat = UIAccessibility.isReduceMotionEnabled ? 0 : (forward ? 16 : -16)

        let changesStage = step.isImmersive != next.isImmersive

        // The swap waits for the fade-out to actually finish (not for a timer), so a busy
        // main thread can never reveal the next step while the old one is still visible.
        withAnimation(.easeIn(duration: 0.14)) {
            contentOpacity = 0
            contentOffset = -travel
            if changesStage {
                chromeOpacity = 0
            }
        } completion: { [self] in
            swap(to: next, travel: travel, changesStage: changesStage)
        }
    }

    private func swap(to next: OnboardingStep, travel: CGFloat, changesStage: Bool) {
        let wasImmersive = step.isImmersive
        step = next
        contentOffset = travel
        if wasImmersive && !next.isImmersive {
            WindowAppearance.setDark(false)
        }

        Task {
            // Give the swap a frame to render before animating in; when the stage changes,
            // also let the backdrop get most of the way through its cross-fade.
            try? await Task.sleep(for: .milliseconds(changesStage ? 240 : 34))

            withAnimation(.smooth(duration: 0.36)) {
                contentOpacity = 1
                contentOffset = 0
                chromeOpacity = 1
            }
            try? await Task.sleep(for: .milliseconds(200))
            isTransitioning = false

            if next.isImmersive {
                // Wait for the dark stage to finish fading in before the status bar turns light.
                try? await Task.sleep(for: .milliseconds(280))
                if step.isImmersive {
                    WindowAppearance.setDark(true)
                }
            }
        }
    }

    // MARK: - Reminders

    private func requestReminders() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        profile.remindersEnabled = granted
    }
}
