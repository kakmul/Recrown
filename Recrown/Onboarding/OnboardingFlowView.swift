import SwiftUI

/// Hosts the onboarding: a persistent header and footer around the current step.
struct OnboardingFlowView: View {
    @State private var model: OnboardingModel
    /// The appearance of the window, which is the system's except while an immersive step forces dark.
    @Environment(\.colorScheme) private var windowScheme

    /// `onFinish` is given the answers and the baseline scan, if one was taken or found.
    init(
        startAt step: OnboardingStep = .welcome,
        profile: UserProfile = UserProfile(),
        onFinish: @escaping (UserProfile, Scan?) -> Void
    ) {
        let model = OnboardingModel(step: step, profile: profile)
        model.onFinish = { [unowned model] profile in onFinish(profile, model.scan) }
        _model = State(initialValue: model)
    }

    var body: some View {
        let step = model.step
        let scheme: ColorScheme = step.isImmersive ? .dark : windowScheme

        ZStack {
            Theme.bg.ignoresSafeArea()
            ImmersiveBackdrop()
                .opacity(step.isImmersive ? 1 : 0)
                .animation(.easeInOut(duration: 0.4), value: step.isImmersive)

            content(for: step)
                .id(step)
                .environment(\.colorScheme, scheme)
                .opacity(model.contentOpacity)
                .offset(x: model.contentOffset)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                if step.showsHeader {
                    OnboardingHeader(model: model)
                        .transition(.opacity)
                }
            }
            .environment(\.colorScheme, scheme)
            .opacity(model.chromeOpacity)
            .animation(.smooth(duration: 0.3), value: step.showsHeader)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if step.showsFooter {
                    OnboardingFooter(model: model)
                        .transition(.opacity)
                }
            }
            .environment(\.colorScheme, scheme)
            .opacity(model.chromeOpacity)
            .animation(.smooth(duration: 0.3), value: step)
        }
        .fullScreenCover(
            isPresented: Binding(get: { model.isScanning }, set: { model.isScanning = $0 }),
            onDismiss: {
                Task {
                    // The scanner lets go of the dark window a moment after it leaves.
                    try? await Task.sleep(for: .milliseconds(220))
                    WindowAppearance.setDark(model.step.isImmersive)
                }
            }
        ) {
            // The scan step has already said what is coming, so this opens on the camera.
            ScanFlowView(store: model.scans, showsIntro: false, replacesBaseline: true, accepting: model.scanAgreement) { saved in
                model.scanFinished(saved)
            } onCancel: {
                model.scanCanceled()
            }
        }
        // The portraits are drawn while the questions are answered, and are there by the time
        // the plan is.
        .bringsPortraits(of: model.scan, in: model.scans)
        .onAppear {
            WindowAppearance.setDark(step.isImmersive)
        }
        .onDisappear {
            WindowAppearance.setDark(false)
        }
    }

    @ViewBuilder
    private func content(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome: WelcomeStep()
        case .name: NameStep(model: model)
        case .scan: ScanStep()
        case .gender: GenderStep(model: model)
        case .age: AgeStep(model: model)
        case .hairType: HairTypeStep(model: model)
        case .hairLength: HairLengthStep(model: model)
        case .concerns: ConcernsStep(model: model)
        case .zones: ZonesStep(model: model)
        case .duration: DurationStep(model: model)
        case .insight: InsightStep()
        case .familyHistory: FamilyHistoryStep(model: model)
        case .stress: StressStep(model: model)
        case .treatments: TreatmentsStep(model: model)
        case .washRhythm: WashRhythmStep(model: model)
        case .styling: StylingStep(model: model)
        case .scalpFeel: ScalpFeelStep(model: model)
        case .shedding: SheddingStep(model: model)
        case .perspective: PerspectiveStep()
        case .checkHabit: CheckHabitStep(model: model)
        case .mindshare: MindshareStep(model: model)
        case .goal: GoalStep(model: model)
        case .trackingSpan: TrackingSpanStep(model: model)
        case .scanExplainer: ScanExplainerStep(scan: model.scan, store: model.scans)
        case .cadence: CadenceStep(model: model)
        case .reminders: RemindersStep(model: model)
        case .building: BuildingStep(model: model)
        case .plan: PlanStep(model: model)
        }
    }
}

// MARK: - Header

private struct OnboardingHeader: View {
    let model: OnboardingModel

    var body: some View {
        HStack(spacing: 10) {
            Button {
                model.back()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Back")

            ProgressBar(value: model.progress)

            ZStack(alignment: .trailing) {
                if model.step.isSkippable {
                    Button("Skip") {
                        model.skip()
                    }
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize()
                    .transition(.opacity)
                }
            }
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            .animation(.smooth(duration: 0.25), value: model.step.isSkippable)
        }
        .padding(.leading, 8)
        .padding(.trailing, 20)
        .frame(height: 52)
    }
}

// MARK: - Footer

private struct OnboardingFooter: View {
    let model: OnboardingModel

    var body: some View {
        let step = model.step
        let agreement = step == .scan ? ScanAgreement.next(in: model.scans, replacingBaseline: true) : ScanAgreement()
        let asksToAgree = agreement.isAsked
        VStack(spacing: 4) {
            if asksToAgree {
                PortraitAgreement(agreement: agreement)
                    .padding(.bottom, 10)
            }
            Button {
                model.scanAgreement = agreement
                model.primaryTapped()
            } label: {
                Text(step.primaryTitle)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!model.canContinue)

            if let secondary = step.secondaryTitle {
                Button(step == .scan && model.scan != nil ? "Keep my last scan" : secondary) {
                    model.secondaryTapped()
                }
                .buttonStyle(QuietButtonStyle())
            }
            if let footnote = step.footnote {
                Text(footnote)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, asksToAgree ? AgreementBackdrop.fade : 16)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .background {
            if asksToAgree {
                AgreementBackdrop(color: Theme.bg)
            } else {
                // Lets scrolling content dissolve behind the button instead of being cut off.
                LinearGradient(
                    stops: [
                        .init(color: Theme.bg.opacity(0), location: 0),
                        .init(color: Theme.bg, location: 0.28),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
        }
    }
}
