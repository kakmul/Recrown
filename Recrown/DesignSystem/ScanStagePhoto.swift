import SwiftUI

/// One photo of a scan, large on the dark stage. It is the photo as it was taken: nothing
/// is drawn on the head, since nothing about it is measured.
struct ScanStagePhoto: View {
    let scan: Scan
    let angle: ScanAngle
    var store = ScanStore.shared
    /// Lets a line of light travel over the photo, for a moment that is about scanning.
    var isScanning = false

    private static let radius: CGFloat = 28

    var body: some View {
        ScanPhotoView(scan: scan, angle: angle, store: store, maxPixel: 1400, cornerRadius: Self.radius)
            .overlay {
                if isScanning {
                    LightSweep()
                        .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
                }
            }
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
    }
}

/// A line of light that travels down and back up over whatever it lies on. It rests where
/// motion is reduced.
private struct LightSweep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    /// Seconds for the way down and back up.
    private static let period = 5.4

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let elapsed = reduceMotion ? 0 : context.date.timeIntervalSince(start)
            let place = 0.5 - 0.5 * cos((elapsed / Self.period + 0.2) * 2 * .pi)
            GeometryReader { geo in
                let mint = Color(red: 0.56, green: 0.87, blue: 0.75)
                ZStack {
                    LinearGradient(colors: [.clear, mint.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 56)
                    LinearGradient(
                        colors: [Theme.gold, mint, .white, mint, Theme.gold],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: 2)
                }
                .position(x: geo.size.width / 2, y: geo.size.height * (0.08 + 0.84 * place))
            }
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    if let sample = ScanSamples.storedScan() {
        ScanStagePhoto(scan: sample.scan, angle: .front, store: sample.store, isScanning: true)
            .frame(height: 360)
            .padding(40)
            .background { ImmersiveBackdrop() }
    }
}
#endif
