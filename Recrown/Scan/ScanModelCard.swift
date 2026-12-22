import SceneKit
import SwiftUI

/// The 3D model of a scan, wherever it is on the way: its photos being tidied into
/// portraits, the model being built, ready to turn around, or failed with a way to try
/// again. The portraits themselves are shown by the summary, under this card.
struct ScanModelCard: View {
    let scan: Scan
    var store = ScanStore.shared
    var builder = HeadModelBuilder.shared

    /// How many portraits have been drawn for this scan's model.
    @State private var drawnCount = 0
    /// The portrait of the front, read only by a build that makes no model from it.
    @State private var portrait: UIImage?

    /// What the portrait on screen belongs to: it is read again when either changes.
    private struct Shown: Equatable {
        var scan: UUID
        var status: HeadModelBuilder.Status
    }

    var body: some View {
        Group {
            switch builder.status(of: scan) {
            case .ready(let file):
                ready(file)
            case .tidying:
                tidying
            case .building(let progress):
                building(progress)
            case .failed(let message):
                failed(message)
            case .none:
                if builder.isAvailable {
                    offer
                } else if builder.tidiesPhotos {
                    portraitOnly
                } else {
                    #if DEBUG
                    note(
                        symbol: "cube.transparent",
                        title: "3D models are off in this build",
                        detail: "No Tripo API key is set up, so the scan stays as photos and nothing is sent anywhere."
                    )
                    #endif
                }
            }
        }
        .task(id: scan.id) {
            builder.restore(scan, in: store)
        }
        .task(id: Shown(scan: scan.id, status: builder.status(of: scan))) {
            let scan = scan
            let store = store
            let showsPortrait = !builder.isAvailable
            let found = await Task.detached(priority: .userInitiated) { () -> (count: Int, front: UIImage?) in
                let count = ScanAngle.drawnViews.filter {
                    FileManager.default.fileExists(atPath: store.portraitURL($0, for: scan).path)
                }.count
                let front = showsPortrait
                    ? store.portraits(of: scan, maxPixel: 1100).first { $0.view == .front }?.image
                    : nil
                return (count, front)
            }.value
            drawnCount = found.count
            portrait = found.front
        }
    }

    // MARK: - States

