import AVFoundation
import Observation
import SwiftUI

/// State of one pass through the scanner: which view is being taken, what has been taken
/// so far, and the camera.
@Observable
final class ScanModel {
    enum Phase: Equatable {
        /// What is about to happen, before the camera is asked for.
        case intro
        /// Lining up and taking the current view.
        case capture
        /// Looking at the photo just taken.
        case review
        /// Writing the finished scan to the device.
        case saving
    }

    enum CameraState: Equatable {
        case starting, ready, denied, unavailable
    }

    static let timerSeconds = 3

    private(set) var phase = Phase.intro
    private(set) var angle = ScanAngle.front
    private(set) var shots: [ScanAngle: Shot] = [:]
    private(set) var cameraState = CameraState.starting
    private(set) var position = AVCaptureDevice.Position.front
    /// Goes up whenever the camera starts or switches, so the preview can catch up.
    private(set) var cameraRevision = 0
    /// Seconds left on the timer while it is counting down.
    private(set) var countdown: Int?
    /// True while a photo is being taken or made ready.
    private(set) var isBusy = false
    var usesTimer = false
    /// Something that went wrong, worded for an alert.
    var problem: String?

    @ObservationIgnored let camera = CameraSession()
    @ObservationIgnored var onFinish: (Scan) -> Void = { _ in }
    @ObservationIgnored private let store: ScanStore
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(store: ScanStore = .shared) {
        self.store = store
    }

    var currentShot: Shot? {
        shots[angle]
    }

    // MARK: - Camera

    /// Leaves the introduction and brings the camera up.
    func begin() {
        guard phase == .intro else { return }
        usesTimer = angle.startsWithTimer
        phase = .capture
        Task {
            await startCamera()
        }
    }

    private func startCamera() async {
        guard CameraSession.hasCamera else {
            cameraState = .unavailable
            return
        }
        cameraState = .starting
        guard await CameraSession.isAllowed() else {
            cameraState = .denied
            return
        }
        if await camera.start(position) {
            cameraRevision += 1
            cameraState = .ready
        } else {
            cameraState = .unavailable
        }
    }

    func flipCamera() {
        guard cameraState == .ready, !isBusy, countdown == nil else { return }
        let other: AVCaptureDevice.Position = position == .front ? .back : .front
        Task {
            if await camera.start(other) {
                position = other
                cameraRevision += 1
            }
        }
    }

    /// Ends the timer and the camera; called when the scanner goes away.
    func stop() {
        cancelTimer()
        camera.stop()
    }

    // MARK: - Taking a view

    /// The shutter: takes the photo, starts the timer, or stops a timer that is running.
    func shutterTapped() {
        guard phase == .capture, cameraState == .ready, !isBusy else { return }
        if countdown != nil {
            cancelTimer()
            return
        }
        guard usesTimer else {
            takePhoto()
            return
        }
        timer = Task {
            for second in stride(from: Self.timerSeconds, through: 1, by: -1) {
                countdown = second
                AccessibilityNotification.Announcement("\(second)").post()
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            countdown = nil
            takePhoto()
        }
    }

    private func cancelTimer() {
        timer?.cancel()
        timer = nil
        countdown = nil
    }

    private func takePhoto() {
        guard !isBusy else { return }
        isBusy = true
        Task {
            do {
                let data = try await camera.capturePhoto()
                await use(data)
            } catch {
                problem = "The photo couldn’t be taken. Try again."
            }
            isBusy = false
        }
    }

    /// Takes a photo's data as the current view, wherever it came from: the camera, the
    /// photo library or, in debug builds, the samples.
    func use(_ data: Data) async {
        guard phase == .capture else { return }
        guard let shot = await ShotProcessor.prepare(data) else {
            problem = "That photo couldn’t be read. Try another one."
            return
        }
        cancelTimer()
        shots[angle] = shot
        phase = .review
    }

    func retake() {
        guard phase == .review else { return }
        shots[angle] = nil
        phase = .capture
    }

    /// Keeps the photo in review and moves to the next view, or finishes after the last.
    func keep() {
        guard phase == .review, currentShot != nil else { return }
        if let next = angle.next {
            angle = next
            usesTimer = next.startsWithTimer
            phase = .capture
        } else {
            save()
        }
    }

    private func save() {
        phase = .saving
        let shots = shots
        let store = store
        Task {
            do {
                let scan = try await Task.detached {
                    try store.save(shots)
                }.value
                camera.stop()
                onFinish(scan)
            } catch {
                phase = .review
                problem = "Your scan couldn’t be saved. Check that your iPhone has free space, then try again."
            }
        }
    }
}
