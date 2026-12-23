import PhotosUI
import SwiftUI

/// A scan from start to finish: the scanner, then the summary of what it saved.
struct ScanJourney: View {
    var profile: UserProfile?
    var store = ScanStore.shared
    /// The button that leaves the summary.
    var doneTitle = "Continue"
    /// Called when the journey ends, with the scan if one was saved.
    var onDone: (Scan?) -> Void

    @State private var scan: Scan?

    init(
        profile: UserProfile?,
        store: ScanStore = .shared,
        showing scan: Scan? = nil,
        doneTitle: String = "Continue",
        onDone: @escaping (Scan?) -> Void
    ) {
        self.profile = profile
        self.store = store
        self.doneTitle = doneTitle
        self.onDone = onDone
        _scan = State(initialValue: scan)
    }

    var body: some View {
        ZStack {
            if let scan {
                ScanSummaryView(scan: scan, profile: profile, store: store, primaryTitle: doneTitle) {
                    onDone(scan)
                }
                .transition(.opacity)
            } else {
                ScanFlowView(store: store) { saved in
                    withAnimation(.easeInOut(duration: 0.45)) {
                        scan = saved
                    }
                } onCancel: {
                    onDone(nil)
                }
                .transition(.opacity)
            }
        }
    }
}

/// Holds the agreement a scan was started under until that scan is saved.
@MainActor
private final class AcceptedAgreement {
    var agreement: ScanAgreement?
}

/// The scanner: five guided photos of the head, each one reviewed before the next.
struct ScanFlowView: View {
    /// False opens on the camera, for a caller that has already said what the scan asks for.
    var showsIntro = true
    /// Called when the person leaves without finishing.
    var onCancel: () -> Void

    @State private var model: ScanModel
    @State private var confirmsLeaving = false
    /// What starting this scan agrees to: a first scan's photos are sent to have the portraits
    /// drawn, and the first one after the app began keeping a copy in the cloud says so. Worked
    /// out afresh whenever the page is drawn, since what there is to agree to can change while
    /// it is up.
    private let agreement: ScanAgreement
    /// What was agreed to, as the words stood when the button was tapped.
    @State private var accepted: AcceptedAgreement

    init(
        store: ScanStore = .shared,
        showsIntro: Bool = true,
        replacesBaseline: Bool = false,
        accepting shown: ScanAgreement? = nil,
        onFinish: @escaping (Scan) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let model = ScanModel(store: store)
        let accepted = AcceptedAgreement()
        model.onFinish = { scan in
            // Sent at once, so the portraits are ready by the time a page shows them. Does
            // nothing for a later scan.
            PortraitStudio.shared.prepare(scan, in: store)
            // A copy is kept from the first scan that was started under the words saying so.
            accepted.agreement?.scanSaved()
            // And this scan's, for someone who agreed to one before.
            CloudSync.shared.kick()
            onFinish(scan)
        }
        _model = State(initialValue: model)
        _accepted = State(initialValue: accepted)
        // A page that has already shown the words and taken the tap hands over what they said.
        agreement = shown ?? ScanAgreement.next(in: store, replacingBaseline: replacesBaseline)
        self.showsIntro = showsIntro
        self.onCancel = onCancel
    }

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            if showsIntro && model.phase == .intro {
                ScanIntro(agreement: agreement, onStart: begin, onSkip: onCancel)
                    .transition(.opacity)
            } else {
                ScanCapture(model: model, onClose: close)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showsIntro && model.phase == .intro)
        .environment(\.colorScheme, .dark)
        .darkWindow()
        .onAppear {
            if !showsIntro {
                begin()
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.problem != nil }, set: { if !$0 { model.problem = nil } }),
            presenting: model.problem
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(problem)
        }
        .confirmationDialog("Leave the scan?", isPresented: $confirmsLeaving, titleVisibility: .visible) {
            Button("Leave", role: .destructive, action: onCancel)
            Button("Keep scanning", role: .cancel) {}
        } message: {
            Text("The photos you’ve taken so far won’t be saved.")
        }
        .onDisappear {
            model.stop()
        }
    }

    /// The start button was tapped, here or on the page that opened this. Both say above it
    /// where the photos go.
    private func begin() {
        accepted.agreement = agreement
        agreement.accept()
        model.begin()
    }

    private func close() {
        if model.shots.isEmpty {
            onCancel()
        } else {
            confirmsLeaving = true
        }
    }
}

