import SwiftUI

/// Said right above the button that starts a first scan: who gets the photos and what for.
/// Tapping that button is the person agreeing to it, so it always stands next to it.
struct PortraitAgreement: View {
    var body: some View {
        Text(Self.words)
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .tint(Theme.gold)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    static let words: AttributedString = {
        var text = AttributedString(
            "By tapping Start scan, you agree that four of the photos are sent to OpenAI, an outside AI service, to draw your portrait and a picture of you with fuller hair."
        )
        if let policy = AppLinks.privacy {
            var link = AttributedString("Privacy policy")
            link.link = policy
            text += AttributedString(" ") + link
        }
        return text
    }()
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
                note("Four photos go to OpenAI, an outside AI service.")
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
