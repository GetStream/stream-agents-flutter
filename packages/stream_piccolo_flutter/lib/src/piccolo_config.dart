import 'dart:async';

import 'package:flutter/foundation.dart';

import 'piccolo_types.dart';

/// Answers the SDK's request for a join token.
///
/// On iOS [reason] says why it asks: `join` when joining, `reconnect_join` or `handover_join`
/// later. It is null on Android, which does not say.
///
/// A null answer, or an error, leaves the request without a token. Android then closes the call
/// as unauthorized. So does iOS when joining, while its reconnect tries again and its handover is
/// given up.
typedef PiccoloTokenProvider = FutureOr<String?> Function(String? reason);

/// How a [PiccoloCall] proves who joins.
@immutable
sealed class PiccoloAuth {
  const PiccoloAuth();

  /// A join token, such as a JWT.
  const factory PiccoloAuth.token(String token) = PiccoloTokenAuth;

  /// A JSON object sent as the token, for an SFU that takes one.
  const factory PiccoloAuth.json(Map<String, Object?> fields) = PiccoloJsonAuth;

  /// A callback the SDK asks for a token when it joins, and again when it needs a fresh one.
  const factory PiccoloAuth.provider(PiccoloTokenProvider fetch) = PiccoloProviderAuth;
}

/// A [PiccoloAuth] with one token.
final class PiccoloTokenAuth extends PiccoloAuth {
  /// Creates an auth with [token].
  const PiccoloTokenAuth(this.token);

  /// The join token.
  final String token;
}

/// A [PiccoloAuth] with a JSON object in place of a token.
final class PiccoloJsonAuth extends PiccoloAuth {
  /// Creates an auth with [fields].
  const PiccoloJsonAuth(this.fields);

  /// The object, with JSON values only.
  final Map<String, Object?> fields;
}

/// A [PiccoloAuth] that asks a callback for tokens.
final class PiccoloProviderAuth extends PiccoloAuth {
  /// Creates an auth that asks [fetch].
  const PiccoloProviderAuth(this.fetch);

  /// What the SDK asks for a token.
  final PiccoloTokenProvider fetch;
}

/// Which participants a call listens to by itself.
enum AutoSubscribePolicy {
  /// Everyone who is not muted on this device.
  all,

  /// Nobody.
  none,
}

/// The transports a call may use.
enum TransportMode {
  /// QUIC, falling back to TCP and then WebSocket.
  auto,

  /// QUIC only.
  quic,

  /// TLS over TCP only.
  tcp,

  /// WebSocket only.
  ws,
}

/// The audio settings of a [PiccoloCallConfig].
@immutable
class PiccoloAudioConfig {
  /// Creates an audio configuration.
  const PiccoloAudioConfig({
    this.red = true,
    this.rtx = true,
    this.dtx = true,
    this.startMuted = false,
    this.startOutputMuted = false,
    this.echoCancellation = true,
    this.managesAudioSession = true,
    this.autoPublishWhenGranted = true,
    this.publish = true,
    this.bitrate = 32000,
    this.defaultRoute = AudioRoute.speaker,
    this.voiceProcessing = true,
    this.manageAudioFocus = true,
  });

  /// Whether audio is sent with redundancy, to survive packet loss.
  final bool red;

  /// Whether lost packets are sent again.
  final bool rtx;

  /// Whether silence is not sent.
  final bool dtx;

  /// Whether the microphone starts muted.
  final bool startMuted;

  /// Whether playback starts muted.
  final bool startOutputMuted;

  /// Whether echo cancellation is on.
  final bool echoCancellation;

  /// Whether the SDK configures and activates the audio session. iOS only.
  final bool managesAudioSession;

  /// Whether the microphone starts being sent once the SFU allows it. iOS only.
  final bool autoPublishWhenGranted;

  /// Whether this participant sends audio at all. Android only.
  final bool publish;

  /// The audio bitrate in bits per second. Android only.
  final int bitrate;

  /// Where audio plays until a headset or [PiccoloAudioController.setRoute] says otherwise.
  /// Android only.
  final AudioRoute defaultRoute;

  /// Whether the microphone is captured as voice, with the device's echo cancellation and noise
  /// suppression. Android only.
  final bool voiceProcessing;

  /// Whether the SDK takes audio focus and sets the audio mode. Android only.
  final bool manageAudioFocus;
}

/// What a [PiccoloCall] joins and how.
@immutable
class PiccoloCallConfig {
  /// Creates a call configuration.
  const PiccoloCallConfig({
    required this.url,
    required this.callCid,
    required this.auth,
    this.caPem,
    this.includeMetadata = true,
    this.watchNetwork = true,
    this.autoSubscribe = AutoSubscribePolicy.all,
    this.maxRetries = 0,
    this.allowCrossHostMigrate = false,
    this.audio = const PiccoloAudioConfig(),
    this.transportMode = TransportMode.auto,
    this.reconnectBackoff = const Duration(milliseconds: 100),
    this.maxBackoff = const Duration(seconds: 5),
    this.attachTimeout = const Duration(seconds: 10),
    this.tokenTimeout = const Duration(seconds: 10),
    this.requireMediaCapable = false,
    this.statsInterval = const Duration(seconds: 1),
    this.unifiedSessionId = '',
  });

  /// The SFU's address, such as `sfu.example.com:443`.
  final String url;

  /// The call to join, such as `default:call-1`.
  final String callCid;

  /// How the call proves who joins.
  final PiccoloAuth auth;

  /// Root certificates in PEM to trust in place of the system's, for an SFU with its own
  /// authority. Android trusts all of them, iOS the first.
  final String? caPem;

  /// Whether the SFU sends each participant's [ParticipantMetadata].
  final bool includeMetadata;

  /// Whether the call follows the device's network, to move to a new one when it changes.
  final bool watchNetwork;

  /// Which participants the call listens to by itself.
  final AutoSubscribePolicy autoSubscribe;

  /// How many times joining or reconnecting is tried again, or 0 for no limit.
  final int maxRetries;

  /// Whether the SFU may move the call to another host than [url].
  final bool allowCrossHostMigrate;

  /// The audio settings.
  final PiccoloAudioConfig audio;

  /// The transports the call may use. iOS only.
  final TransportMode transportMode;

  /// How long the first reconnect waits. iOS only.
  final Duration reconnectBackoff;

  /// The longest a reconnect waits. iOS only.
  final Duration maxBackoff;

  /// How long joining may take. iOS only.
  final Duration attachTimeout;

  /// How long the SDK waits for a token. iOS only.
  final Duration tokenTimeout;

  /// Whether joining fails on a transport that carries no audio. iOS only.
  final bool requireMediaCapable;

  /// How often the call reports its audio statistics to the SFU, or null for never. iOS only.
  final Duration? statsInterval;

  /// The unified session id the call joins with, or empty for none. Android only.
  final String unifiedSessionId;
}
