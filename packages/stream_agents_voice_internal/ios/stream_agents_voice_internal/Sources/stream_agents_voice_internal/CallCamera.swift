import AVFoundation
import CoreImage
import ImageIO
import UIKit

/// This device's camera beside a call, for the agent to look through: an `AVCaptureSession` with a
/// video data output, outside the call.
///
/// While it runs, a frame is kept every so often: upright, scaled down and encoded as a JPEG. Each
/// one kept is told as `picture`, and handed over when the agent asks. It goes off by itself when
/// the app goes to the background or the session fails, told as `ended`.
final class CallCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    /// What the camera is turned on for, and how it is sampled.
    struct Start {
        /// Told back with everything the camera does for this start.
        let turn: Int
        let position: AVCaptureDevice.Position
        let every: TimeInterval
        let longestSide: CGFloat
        let quality: CGFloat
        let keep: Int

        init?(_ arguments: Any?) {
            guard let said = arguments as? [String: Any],
                let turn = said["turn"] as? Int,
                let every = said["every"] as? Int,
                let longestSide = said["longestSide"] as? Int,
                let quality = said["quality"] as? Int,
                let keep = said["keep"] as? Int
            else { return nil }
            self.turn = turn
            position = said["facing"] as? String == "front" ? .front : .back
            self.every = TimeInterval(every) / 1000
            self.longestSide = CGFloat(longestSide)
            self.quality = CGFloat(quality) / 100
            self.keep = keep
        }
    }

    enum Outcome {
        case on(facing: String)
        /// Turned off, or started again, before it was on.
        case overtaken
        case failed(code: String, message: String)
    }

    /// Posted on the main thread when `shown` changes.
    static let shownChanged = Notification.Name("StreamAgentsVoiceCameraShownChanged")

    /// The session a preview draws, and its camera, while it is on. Main thread only.
    private(set) var shown: (session: AVCaptureSession, device: AVCaptureDevice)?

    private struct Frame {
        let id: Int
        let jpeg: Data
    }

    private let tell: (String, [String: Any]) -> Void

    /// Where the session is made, started and stopped: `startRunning` blocks until it runs.
    private let sessionQueue = DispatchQueue(label: "io.getstream.agents.voice.camera")
    /// Where frames arrive, and are encoded.
    private let sampleQueue = DispatchQueue(label: "io.getstream.agents.voice.camera.frames")
    private let context = CIContext(options: [.cacheIntermediates: false])

    // The session queue's.
    private var session: AVCaptureSession?
    private var output: AVCaptureVideoDataOutput?
    private var observers: [NSObjectProtocol] = []
    private var rotation: NSObject?
    private var rotationObservation: NSKeyValueObservation?
    /// Whether this asked `UIDevice` for orientation changes, which it stops asking for after.
    private var followsDevice = false

    // Under `lock`: what the camera is wanted for, how it is sampled, and the frames.
    private let lock = NSLock()
    private var wanted: Int?
    private var sampling: Start?
    private var kept: [Frame] = []
    private var counter = 0
    private var lastDue: CFTimeInterval?

    init(tell: @escaping (String, [String: Any]) -> Void) {
        self.tell = tell
    }

    // MARK: - Starting and stopping

    /// Turns the camera on, asking the person to allow it, or changes to another lens. `done` is
    /// called once, on any thread.
    func start(_ start: Start, done: @escaping (Outcome) -> Void) {
        // Asking without the description would end the app.
        guard Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil else {
            stop()
            return done(.failed(code: "undeclared", message: "NSCameraUsageDescription is missing"))
        }
        want(start.turn)
        AVCaptureDevice.requestAccess(for: .video) { [self] granted in
            sessionQueue.async { [self] in
                tearDown()
                guard isWanted(start.turn) else { return done(.overtaken) }
                guard granted else {
                    return done(.failed(code: "no-permission", message: "the camera is not allowed"))
                }
                let outcome = run(start)
                guard isWanted(start.turn) else {
                    tearDown()
                    return done(.overtaken)
                }
                done(outcome)
            }
        }
    }

    /// Turns the camera off and forgets every frame kept. Safe to call when off.
    func stop() {
        want(nil)
        sessionQueue.async { [self] in
            if isWanted(nil) { tearDown() }
        }
    }

    private func want(_ turn: Int?) {
        lock.lock()
        wanted = turn
        lock.unlock()
    }

    private func isWanted(_ turn: Int?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return wanted == turn
    }

    /// Makes the session and runs it. The session queue's.
    private func run(_ start: Start) -> Outcome {
        let other: AVCaptureDevice.Position = start.position == .front ? .back : .front
        guard
            let device = AVCaptureDevice.default(
                .builtInWideAngleCamera, for: .video, position: start.position)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: other)
        else {
            return .failed(code: "no-camera", message: "there is no camera")
        }
        let made = AVCaptureSession()
        // The call holds the audio session: a camera with no microphone leaves it be.
        made.automaticallyConfiguresApplicationAudioSession = false
        let frames = AVCaptureVideoDataOutput()
        frames.alwaysDiscardsLateVideoFrames = true
        frames.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        made.beginConfiguration()
        if made.canSetSessionPreset(.hd1280x720) {
            made.sessionPreset = .hd1280x720
        }
        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard made.canAddInput(input), made.canAddOutput(frames) else {
                made.commitConfiguration()
                return .failed(code: "error", message: "the camera could not be set up")
            }
            made.addInput(input)
            made.addOutput(frames)
        } catch {
            made.commitConfiguration()
            return .failed(code: code(of: error), message: error.localizedDescription)
        }
        made.commitConfiguration()
        frames.setSampleBufferDelegate(self, queue: sampleQueue)

        lock.lock()
        sampling = start
        lock.unlock()
        session = made
        output = frames
        follow(device, output: frames)
        observe(made, turn: start.turn)
        made.startRunning()
        guard made.isRunning else {
            // Only an interruption says something else has the camera.
            let isTaken = made.isInterrupted
            tearDown()
            return .failed(
                code: isTaken ? "in-use" : "error", message: "the camera could not start")
        }
        DispatchQueue.main.async { [self] in show((made, device)) }
        return .on(facing: device.position == .front ? "front" : "back")
    }

    /// Lets go of the session and its frames. The session queue's.
    private func tearDown() {
        guard let running = session else { return }
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        rotationObservation?.invalidate()
        rotationObservation = nil
        rotation = nil
        if followsDevice {
            followsDevice = false
            DispatchQueue.main.async { UIDevice.current.endGeneratingDeviceOrientationNotifications() }
        }
        output?.setSampleBufferDelegate(nil, queue: nil)
        output = nil
        session = nil
        running.stopRunning()
        lock.lock()
        sampling = nil
        kept = []
        lastDue = nil
        lock.unlock()
        DispatchQueue.main.async { [self] in
            if shown?.session === running { show(nil) }
        }
    }

    private func show(_ next: (session: AVCaptureSession, device: AVCaptureDevice)?) {
        shown = next
        NotificationCenter.default.post(name: Self.shownChanged, object: self)
    }

    /// The camera went off by itself: told once, unless it was turned off or started again first.
    private func ended(_ turn: Int, reason: String) {
        sessionQueue.async { [self] in
            guard session != nil, isWanted(turn) else { return }
            want(nil)
            tearDown()
            tell("ended", ["turn": turn, "reason": reason])
        }
    }

    /// Turns the camera off when the session fails or is taken, as from an app in the background.
    private func observe(_ session: AVCaptureSession, turn: Int) {
        let center = NotificationCenter.default
        observers += [
            center.addObserver(forName: .AVCaptureSessionRuntimeError, object: session, queue: nil) {
                [weak self] _ in
                self?.ended(turn, reason: "error")
            },
            center.addObserver(forName: .AVCaptureSessionWasInterrupted, object: session, queue: nil) {
                [weak self] note in
                let reason = (note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int)
                    .flatMap(AVCaptureSession.InterruptionReason.init(rawValue:))
                switch reason {
                case .videoDeviceNotAvailableInBackground:
                    self?.ended(turn, reason: "background")
                case .videoDeviceInUseByAnotherClient:
                    self?.ended(turn, reason: "in-use")
                case .videoDeviceNotAvailableWithMultipleForegroundApps:
                    self?.ended(turn, reason: "shared-screen")
                case .videoDeviceNotAvailableDueToSystemPressure:
                    self?.ended(turn, reason: "error")
                default:
                    // Audio taken by another app: the camera has no audio, and goes on.
                    break
                }
            },
        ]
    }

    /// Keeps the frames upright as the device turns. The session queue's.
    private func follow(_ device: AVCaptureDevice, output: AVCaptureVideoDataOutput) {
        guard let connection = output.connection(with: .video) else { return }
        // Unmirrored: the agent sees the world as it is, text included, whichever lens.
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        if #available(iOS 17.0, *) {
            let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
            rotation = coordinator
            let apply: (CGFloat) -> Void = { angle in
                if connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
            }
            apply(coordinator.videoRotationAngleForHorizonLevelCapture)
            rotationObservation = coordinator.observe(
                \.videoRotationAngleForHorizonLevelCapture, options: [.new]
            ) { [weak self] coordinator, _ in
                let angle = coordinator.videoRotationAngleForHorizonLevelCapture
                self?.sessionQueue.async { apply(angle) }
            }
        } else {
            let apply: (UIDeviceOrientation) -> Void = { orientation in
                guard connection.isVideoOrientationSupported else { return }
                switch orientation {
                case .portrait: connection.videoOrientation = .portrait
                case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
                // The device turned left has its home side on the right.
                case .landscapeLeft: connection.videoOrientation = .landscapeRight
                case .landscapeRight: connection.videoOrientation = .landscapeLeft
                default: break  // Face up or down: as it was.
                }
            }
            // The main thread never waits for the session queue, so this cannot deadlock.
            let orientation: UIDeviceOrientation = DispatchQueue.main.sync {
                UIDevice.current.beginGeneratingDeviceOrientationNotifications()
                return UIDevice.current.orientation
            }
            followsDevice = true
            apply(orientation.isValidInterfaceOrientation ? orientation : .portrait)
            observers.append(
                NotificationCenter.default.addObserver(
                    forName: UIDevice.orientationDidChangeNotification, object: nil, queue: nil
                ) { [weak self] _ in
                    let orientation = UIDevice.current.orientation
                    self?.sessionQueue.async { apply(orientation) }
                }
            )
        }
    }

    // MARK: - Frames

    /// The JPEG of frame `id`, while it is kept.
    func jpeg(_ id: Int) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return kept.first { $0.id == id }?.jpeg
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = CACurrentMediaTime()
        lock.lock()
        guard let how = sampling, lastDue.map({ now - $0 >= how.every }) ?? true else {
            lock.unlock()
            return
        }
        lastDue = now
        lock.unlock()
        // Dated as the router dates its questions: Unix milliseconds by this device's clock.
        let at = Int(Date().timeIntervalSince1970 * 1000)
        guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer),
            let jpeg = encode(pixels, how: how)
        else { return }

        lock.lock()
        // Encoded for a camera that was turned off, or started again, meanwhile.
        guard sampling?.turn == how.turn, wanted == how.turn else {
            lock.unlock()
            return
        }
        counter += 1
        let id = counter
        kept.append(Frame(id: id, jpeg: jpeg))
        if kept.count > how.keep {
            kept.removeFirst(kept.count - how.keep)
        }
        lock.unlock()
        tell("picture", ["turn": how.turn, "id": id, "at": at])
    }

    /// The frame, already upright, scaled to fit `how.longestSide` and encoded at `how.quality`.
    private func encode(_ pixels: CVPixelBuffer, how: Start) -> Data? {
        var image = CIImage(cvPixelBuffer: pixels)
        let longest = max(image.extent.width, image.extent.height)
        if longest > how.longestSide {
            image = image.applyingFilter(
                "CILanczosScaleTransform",
                parameters: [
                    kCIInputScaleKey: how.longestSide / longest, kCIInputAspectRatioKey: 1,
                ]
            )
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return context.jpegRepresentation(
            of: image,
            colorSpace: space,
            options: [
                CIImageRepresentationOption(
                    rawValue: kCGImageDestinationLossyCompressionQuality as String): how.quality
            ]
        )
    }

    private func code(of error: Error) -> String {
        switch (error as NSError).code {
        case AVError.Code.applicationIsNotAuthorizedToUseDevice.rawValue: return "no-permission"
        case AVError.Code.deviceNotConnected.rawValue: return "disconnected"
        case AVError.Code.deviceInUseByAnotherApplication.rawValue: return "in-use"
        default: return "error"
        }
    }
}