// MARK: - Introduction

/// What the scan asks for: the five views and how to get good photos of them.
struct ScanIntroContent: View {
    /// True where `PortraitAgreement` stands below and says that this scan's photos go to OpenAI.
    var hasAgreement = PortraitStudio.shared.drawsNextScan(in: .shared)
    /// True where the photos of this scan are also kept in the cloud: starting it agrees to
    /// that, for someone who hasn't yet.
    var inCloud = CloudSync.shared.isAvailable

    private var tips: [(symbol: String, text: String)] { [
        (symbol: "sun.max", text: "Stand in bright, even light."),
        (symbol: "comb", text: "Dry hair, worn the way you usually wear it."),
        (symbol: "mappin.and.ellipse", text: "Same spot each time makes scans easier to compare."),
        (symbol: "lock", text: hasAgreement ? ScanStore.storageNote(inCloud: inCloud) : ScanStore.privacyNote(inCloud: inCloud)),
    ] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var content: some View {
                Eyebrow("Baseline scan")
                Text("Five photos, a couple of minutes.")
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                Text("Front, both sides, top and back. Together they become the reference every later scan is compared against.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(ScanAngle.allCases) { angle in
                        HStack(spacing: 12) {
                            HeadGuide(angle: angle)
                                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                                .frame(width: 36, height: 48)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(angle.number). \(angle.title)")
                                    .font(.system(.body, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(angle.shows)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: .infinity, alignment: .leading)
                        .card(padding: 14)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 24)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(tips, id: \.symbol) { tip in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: tip.symbol)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.gold)
                                .frame(width: 22)
                                .accessibilityHidden(true)
                            Text(tip.text)
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 24)
    }
}

/// The introduction with its own buttons, shown before the camera is.
private struct ScanIntro: View {
    let agreement: ScanAgreement
    var onStart: () -> Void
    var onSkip: () -> Void

    var body: some View {
        ScrollView {
            ScanIntroContent(hasAgreement: agreement.sendsPhotos)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 28)
                .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 4) {
                if agreement.isAsked {
                    PortraitAgreement(agreement: agreement)
                        .padding(.bottom, 10)
                }
                Button("Start scan", action: onStart)
                    .buttonStyle(PrimaryButtonStyle())
                Button("Not now", action: onSkip)
                    .buttonStyle(QuietButtonStyle())
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, agreement.isAsked ? AgreementBackdrop.fade : 16)
            .padding(.bottom, 10)
            .background {
                if agreement.isAsked {
                    AgreementBackdrop(color: Theme.stage)
                } else {
                    // Lets the list dissolve behind the buttons instead of being cut off.
                    LinearGradient(
                        stops: [
                            .init(color: Theme.stage.opacity(0), location: 0),
                            .init(color: Theme.stage, location: 0.28),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea(edges: .bottom)
                }
            }
        }
    }
}

// MARK: - Capture

/// Takes and reviews one view at a time.
private struct ScanCapture: View {
    let model: ScanModel
    var onClose: () -> Void

    @State private var picked: PhotosPickerItem?
    @Environment(\.openURL) private var openURL

    private let frameShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

