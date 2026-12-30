import Flutter
import Foundation
import PiccoloRTC
import Security

/// The plugin's messages: a configuration from a Dart map, and states, events and errors to Dart.
enum Codec {
    typealias Message = [String: Any?]
    typealias TokenProvider = @Sendable (_ reason: String) async -> String?

    static func config(_ map: [String: Any], tokenProvider: @escaping TokenProvider) throws -> PiccoloCall.Config {
        let audio = map["audio"] as? [String: Any] ?? [:]
        let options = ClientOptions(
            transportMode: transportMode(map["transportMode"] as? String),
            includeMetadata: bool(map["includeMetadata"], default: true),
            allowCrossHostMigrate: bool(map["allowCrossHostMigrate"], default: false),
            reconnectBackoffMs: uint32(map["reconnectBackoffMs"], default: 100),
            maxBackoffMs: uint32(map["maxBackoffMs"], default: 5_000),
            maxRetries: uint32(map["maxRetries"], default: 0),
            attachTimeoutMs: uint32(map["attachTimeoutMs"], default: 10_000),
            tokenTimeoutMs: uint32(map["tokenTimeoutMs"], default: 10_000),
            requireMediaCapable: bool(map["requireMediaCapable"], default: false),
            pinnedAnchor: try (map["caPem"] as? String).map(certificate)
        )
        return PiccoloCall.Config(
            options: options,
            auth: try auth(map["auth"] as? [String: Any] ?? [:], tokenProvider: tokenProvider),
            audio: PiccoloCall.AudioConfig(
                dtx: bool(audio["dtx"], default: true),
                startMuted: bool(audio["startMuted"], default: false),
                startOutputMuted: bool(audio["startOutputMuted"], default: false),
                echoCancellation: bool(audio["echoCancellation"], default: true),
                autoPublishWhenGranted: bool(audio["autoPublishWhenGranted"], default: true),
                managesAudioSession: bool(audio["managesAudioSession"], default: true),
                red: bool(audio["red"], default: true),
                rtx: bool(audio["rtx"], default: true)
            ),
            autoSubscribe: map["autoSubscribe"] as? String == "none" ? .none : .all,
            statsInterval: (map["statsIntervalMs"] as? NSNumber).map { $0.doubleValue / 1000 },
            watchNetwork: bool(map["watchNetwork"], default: true),
            url: map["url"] as? String,
            callCID: map["callCid"] as? String
        )
    }

    static func route(_ name: String?) -> AudioRoute {
        name.flatMap(AudioRoute.init(rawValue:)) ?? .unknown
    }

    static func state(_ state: PiccoloCallState) -> Message {
        [
            "connection": name(state.connection),
            "transport": state.transport?.rawValue,
            "sessionId": state.sessionID,
            "selfParticipantId": state.selfParticipantID,
            "generation": state.generation,
            "participants": state.participants.map(participant),
            "grants": state.grants.map(grants),
            "stats": [
                "state": name(state.stats.state),
                "transport": state.stats.transport?.rawValue,
                "generation": state.stats.generation,
                "quality": state.stats.quality.rawValue,
                "playedMs": state.stats.playedMs,
                "underruns": state.stats.underruns,
            ] as Message,
            "audio": [
                "canPublish": state.audio.canPublish,
                "isMuted": state.audio.isMuted,
                "isOutputMuted": state.audio.isOutputMuted,
                "route": state.audio.route.rawValue,
                "inputDevices": state.audio.inputDevices.map(device),
                "outputDevices": state.audio.outputDevices.map(device),
                "levels": levels(state.audio.levels),
                "mutedParticipants": Array(state.audio.mutedParticipants),
            ] as Message,
        ]
    }

    static func event(_ event: CallEvent) -> Message {
        switch event {
        case let .stateChanged(from, to):
            return ["type": "stateChanged", "from": name(from), "to": name(to)]
        case let .attached(info):
            return [
                "type": "attached",
                "sessionId": info.sessionID,
                "selfParticipantId": info.selfParticipantID,
                "epoch": info.epoch,
                "startedAtUnix": info.startedAtUnix,
                "e2eeEnabled": info.e2eeEnabled,
                "generation": info.generation,
                "url": info.url,
                "transport": info.transport.rawValue,
                "mediaCapable": info.mediaCapable,
            ]
        case let .callState(state):
            return [
                "type": "callState",
                "state": [
                    "epoch": state.epoch,
                    "version": state.version,
                    "truncated": state.truncated,
                    "total": state.total,
                    "anonymous": state.anonymous,
                    "pins": state.pins,
                    "participants": state.participants.map(participant),
                ] as Message,
            ]
        case let .grantsChanged(grants):
            return ["type": "grantsChanged", "grants": self.grants(grants)]
        case let .remoteMuted(mute):
            return ["type": "remoteMuted", "trackId": mute.trackID, "reason": mute.reason]
        case let .customEvent(name, data):
            return ["type": "customEvent", "name": name, "data": FlutterStandardTypedData(bytes: data)]
        case let .closed(code, reason):
            return ["type": "closed", "code": name(code), "reason": reason]
        case let .error(code, message):
            return ["type": "error", "code": code, "message": message]
        }
    }

    static func levels(_ levels: AudioLevels) -> Message {
        ["rx": Double(levels.rx), "tx": Double(levels.tx)]
    }

