import AVFoundation
import Flutter
import PiccoloRTC

/// PiccoloRTC calls for Flutter: the channels, the calls behind them and what ends them.
public class StreamPiccoloFlutterPlugin: NSObject, FlutterPlugin {
    private static let channels = "io.getstream.piccolo.flutter"
    private static let levelsInterval: TimeInterval = 1.0 / 30

    private let methods: FlutterMethodChannel
    private let events = EventStream()
    private let levels = EventStream()
    private var calls: [Int: CallBridge] = [:]
    private var levelsTimer: Timer?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let messenger = registrar.messenger()
        let methods = FlutterMethodChannel(name: "\(channels)/methods", binaryMessenger: messenger)
        let plugin = StreamPiccoloFlutterPlugin(methods: methods)
        registrar.addMethodCallDelegate(plugin, channel: methods)
        FlutterEventChannel(name: "\(channels)/events", binaryMessenger: messenger)
            .setStreamHandler(plugin.events)
        FlutterEventChannel(name: "\(channels)/levels", binaryMessenger: messenger)
            .setStreamHandler(plugin.levels)
    }

    private init(methods: FlutterMethodChannel) {
        self.methods = methods
        super.init()
        levels.onListening = { [weak self] listening in self?.sendLevels(listening) }
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        // Its calls went with the engine, and nobody is left to leave them.
        closeCalls()
        sendLevels(false)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "reset":
            // What Dart says first, so that a hot restart does not leave a live call behind.
            closeCalls()
            result(nil)
        case "requestMicrophonePermission":
            requestMicrophone(result: result)
        case "create":
            create(arguments, result: result)
        default:
            guard let callId = arguments["callId"] as? Int, let bridge = calls[callId] else {
                return result(FlutterError(code: "closed", message: "There is no such call.", details: nil))
            }
            switch call.method {
            case "join":
                bridge.join(result: result)
            case "leave":
                bridge.leave(result: result) { [weak self] in
                    if self?.calls[callId] === bridge { self?.calls[callId] = nil }
                }
            default:
                bridge.handle(call.method, arguments, result: result)
            }
        }
    }

    private func create(_ arguments: [String: Any], result: @escaping FlutterResult) {
        guard let callId = arguments["callId"] as? Int,
              let config = arguments["config"] as? [String: Any] else {
            return result(FlutterError(code: "invalid_argument", message: "create needs a call id and a configuration", details: nil))
        }
        do {
            let bridge = try CallBridge(
                callId: callId,
                config: config,
                emit: { [events] message in events.send(message) },
                tokenProvider: { [weak self] reason in
                    await withCheckedContinuation { answer in
                        DispatchQueue.main.async {
                            self?.requestToken(callId: callId, reason: reason, answer: answer.resume(returning:))
                                ?? answer.resume(returning: nil)
                        }
                    }
                }
            )
            calls[callId] = bridge
            result(bridge.state())
        } catch {
            result(Codec.error(error))
        }
    }

    private func requestToken(callId: Int, reason: String, answer: @escaping (String?) -> Void) {
        guard calls[callId] != nil else { return answer(nil) }
        methods.invokeMethod("requestToken", arguments: ["callId": callId, "reason": reason]) { token in
            answer(token as? String)
        }
    }

    private func closeCalls() {
        calls.values.forEach { $0.dispose() }
        calls.removeAll()
    }

    private func sendLevels(_ listening: Bool) {
        levelsTimer?.invalidate()
        levelsTimer = nil
        guard listening else { return }
        levelsTimer = Timer.scheduledTimer(withTimeInterval: Self.levelsInterval, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.calls.values.forEach { self.levels.send($0.levels()) }
        }
    }

    private func requestMicrophone(result: @escaping FlutterResult) {
        let answer: (Bool) -> Void = { granted in DispatchQueue.main.async { result(granted) } }
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission(completionHandler: answer)
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission(answer)
        }
    }
}

/// An event channel's sink, while Dart listens to it.
private final class EventStream: NSObject, FlutterStreamHandler {
    var onListening: ((Bool) -> Void)?
    private var sink: FlutterEventSink?

    func send(_ message: Codec.Message) {
        sink?(message)
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        onListening?(true)
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        onListening?(false)
        return nil
    }
}
