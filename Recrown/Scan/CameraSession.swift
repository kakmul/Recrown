import AVFoundation
import SwiftUI
import UIKit

/// The camera behind the scanner. Starting a capture session blocks, so everything that
/// touches the session runs on this object's own queue; callers just await the result.
nonisolated final class CameraSession: NSObject, @unchecked Sendable {
    nonisolated enum Failure: Error {
        case notRunning, noPhoto
    }

    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "com.recrown.camera")
    private let output = AVCapturePhotoOutput()
    private var input: AVCaptureDeviceInput?
    /// Captures in flight. The photo output does not keep its delegates alive.
    private var captures: [Int64: PhotoCapture] = [:]

    /// False on the simulator, which has no camera at all.
    static var hasCamera: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    /// Asks for the camera the first time, and reports whether it may be used.
    static func isAllowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    /// Points the session at the camera on `position` and starts it. Also used to switch
    /// cameras while running. Returns false when that camera can't be used.
    func start(_ position: AVCaptureDevice.Position) async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.configure(position))
            }
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    /// Takes a photo and returns its file data.
    func capturePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                guard self.session.isRunning, self.output.connection(with: .video) != nil else {
                    continuation.resume(throwing: Failure.notRunning)
                    return
                }
                let settings = AVCapturePhotoSettings()
                let id = settings.uniqueID
                let capture = PhotoCapture { [weak self] result in
                    self?.queue.async {
                        self?.captures[id] = nil
                    }
                    continuation.resume(with: result)
                }
                self.captures[id] = capture
                self.output.capturePhoto(with: settings, delegate: capture)
            }
        }
    }

    private func configure(_ position: AVCaptureDevice.Position) -> Bool {
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(for: .video)
        guard let device, let newInput = try? AVCaptureDeviceInput(device: device) else { return false }

        session.beginConfiguration()
        session.sessionPreset = .photo
        let oldInput = input
        if let oldInput {
            session.removeInput(oldInput)
        }
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            input = newInput
        } else if let oldInput, session.canAddInput(oldInput) {
            // Keep the camera that was working.
            session.addInput(oldInput)
        }
        if !session.outputs.contains(output), session.canAddOutput(output) {
            session.addOutput(output)
        }
        // The app is portrait only, and so are its photos.
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        session.commitConfiguration()

        guard input === newInput, session.outputs.contains(output) else { return false }
        if !session.isRunning {
            session.startRunning()
        }
        return session.isRunning
    }
}

/// Receives one photo. The photo output calls it on a queue of its own.
private nonisolated final class PhotoCapture: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (Result<Data, Error>) -> Void
    private var data: Data?

    init(completion: @escaping @Sendable (Result<Data, Error>) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        data = photo.fileDataRepresentation()
    }

    // Always the last callback of a capture, whether or not a photo came out of it.
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {
        if let data {
            completion(.success(data))
        } else {
            completion(.failure(error ?? CameraSession.Failure.noPhoto))
        }
    }
}

/// What the camera sees, filling its frame.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    /// Changes whenever the camera starts or switches, which is when the layer needs another look.
    var revision = 0

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        view.setNeedsLayout()
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var previewLayer: AVCaptureVideoPreviewLayer {
            // The layer is the class named just above.
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            // The connection only exists once the session has a camera, so this is set late.
            if let connection = previewLayer.connection,
               connection.isVideoRotationAngleSupported(90),
               connection.videoRotationAngle != 90 {
                connection.videoRotationAngle = 90
            }
        }
    }
}
