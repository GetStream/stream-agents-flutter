import AVFoundation
import Flutter
import UIKit

/// Makes the views that draw what `CallCamera` shows.
final class CameraPreviewFactory: NSObject, FlutterPlatformViewFactory {
    private let camera: CallCamera

    init(camera: CallCamera) {
        self.camera = camera
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
    ) -> FlutterPlatformView {
        CameraPreview(CameraPreviewView(frame: frame, camera: camera, fit: args as? String))
    }
}

private final class CameraPreview: NSObject, FlutterPlatformView {
    private let shown: UIView

    init(_ shown: UIView) {
        self.shown = shown
    }

    func view() -> UIView { shown }
}

/// Draws the capture session the agent's frames come from, since a second one would compete for the
/// lens. A front lens is mirrored, as people expect to see themselves.
private final class CameraPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    private var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }

    private let camera: CallCamera

    /// Turns the picture upright on iOS 17 and later, as the device turns.
    private var rotation: NSObject?
    private var rotationObservation: NSKeyValueObservation?

    init(frame: CGRect, camera: CallCamera, fit: String?) {
        self.camera = camera
        super.init(frame: frame)
        isUserInteractionEnabled = false
        switch fit {
        case "contain", "scaleDown", "none": previewLayer.videoGravity = .resizeAspect
        case "fill": previewLayer.videoGravity = .resize
        default: previewLayer.videoGravity = .resizeAspectFill
        }
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(shownChanged), name: CallCamera.shownChanged, object: camera)
        if #unavailable(iOS 17.0) {
            // A turn of the interface that leaves this view's frame as it was lays nothing out again.
            center.addObserver(
                self, selector: #selector(turnUpright),
                name: UIApplication.didChangeStatusBarOrientationNotification, object: nil)
        }
        shownChanged()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        rotationObservation?.invalidate()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        turnUpright()
    }

    @objc private func shownChanged() {
        previewLayer.session = camera.shown?.session
        follow(camera.shown?.device)
        turnUpright()
    }

    /// Follows how `device` must turn to stand upright, on iOS 17 and later.
    private func follow(_ device: AVCaptureDevice?) {
        guard #available(iOS 17.0, *) else { return }
        rotationObservation?.invalidate()
        rotationObservation = nil
        rotation = nil
        guard let device else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(
            device: device, previewLayer: previewLayer)
        rotation = coordinator
        rotationObservation = coordinator.observe(
            \.videoRotationAngleForHorizonLevelPreview, options: [.new]
        ) { [weak self] _, _ in
            DispatchQueue.main.async { self?.turnUpright() }
        }
    }

    @objc private func turnUpright() {
        guard let connection = previewLayer.connection else { return }
        if #available(iOS 17.0, *) {
            guard let coordinator = rotation as? AVCaptureDevice.RotationCoordinator else { return }
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            if connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
        } else if connection.isVideoOrientationSupported {
            // The interface's orientation, named as the capture connection names it.
            switch window?.windowScene?.interfaceOrientation ?? .portrait {
            case .landscapeLeft: connection.videoOrientation = .landscapeLeft
            case .landscapeRight: connection.videoOrientation = .landscapeRight
            case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
            default: connection.videoOrientation = .portrait
            }
        }
    }
}
