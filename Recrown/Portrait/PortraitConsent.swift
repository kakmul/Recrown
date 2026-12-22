import SwiftUI

/// Asks whether the scan's photos may be sent to have the portraits drawn. It says who gets
/// them and what for before anything leaves the phone, and "Not now" costs nothing: the
/// photos themselves are shown instead.
struct PortraitConsentView: View {
    var studio = PortraitStudio.shared
    var onAnswer: (PortraitStudio.Answer) -> Void

    @State private var height: CGFloat = 460

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Optional")
                Text("Want a clear portrait from your scan?")
                    .font(.serif(.title2))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 14) {
                    line("sparkles", studio.route)
                    line("eye", "They’re drawn by AI, so small details can differ from the real you. Scans are always compared by your own photos.")
                    line("hand.raised", "Nothing is sent if you say no, and the rest of Recrown works the same.")
                }
                .padding(.top, 18)

                VStack(spacing: 4) {
                    Button("Send photos to OpenAI") { onAnswer(.yes) }
                        .buttonStyle(PrimaryButtonStyle())
                    Button("Not now") { onAnswer(.no) }
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 24)
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 30)
            .padding(.bottom, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { Theme.stage.ignoresSafeArea() }
        .environment(\.colorScheme, .dark)
        .presentationDetents([.height(height), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.stage)
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.gold)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Under a portrait or the photo in its place: that it is being drawn, that it was drawn by
/// AI, or a way to have it drawn after all.
struct PortraitNote: View {
    let scan: Scan
    var store = ScanStore.shared
    var studio = PortraitStudio.shared

    @State private var isAsking = false

    var body: some View {
        if studio.covers(scan, in: store) {
            content
                .frame(maxWidth: .infinity)
                .sheet(isPresented: $isAsking) {
                    PortraitConsentView(studio: studio) { answer in
                        isAsking = false
                        studio.give(answer)
                        studio.prepare(scan, in: store)
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if studio.pictures(of: scan).clear != nil {
            Label("Drawn by AI from your photos", systemImage: "sparkles")
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
        } else if studio.status(of: scan) == .drawing {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Drawing your portrait. This can take a few minutes.")
            }
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .accessibilityElement(children: .combine)
        } else if case .failed(let reason) = studio.status(of: scan) {
            VStack(spacing: 2) {
                Text(reason)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try the portrait again") {
                    studio.prepare(scan, in: store, again: true)
                }
                .buttonStyle(QuietButtonStyle())
            }
        } else if studio.answer != .yes {
            Button("Make a clear portrait") { isAsking = true }
                .buttonStyle(QuietButtonStyle())
        }
    }
}

private struct PortraitAsk: ViewModifier {
    let scan: Scan?
    let store: ScanStore
    /// False while something else is on screen that the question would get in the way of.
    let isReady: Bool
    let studio: PortraitStudio

    @State private var isAsking = false

    func body(content: Content) -> some View {
        content
            .task(id: isReady ? scan?.id : nil) {
                guard isReady, let scan, studio.covers(scan, in: store) else { return }
                await studio.prepare(scan, in: store)?.value
                guard studio.answer == nil else { return }
                // Lets the page before this one finish leaving.
                try? await Task.sleep(for: .milliseconds(900))
                guard !Task.isCancelled, studio.answer == nil else { return }
                isAsking = true
            }
            .sheet(isPresented: $isAsking) {
                PortraitConsentView(studio: studio) { answer in
                    isAsking = false
                    studio.give(answer)
                    if let scan {
                        studio.prepare(scan, in: store)
                    }
                }
            }
    }
}

extension View {
    /// Brings a first scan's portraits back, or asks once whether they may be drawn.
    func asksForPortrait(
        of scan: Scan?,
        in store: ScanStore = .shared,
        isReady: Bool = true,
        studio: PortraitStudio = .shared
    ) -> some View {
        modifier(PortraitAsk(scan: scan, store: store, isReady: isReady, studio: studio))
    }
}

#if DEBUG
#Preview {
    Color.black.sheet(isPresented: .constant(true)) {
        PortraitConsentView(studio: PortraitStudio(service: SamplePortraits(behavior: .ready))) { _ in }
    }
}
#endif
