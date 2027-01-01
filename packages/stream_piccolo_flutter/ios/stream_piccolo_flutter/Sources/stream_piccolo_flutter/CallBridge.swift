import Flutter
import Foundation
import PiccoloRTC

/// One `PiccoloCall` and what connects it to Dart. Made and used on the main thread.
final class CallBridge {
    private let callId: Int
    private let call: PiccoloCall
    /// Sends a message to Dart's event stream. Called on the main thread.
    private let emit: (Codec.Message) -> Void
    private var eventsTask: Task<Void, Never>?
    private var stopStates: (() -> Void)?
    private var detached = false
    private var leaving = false
    private var stateSeq = 0
    /// Where the events sent so far leave the connection.
    private var connection = ConnectionState.idle
    private var hasAttached = false
    private var failedBeforeAttach: FlutterError?
    private var joining: [FlutterResult] = []

    private static var closed: FlutterError {
        FlutterError(code: "closed", message: "The call was left.", details: nil)
    }

    init(
        callId: Int,
        config: [String: Any],
        emit: @escaping (Codec.Message) -> Void,
        tokenProvider: @escaping Codec.TokenProvider
    ) throws {
        self.callId = callId
        self.emit = emit
        call = try PiccoloCall(config: Codec.config(config, tokenProvider: tokenProvider))
        let events = call.events
        eventsTask = Task { [weak self] in
            for await event in events {
                DispatchQueue.main.async { self?.handle(event) }
            }
        }
        // The state is read when it is sent, so that states reach Dart in the order they were in.
        stopStates = call.onState { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.send("state", self.state())
            }
        }
    }

    /// The call's state now, numbered. A command's answer and the event stream do not reach Dart
    /// in the order they were sent in, and the number tells Dart which state is the newer one.
    func state() -> Codec.Message {
        stateSeq += 1
        var state = Codec.state(call.state)
        state["seq"] = stateSeq
        return state
    }

    func levels() -> Codec.Message {
        var levels = Codec.levels(call.audio.levels)
        levels["callId"] = callId
        return levels
    }

    /// Joins and answers once the call is attached. `PiccoloCall.join()` returns as soon as
    /// joining has started, so the answer waits for the event.
    func join(result: @escaping FlutterResult) {
        guard !leaving else { return result(Self.closed) }
        Task { [call] in
            do {
                try await call.join()
                DispatchQueue.main.async {
                    if self.hasAttached {
                        result(self.state())
                    } else if let failedBeforeAttach = self.failedBeforeAttach {
                        result(failedBeforeAttach)
                    } else if self.detached {
                        result(Self.closed)
                    } else {
                        self.joining.append(result)
                    }
                }
            } catch {
                DispatchQueue.main.async { result(Codec.error(error)) }
            }
        }
    }

    private func handle(_ event: CallEvent) {
        send("event", Codec.event(event))
        switch event {
        case let .stateChanged(_, to):
            connection = to
        case .attached:
            hasAttached = true
            finishJoining(state())
        case let .closed(_, reason) where !hasAttached:
            failJoining("call closed before attach: \(reason)")
        // When the microphone fails to start right after attaching, `PiccoloCall` sends this error
        // in place of `attached`, so nothing else would answer the join.
        case let .error(code, message) where !hasAttached && connection == .attached:
            failJoining("\(code): \(message)")
        default:
            break
        }
    }

    private func failJoining(_ message: String) {
        let error = FlutterError(code: "join_failed", message: message, details: nil)
        failedBeforeAttach = error
        finishJoining(error)
    }

    private func finishJoining(_ answer: Any) {
        joining.forEach { $0(answer) }
        joining.removeAll()
    }

    /// Leaves, and stops talking to Dart once the events of the leave have gone there.
    func leave(result: @escaping FlutterResult, onLeft: @escaping () -> Void) {
        guard !leaving else { return result(state()) }
        leaving = true
        Task { [call, eventsTask] in
            await call.leave()
            await Self.finish(eventsTask)
            DispatchQueue.main.async {
                let state = self.state()
                self.detach()
                onLeft()
                result(state)
            }
        }
    }

    /// Leaves without a word to Dart, for a call whose Dart side is gone.
    func dispose() {
        detach()
        guard !leaving else { return }
        leaving = true
        Task { [call] in await call.leave() }
    }

    /// Runs a command of the call and answers with the state it left the call in.
    func handle(_ method: String, _ arguments: [String: Any], result: @escaping FlutterResult) {
        switch method {
        case "networkChanged":
            call.networkChanged()
        case "send":
            return send(arguments, result: result)
        case "setMuted":
            let muted = arguments["muted"] as? Bool ?? false
            Task { [call] in
                await call.audio.setMuted(muted)
                DispatchQueue.main.async { result(self.state()) }
            }
            return
        case "setOutputMuted":
            call.audio.setOutputMuted(arguments["muted"] as? Bool ?? false)
        case "setRoute":
            call.audio.setRoute(Codec.route(arguments["route"] as? String))
        case "setInputDevice":
            call.audio.setInputDevice(arguments["id"] as? String)
        case "setOutputDevice":
            call.audio.setOutputDevice(arguments["id"] as? String)
        case "setEchoCancellation":
            call.audio.setEchoCancellation(arguments["enabled"] as? Bool ?? true)
        case "setParticipantMuted":
            call.audio.setParticipantMuted(
                sessionID: arguments["sessionId"] as? String ?? "",
                muted: arguments["muted"] as? Bool ?? false
            )
        default:
            return result(FlutterMethodNotImplemented)
        }
        result(state())
    }

    private func send(_ arguments: [String: Any], result: @escaping FlutterResult) {
        let name = arguments["name"] as? String ?? ""
        let data = (arguments["data"] as? FlutterStandardTypedData)?.data ?? Data()
        guard arguments["reliable"] as? Bool ?? true else {
            return result(call.sendUnreliable(name, data: data))
        }
        Task { [call] in
            do {
                try await call.send(name, data: data)
                DispatchQueue.main.async { result(true) }
            } catch {
                DispatchQueue.main.async { result(Codec.error(error)) }
            }
        }
    }

    private func detach() {
        detached = true
        finishJoining(Self.closed)
        stopStates?()
        stopStates = nil
        eventsTask?.cancel()
        eventsTask = nil
    }

    private func send(_ kind: String, _ payload: Codec.Message) {
        guard !detached else { return }
        emit(["callId": callId, kind: payload])
    }

    /// Waits for the call's last events, which end when it has closed, but not for long: a call
    /// that never joined has none.
    private static func finish(_ events: Task<Void, Never>?) async {
        guard let events else { return }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await events.value }
            group.addTask {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                events.cancel()
            }
            await group.next()
            group.cancelAll()
        }
    }
}