    var body: some View {
        let angle = model.angle
        VStack(spacing: 0) {
            topBar

            VStack(alignment: .leading, spacing: 6) {
                Text(angle.title)
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(angle.instruction)
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    // Room for two lines, so the camera doesn't move between views.
                    .frame(minHeight: 44, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 6)
            .id(angle)
            .transition(.opacity)

            viewfinder
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 14)

            controls
                .padding(.horizontal, Theme.screenPadding)
                .frame(height: 148)
        }
        .animation(.smooth(duration: 0.3), value: angle)
        .animation(.smooth(duration: 0.25), value: model.phase)
        .sensoryFeedback(.impact, trigger: model.countdown) { _, seconds in seconds != nil }
        .sensoryFeedback(.success, trigger: model.phase) { _, phase in phase == .review }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await model.use(data)
                } else {
                    model.problem = "That photo couldn’t be read. Try another one."
                }
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        ZStack {
            VStack(spacing: 7) {
                Text("View \(model.angle.number) of \(ScanAngle.allCases.count)")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(Theme.inkSecondary)
                HStack(spacing: 5) {
                    ForEach(ScanAngle.allCases) { angle in
                        Capsule()
                            .fill(color(forStepOf: angle))
                            .frame(width: 22, height: 4)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("View \(model.angle.number) of \(ScanAngle.allCases.count)")

            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 32, height: 32)
                        .background(Theme.ink.opacity(0.09), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close")
                Spacer()
                if model.phase == .capture && model.cameraState == .ready {
                    Button(action: model.flipCamera) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 32, height: 32)
                            .background(Theme.ink.opacity(0.09), in: Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(model.position == .front ? "Switch to the back camera" : "Switch to the front camera")
                    .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
    }

    private func color(forStepOf angle: ScanAngle) -> Color {
        if model.shots[angle] != nil && angle != model.angle { return Theme.brand }
        return angle == model.angle ? Theme.gold : Theme.ink.opacity(0.16)
    }

    // MARK: Viewfinder

    private var viewfinder: some View {
        Color.black.opacity(0.35)
            .aspectRatio(0.75, contentMode: .fit)
            .overlay {
                viewfinderContent
            }
            .clipShape(frameShape)
            .overlay {
                frameShape.strokeBorder(Theme.ink.opacity(0.14), lineWidth: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var viewfinderContent: some View {
        let isReviewing = model.phase != .capture
        ZStack {
            switch model.cameraState {
            case .starting, .ready:
                // Kept alive under the photo in review, so retaking doesn't restart it.
                CameraPreview(session: model.camera.session, revision: model.cameraRevision)
                    .accessibilityHidden(true)
                if model.cameraState == .starting {
                    ProgressView()
                        .tint(Theme.ink)
                }
            case .denied:
                notice(
                    symbol: "camera.fill",
                    title: "Camera access is off",
                    detail: "Turn it on in Settings, or choose a photo from your library.",
                    actionTitle: "Open Settings"
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            case .unavailable:
                notice(
                    symbol: "camera.fill",
                    title: "No camera available",
                    detail: "Choose a photo from your library instead.",
                    actionTitle: nil
                ) {}
            }

            if !isReviewing {
                if model.cameraState == .ready && model.angle.showsOutline {
                    HeadGuide(angle: model.angle)
                        .stroke(
                            .white.opacity(0.8),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [7, 8])
                        )
                        .padding(10)
                        .id(model.angle)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if let seconds = model.countdown {
                    Text("\(seconds)")
                        .font(.system(size: 120, weight: .semibold, design: .serif))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 14)
                        .animation(.snappy(duration: 0.25), value: seconds)
                        .accessibilityHidden(true)
                }
            }

            if isReviewing, let shot = model.currentShot {
                Image(uiImage: shot.preview)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .transition(.opacity)
                    .accessibilityLabel("Your \(model.angle.title.lowercased()) photo")
            }
            if model.phase == .saving {
                ZStack {
                    Color.black.opacity(0.45)
                    ProgressView("Saving your scan")
                        .tint(.white)
                        .foregroundStyle(.white)
                }
                .transition(.opacity)
            }
        }
    }

    private func notice(
        symbol: String,
        title: String,
        detail: String,
        actionTitle: String?,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Theme.gold)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .padding(.top, 6)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 28)
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        if model.phase == .capture {
            captureControls
                .transition(.opacity)
        } else {
            reviewControls
                .transition(.opacity)
        }
    }

    private var captureControls: some View {
        VStack(spacing: 6) {
            HStack {
                Button {
                    model.usesTimer.toggle()
                } label: {
                    SideControl(
                        symbol: "timer",
                        caption: model.usesTimer ? "\(ScanModel.timerSeconds)s" : "Off",
                        isOn: model.usesTimer
                    )
                }
                .disabled(model.cameraState != .ready || model.countdown != nil)
                .accessibilityLabel("Timer")
                .accessibilityValue(model.usesTimer ? "\(ScanModel.timerSeconds) seconds" : "Off")

                Spacer()

                Button(action: model.shutterTapped) {
                    ShutterMark(isCounting: model.countdown != nil, isBusy: model.isBusy)
                }
                .buttonStyle(PressScaleStyle())
                .disabled(model.cameraState != .ready || model.isBusy)
                .accessibilityLabel(model.countdown != nil ? "Stop the timer" : "Take photo")

                Spacer()

                PhotosPicker(selection: $picked, matching: .images) {
                    SideControl(symbol: "photo.on.rectangle", caption: "Library", isOn: false)
                }
                .disabled(model.isBusy || model.countdown != nil)
                .accessibilityLabel("Choose from library")
            }

            #if DEBUG
            if model.cameraState == .unavailable {
                // The simulator has no camera; this stands in for one.
                Button("Use sample photo") {
                    let angle = model.angle
                    Task {
                        await model.use(ScanSamples.jpeg(for: angle))
                    }
                }
                .buttonStyle(QuietButtonStyle())
                .frame(height: 36)
            }
            #endif
        }
    }

    private var reviewControls: some View {
        VStack(spacing: 14) {
            QualityNote(issue: model.currentShot?.quality?.issue)
            HStack(spacing: 12) {
                Button("Retake", action: model.retake)
                    .buttonStyle(SecondaryButtonStyle())
                Button(model.angle.next == nil ? "Finish scan" : "Use photo", action: model.keep)
                    .buttonStyle(PrimaryButtonStyle())
            }
            .disabled(model.phase == .saving)
        }
    }
}

/// What the measurement of a photo found, under the photo in review.
private struct QualityNote: View {
    let issue: PhotoQuality.Issue?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: issue == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(issue == nil ? Theme.brand : Theme.gold)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var text: String {
        if let issue {
            "\(issue.title). \(issue.advice)"
        } else {
            "Light and focus look fine. Check that your whole head is in the frame."
        }
    }
}

/// A small round control beside the shutter, with a caption under it.
private struct SideControl: View {
    let symbol: String
    let caption: String
    let isOn: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(isOn ? Theme.stage : Theme.ink)
                .frame(width: 50, height: 50)
                .background(isOn ? Theme.gold : Theme.ink.opacity(0.1), in: Circle())
            Text(caption)
                .font(.system(.caption2, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(width: 64)
        .opacity(isEnabled ? 1 : 0.4)
        .contentShape(Rectangle())
    }
}

private struct ShutterMark: View {
    let isCounting: Bool
    let isBusy: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(.white.opacity(0.9), lineWidth: 4)
            if isBusy {
                ProgressView()
                    .tint(.white)
            } else if isCounting {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(.white)
                    .frame(width: 28, height: 28)
            } else {
                Circle()
                    .fill(.white)
                    .padding(7)
            }
        }
        .frame(width: 78, height: 78)
        .opacity(isEnabled || isBusy ? 1 : 0.35)
        .animation(.snappy(duration: 0.2), value: isCounting)
    }
}

#if DEBUG
#Preview("Scanner") {
    ScanFlowView(onFinish: { _ in }, onCancel: {})
}
#endif
