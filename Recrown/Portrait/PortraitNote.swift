import SwiftUI

/// What starting a scan agrees to, which the words above its button have to say.
nonisolated struct ScanAgreement: Equatable, Sendable {
    /// This scan's photos are sent to OpenAI, to have the portraits drawn.
    var sendsPhotos = false
    /// From this scan on, the photos, the answers and the rest of what the app holds are also
    /// kept in the cloud, which the person hasn't agreed to before.
    var keepsCopy = false

    /// False when there is nothing to agree to: no words are shown then.
    var isAsked: Bool {
        sendsPhotos || keepsCopy
    }

    /// What applies to the next scan into `store`. During the onboarding a new scan takes the
    /// place of the first one.
    @MainActor
    static func next(in store: ScanStore, replacingBaseline: Bool = false) -> ScanAgreement {
        ScanAgreement(
            sendsPhotos: PortraitStudio.shared.drawsNextScan(in: store, replacingBaseline: replacingBaseline),
            keepsCopy: CloudSync.shared.asksToAgree(scanningInto: store)
        )
    }

    /// The person tapped the button under the words.
    @MainActor
    func accept() {
        if sendsPhotos {
            PortraitStudio.shared.agree()
        }
    }

    /// The scan that was started under the words has been saved. The copy begins here, not at
    /// the tap: someone who leaves the camera without a scan has sent nothing, and is told
    /// again the next time.
    @MainActor
    func scanSaved() {
        if keepsCopy {
            CloudSync.shared.agree()
        }
    }

    /// Everything the copy holds, named: the name and the answers about health among it, and
    /// what the app notes about the phone.
    static let kept = "your photos, name, answers about your hair and health, routine log and basic iPhone details"

    var sentence: String {
        switch (keepsCopy, sendsPhotos) {
        case (true, true):
            "By tapping Start scan, you agree that \(Self.kept) are stored in Recrown’s cloud storage, and that this scan’s five photos are sent to OpenAI, an outside AI service, to draw clear pictures of you and one with fuller hair."
        case (true, false):
            "By tapping Start scan, you agree that \(Self.kept) are stored in Recrown’s cloud storage."
        default:
            "By tapping Start scan, you agree that your five photos are sent to OpenAI, an outside AI service, to draw clear pictures of you and one with fuller hair."
        }
    }
}

/// Said right above the button that starts a scan: where the photos go and what for.
/// Tapping that button is the person agreeing to it, so it always stands next to it.
struct PortraitAgreement: View {
    let agreement: ScanAgreement

    var body: some View {
        Text(Self.words(for: agreement))
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .tint(Theme.gold)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    static func words(for agreement: ScanAgreement) -> AttributedString {
        var text = AttributedString(agreement.sentence)
        if let policy = AppLinks.privacy {
            var link = AttributedString("Privacy policy")
            link.link = policy
            text += AttributedString(" ") + link
        }
        return text
    }
}

/// Behind the agreement and its button: solid from the first line of text on, so the page
/// scrolling underneath never runs through the words.
struct AgreementBackdrop: View {
    let color: Color

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [color.opacity(0), color], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.fade)
            color
        }
        .ignoresSafeArea(edges: .bottom)
    }

    /// Points above the text in which the page dissolves.
    static let fade: CGFloat = 30
}

/// Under a portrait or the photo in its place: that it is being drawn, that it was drawn by
/// AI, or a way to have it drawn, for a scan taken before the person was told about it.
struct PortraitNote: View {
    let scan: Scan
    var store = ScanStore.shared
    var studio = PortraitStudio.shared

    var body: some View {
        if studio.covers(scan, in: store) {
            content
                .frame(maxWidth: .infinity)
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
                note(reason)
                Button("Try the portrait again") {
                    studio.prepare(scan, in: store, again: true)
                }
                .buttonStyle(QuietButtonStyle())
            }
        } else if !studio.hasAgreed {
            VStack(spacing: 2) {
                Button("Send photos and draw my portrait") {
                    studio.agree()
                    studio.prepare(scan, in: store)
                }
                .buttonStyle(QuietButtonStyle())
                note("Your five photos go to OpenAI, an outside AI service.")
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Brings a first scan's portraits back when the page appears, and has missing ones drawn.
    func bringsPortraits(of scan: Scan?, in store: ScanStore = .shared, studio: PortraitStudio = .shared) -> some View {
        task(id: scan?.id) {
            if let scan {
                studio.prepare(scan, in: store)
            }
        }
    }
}
