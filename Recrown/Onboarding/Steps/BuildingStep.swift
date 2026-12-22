import SwiftUI

/// A short moment that turns the answers into a plan, then moves on by itself.
struct BuildingStep: View {
    let model: OnboardingModel

    @State private var percent = 0
    @State private var completed = 0

    private let stages = [
        "Mapping your focus zones",
        "Setting up your baseline",
        "Tuning your scan rhythm",
        "Personalizing your plan",
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            // The person's own photo, once there is a scan.
            if let scan = model.scan {
                ScanStagePhoto(scan: scan, angle: scan.cover, store: model.scans, isScanning: true)
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 300)
                    .padding(.bottom, 12)
            } else {
                HeadPicture(bleed: 100)
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 320)
            }

            Text("\(percent)%")
                .font(.system(size: 56, weight: .semibold, design: .serif))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(percent)))
                .foregroundStyle(Theme.ink)
                .padding(.top, 8)
            Text("Building your plan")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 14) {
                ForEach(stages.indices, id: \.self) { index in
                    let isDone = completed > index
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .strokeBorder(isDone ? Theme.brand : Theme.stroke, lineWidth: 1.5)
                            Circle()
                                .fill(Theme.brand)
                                .scaleEffect(isDone ? 1 : 0.01)
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.onBrand)
                                .opacity(isDone ? 1 : 0)
                        }
                        .frame(width: 22, height: 22)
                        Text(stages[index])
                            .font(.system(.subheadline, weight: .medium))
                            .foregroundStyle(isDone ? Theme.ink : Theme.inkTertiary)
                    }
                }
            }
            .padding(.top, 34)

            Spacer(minLength: 28)
        }
        .padding(.horizontal, Theme.screenPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Building your plan")
        .accessibilityValue("\(percent) percent")
        .sensoryFeedback(.success, trigger: completed == stages.count) { _, isComplete in
            isComplete
        }
        .task {
            await run()
        }
    }

    private func run() async {
        try? await Task.sleep(for: .milliseconds(550))
        for value in 1...100 {
            if Task.isCancelled { return }
            try? await Task.sleep(for: .milliseconds(value > 90 ? 55 : 30))
            withAnimation(.snappy(duration: 0.2)) {
                percent = value
            }
            let stage = value * stages.count / 100
            if stage != completed {
                withAnimation(.snappy(duration: 0.3)) {
                    completed = stage
                }
            }
        }
        try? await Task.sleep(for: .milliseconds(550))
        if Task.isCancelled { return }
        model.advance()
    }
}

#if DEBUG
#Preview {
    ZStack {
        ImmersiveBackdrop()
        BuildingStep(model: OnboardingModel(step: .building, profile: .sample))
    }
    .environment(\.colorScheme, .dark)
}
#endif