    static func error(_ error: Error) -> FlutterError {
        guard let error = error as? PiccoloError else {
            return FlutterError(code: "failed", message: error.localizedDescription, details: nil)
        }
        let code: String
        switch error {
        case .e2eeUnsupported: code = "e2ee_unsupported"
        case .initializationFailed: code = "initialization_failed"
        case .invalidArgument: code = "invalid_argument"
        case .invalidState: code = "invalid_state"
        case .closed: code = "closed"
        case .mediaUnavailable: code = "media_unavailable"
        case .datagramTooLarge: code = "datagram_too_large"
        case .transportFailed: code = "transport_failed"
        case .audioStartFailed: code = "audio_start_failed"
        case .micPermissionDenied: code = "mic_permission_denied"
        }
        return FlutterError(code: code, message: error.errorDescription, details: nil)
    }

    private static func auth(_ map: [String: Any], tokenProvider: @escaping TokenProvider) throws -> PiccoloAuth {
        switch map["type"] as? String {
        case "token":
            return .token(map["token"] as? String ?? "")
        case "json":
            return .json(try (map["fields"] as? [String: Any] ?? [:]).mapValues(json))
        default:
            return .provider { reason in await tokenProvider(reason) }
        }
    }

    private static func json(_ value: Any) throws -> PiccoloJSON {
        switch value {
        case is NSNull:
            return .null
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return .bool(number.boolValue) }
            return CFNumberIsFloatType(number) ? .double(number.doubleValue) : .int(number.intValue)
        case let string as String:
            return .string(string)
        case let array as [Any]:
            return .array(try array.map(json))
        case let object as [String: Any]:
            return .object(try object.mapValues(json))
        default:
            throw PiccoloError.invalidArgument("PiccoloAuth.json takes JSON values only")
        }
    }

    /// The first certificate of a PEM bundle. One that cannot be read fails the call, so that it
    /// never falls back to the system's roots.
    private static func certificate(_ pem: String) throws -> SecCertificate {
        let begin = "-----BEGIN CERTIFICATE-----"
        let end = "-----END CERTIFICATE-----"
        guard let start = pem.range(of: begin),
              let stop = pem.range(of: end, range: start.upperBound..<pem.endIndex),
              let der = Data(base64Encoded: String(pem[start.upperBound..<stop.lowerBound]), options: .ignoreUnknownCharacters),
              let certificate = SecCertificateCreateWithData(nil, der as CFData) else {
            throw PiccoloError.invalidArgument("caPem holds no certificate in PEM")
        }
        return certificate
    }

    private static func participant(_ participant: Participant) -> Message {
        [
            "participantId": participant.participantID,
            "backstage": participant.backstage,
            "userId": participant.userID,
            "sessionId": participant.sessionID,
            "tracks": participant.tracks.map(track),
            "metadata": participant.metadata.map { metadata -> Message in
                [
                    "name": metadata.name,
                    "image": metadata.image,
                    "roles": metadata.roles,
                    "joinedAtOffsetSeconds": metadata.joinedAtOffsetSeconds,
                    "custom": metadata.custom.map(FlutterStandardTypedData.init(bytes:)),
                ]
            },
        ]
    }

    private static func track(_ track: Track) -> Message {
        [
            "trackId": track.trackID,
            "trackType": name(track.trackType),
            "muted": track.muted,
            "paused": track.paused,
            "encodings": track.encodings.map { encoding -> Message in
                [
                    "codec": name(encoding.codec),
                    "payloadType": encoding.payloadType,
                    "rtxPayloadType": encoding.rtxPayloadType,
                    "redPayloadType": encoding.redPayloadType,
                    "clockRate": encoding.clockRate,
                    "channels": encoding.channels,
                    "dtx": encoding.dtx,
                    "fmtp": encoding.fmtp,
                ]
            },
            "layers": track.layers.map { layer -> Message in
                [
                    "ssrc": layer.ssrc,
                    "rtxSsrc": layer.rtxSSRC,
                    "rid": layer.rid,
                    "width": layer.width,
                    "height": layer.height,
                    "fps": layer.fps,
                    "maxBitrateBps": layer.maxBitrateBps,
                    "inactive": layer.inactive,
                ]
            },
        ]
    }

    private static func grants(_ grants: CallGrants) -> Message {
        [
            "canPublishAudio": grants.canPublishAudio,
            "canPublishVideo": grants.canPublishVideo,
            "canScreenshare": grants.canScreenshare,
        ]
    }

    private static func device(_ device: AudioDevice) -> Message {
        ["id": device.id, "name": device.name, "kind": device.kind.rawValue, "route": device.route.rawValue]
    }

    private static func transportMode(_ name: String?) -> TransportMode {
        switch name {
        case "quic": return .quic
        case "tcp": return .tcp
        case "ws": return .ws
        default: return .auto
        }
    }

    /// An enumeration case by its name, which is the name Dart has for it.
    private static func name<T>(_ value: T) -> String {
        String(describing: value)
    }

    private static func bool(_ value: Any?, default fallback: Bool) -> Bool {
        (value as? NSNumber)?.boolValue ?? fallback
    }

    private static func uint32(_ value: Any?, default fallback: UInt32) -> UInt32 {
        (value as? NSNumber).map { UInt32(clamping: $0.int64Value) } ?? fallback
    }
}
