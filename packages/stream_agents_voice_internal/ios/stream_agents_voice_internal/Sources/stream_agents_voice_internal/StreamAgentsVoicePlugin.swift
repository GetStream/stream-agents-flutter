import Flutter

/// What voice calls need of iOS beside the call's audio: the camera, and its preview.
public final class StreamAgentsVoicePlugin: NSObject, FlutterPlugin {
    private let camera: CallCamera
    private let channel: FlutterMethodChannel

    private init(channel: FlutterMethodChannel, camera: CallCamera) {
        self.channel = channel
        self.camera = camera
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "io.getstream.agents.voice/camera", binaryMessenger: registrar.messenger())
        let camera = CallCamera { [weak channel] method, said in
            DispatchQueue.main.async { channel?.invokeMethod(method, arguments: said) }
        }
        let plugin = StreamAgentsVoicePlugin(channel: channel, camera: camera)
        registrar.addMethodCallDelegate(plugin, channel: channel)
        // Published, for the engine to say when it goes.
        registrar.publish(plugin)
        registrar.register(
            CameraPreviewFactory(camera: camera), withId: "io.getstream.agents.voice/camera_preview")
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        channel.setMethodCallHandler(nil)
        camera.stop()
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let answer: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }
        switch call.method {
        case "start":
            guard let start = CallCamera.Start(call.arguments) else {
                return result(FlutterError(code: "error", message: "not a start", details: nil))
            }
            camera.start(start) { outcome in
                switch outcome {
                case .on(let facing): answer(["facing": facing])
                case .overtaken: answer(nil)
                case .failed(let code, let message):
                    answer(FlutterError(code: code, message: message, details: nil))
                }
            }
        case "stop":
            camera.stop()
            result(nil)
        case "jpeg":
            result((call.arguments as? Int).flatMap(camera.jpeg).map(FlutterStandardTypedData.init(bytes:)))
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