    private func ready(_ file: URL) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ModelViewer(file: file)
                .frame(height: 320)
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel("3D model of your head")
                .accessibilityHint("Drag to turn it, pinch to zoom")
            HStack(spacing: 6) {
                Image(systemName: "rotate.3d")
                    .accessibilityHidden(true)
                Text(builder.isSample
                    ? "Sample model for testing. It was not built from your photos."
                    : drawnCount == 0
                        ? "Your 3D model. Drag to turn, pinch to zoom."
                        : "Your 3D model, built from \(drawnCount == 1 ? "a portrait" : "portraits") OpenAI drew from your photos, so details can differ from you. Drag to turn, pinch to zoom.")
            }
            .font(.footnote)
            .foregroundStyle(builder.isSample ? Theme.gold : Theme.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            #if DEBUG
            times
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            #endif
        }
        .card(padding: 0)
    }

    #if DEBUG
    /// How long the build that just ended took, step by step. For testing only.
    @ViewBuilder private var times: some View {
        if let timing = builder.timings[scan.id] {
            Text(timing)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Theme.gold)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    #endif

    private var tidying: some View {
        HStack(alignment: .top, spacing: 12) {
            label(
                symbol: "person.crop.square",
                title: "Tidying your photos",
                detail: builder.isAvailable
                    ? "OpenAI is drawing four portraits of your head from them: front, both sides and back. This can take a couple of minutes."
                    : "OpenAI is drawing one portrait of your head from them. This can take a couple of minutes."
            )
            ProgressView()
                .tint(Theme.gold)
                .padding(.top, 6)
                .accessibilityHidden(true)
        }
        .card(padding: 16)
    }

    private func building(_ progress: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            label(
                symbol: "cube.transparent",
                title: "Building your 3D model",
                detail: "This takes a few minutes. You can carry on: it keeps going while Recrown is open."
            )
            ProgressView(value: Double(progress), total: 100)
                .tint(Theme.gold)
                .accessibilityLabel("3D model progress")
                .accessibilityValue("\(progress) percent")
            if drawnCount > 0 {
                Text(drawnCount == 1
                    ? "It is built from a portrait OpenAI drew from your photos."
                    : "It is built from portraits OpenAI drew from your photos.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: 16)
    }

    /// A build with a picture service and no model service: the portrait is all there is.
    private var portraitOnly: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let portrait {
                Image(uiImage: portrait)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityLabel("Portrait of your head, drawn from your photos")
                label(
                    symbol: "person.crop.square",
                    title: "The portrait for your 3D model",
                    detail: "OpenAI drew it from your photos, so details can differ from you. No Tripo API key is set up, so no 3D model is built from it."
                )
                #if DEBUG
                times
                #endif
                Button("Draw it again") {
                    builder.tidyAgain(scan, in: store)
                }
                .buttonStyle(SecondaryButtonStyle())
            } else {
                label(
                    symbol: "person.crop.square",
                    title: "Tidy this scan’s photos",
                    detail: builder.disclosure ?? ""
                )
                Button("Make the portrait") {
                    builder.build(scan, in: store)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .card(padding: 16)
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            label(
                symbol: "exclamationmark.triangle",
                title: builder.isAvailable ? "Your 3D model wasn’t built" : "Your photos weren’t tidied",
                detail: message
            )
            Button("Try again") {
                builder.build(scan, in: store)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card(padding: 16)
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: 12) {
            label(
                symbol: "cube.transparent",
                title: "See this scan in 3D",
                detail: builder.disclosure ?? "This build makes a sample model for testing. Nothing is sent anywhere."
            )
            Button("Build 3D model") {
                builder.build(scan, in: store)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card(padding: 16)
    }

    private func note(symbol: String, title: String, detail: String) -> some View {
        label(symbol: symbol, title: title, detail: detail)
            .card(padding: 16)
    }

    private func label(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 32, height: 32)
                .background(Theme.selectedFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The 3D model of a scan as a small tile, for the dashboard: the model itself once it is
/// ready, and a word on where it stands until then. What the model was built from, and
/// the way to try a failed build again, are on the scan's own page.
struct ScanModelTile: View {
    let scan: Scan
    var store = ScanStore.shared
    var builder = HeadModelBuilder.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack {
            switch builder.status(of: scan) {
            case .ready(let file):
                ModelViewer(file: file)
                    .accessibilityElement()
                    .accessibilityLabel(builder.isSample ? "Sample 3D model" : "3D model of your head")
                    .accessibilityHint("Drag to turn it, pinch to zoom")
                    .overlay(alignment: .bottom) {
                        if builder.isSample {
                            Tag(text: "Sample")
                                .padding(.bottom, 8)
                                .accessibilityHidden(true)
                        }
                    }
            case .tidying:
                state("Tidying photos") {
                    ProgressView()
                        .tint(Theme.gold)
                }
            case .building(let progress):
                state("Building 3D") {
                    ZStack {
                        ProgressRing(value: Double(progress) / 100, lineWidth: 4, color: Theme.gold)
                        Text("\(progress)%")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(width: 48, height: 48)
                }
            case .failed:
                state("3D model wasn’t built") {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(Theme.gold)
                }
            case .none:
                state(builder.isAvailable ? "No 3D model yet" : "Photos only") {
                    Image(systemName: "cube.transparent")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(Theme.inkTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.surface, in: shape)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(Theme.stroke, lineWidth: 1)
        }
        .task(id: scan.id) {
            builder.restore(scan, in: store)
        }
    }

    private func state<Mark: View>(_ text: String, @ViewBuilder mark: () -> Mark) -> some View {
        VStack(spacing: 10) {
            mark()
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .accessibilityElement(children: .combine)
    }
}

/// A 3D model file on a clear background, free to turn and zoom.
private struct ModelViewer: UIViewRepresentable {
    let file: URL

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .multisampling4X
        show(file, in: view, context.coordinator)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if context.coordinator.shown != file {
            show(file, in: view, context.coordinator)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var shown: URL?
    }

    private func show(_ file: URL, in view: SCNView, _ coordinator: Coordinator) {
        coordinator.shown = file
        guard let scene = try? SCNScene(url: file, options: nil) else {
            view.scene = nil
            return
        }
        scene.background.contents = UIColor.clear

        // A file may have its model lying down or facing aside: it is stood up first.
        let model = SCNNode()
        model.simdTransform = ModelStance.upright(for: scene)
        for child in scene.rootNode.childNodes {
            model.addChildNode(child)
        }
        scene.rootNode.addChildNode(model)

        // The camera stands far enough back to take in the whole model, whatever its size.
        let (low, high) = scene.rootNode.boundingBox
        let center = SCNVector3((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)
        let reach = max(high.x - low.x, high.y - low.y, high.z - low.z) / 2
        let camera = SCNCamera()
        camera.fieldOfView = 32
        camera.automaticallyAdjustsZRange = true
        let stand = SCNNode()
        stand.camera = camera
        let distance = max(reach, 0.001) / tan(Float(camera.fieldOfView) * .pi / 360) * 1.25
        stand.position = SCNVector3(center.x, center.y, center.z + distance)
        scene.rootNode.addChildNode(stand)

        view.scene = scene
        view.pointOfView = stand
        view.defaultCameraController.target = center
    }
}
