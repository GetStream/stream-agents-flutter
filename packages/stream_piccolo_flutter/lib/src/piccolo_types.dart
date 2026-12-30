import 'package:flutter/foundation.dart';

/// Where a call's connection to the SFU stands.
enum ConnectionState {
  /// Not joined yet.
  idle,

  /// Joining.
  connecting,

  /// Joined, with media flowing where the transport allows it.
  attached,

  /// Moving to another connection while the current one keeps the call going.
  handover,

  /// The connection was lost and the call is getting it back.
  reconnecting,

  /// The call ended. It cannot be joined again.
  closed,
}

/// The transport a call runs on.
enum TransportKind {
  /// QUIC datagrams.
  quic,

  /// TLS over TCP.
  tcp,

  /// WebSocket.
  ws,
}

/// How good the connection is, as the platform SDK estimates it.
enum ConnectionQuality {
  /// No trouble.
  excellent,

  /// Minor trouble.
  good,

  /// Noticeable trouble.
  fair,

  /// The call is handing over, reconnecting or losing audio.
  poor,

  /// Not known, as before a call is attached.
  unknown,
}

/// Why a call closed.
enum CloseCode {
  /// No reason given, or one this version does not know.
  unspecified,

  /// This participant left.
  leave,

  /// The session was taken over by another connection.
  replaced,

  /// A moderator removed this participant.
  kicked,

  /// The call ended for everyone.
  callEnded,

  /// The SFU node is shutting down.
  drain,

  /// The session could not be resumed in time.
  resumeExpired,

  /// The token was rejected.
  unauthorized,

  /// The token does not allow this call.
  forbidden,

  /// The call has no room left.
  callFull,

  /// The call needs end-to-end encryption, which is not supported.
  e2eeRequired,

  /// A newer connection of this session took over.
  staleGeneration,

  /// The SFU rejected a malformed request.
  invalid,

  /// The SFU cannot serve the call.
  unavailable,
}

/// What a track carries.
enum TrackType {
  /// Not said, or a kind this version does not know.
  unspecified,

  /// A microphone.
  audio,

  /// A camera.
  video,

  /// A shared screen.
  screenShare,

  /// The audio of a shared screen.
  screenShareAudio,
}

/// A codec of a track.
enum CodecId {
  /// Not said, or a codec this version does not know.
  unspecified,

  /// Opus.
  opus,

  /// VP8.
  vp8,

  /// H.264.
  h264,

  /// VP9.
  vp9,

  /// AV1.
  av1,

  /// G.711 mu-law.
  pcmu,

  /// G.711 A-law.
  pcma,
}

/// Where a call's audio plays.
enum AudioRoute {
  /// The loudspeaker.
  speaker,

  /// The earpiece.
  earpiece,

  /// A Bluetooth device.
  bluetooth,

  /// A wired headset.
  wired,

  /// Not known.
  unknown,
}

/// Whether an [AudioDevice] captures or plays.
enum AudioDeviceKind {
  /// A microphone.
  input,

  /// A speaker or headset.
  output,
}

/// An audio device a call can use.
@immutable
class AudioDevice {
  /// Creates an audio device.
  const AudioDevice({
    required this.id,
    required this.name,
    required this.kind,
    required this.route,
  });

  /// What [PiccoloAudioController.setInputDevice] and `setOutputDevice` take.
  final String id;

  /// The name to show.
  final String name;

  /// Whether it captures or plays.
  final AudioDeviceKind kind;

  /// The route it belongs to.
  final AudioRoute route;

  @override
  bool operator ==(Object other) =>
      other is AudioDevice &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.route == route;

  @override
  int get hashCode => Object.hash(id, name, kind, route);

  @override
  String toString() => 'AudioDevice($id, $name, ${kind.name}, ${route.name})';
}

/// How loud the call's audio is, as a root mean square between 0 and 1.
@immutable
class AudioLevels {
  /// Creates audio levels.
  const AudioLevels({required this.rx, required this.tx});

  /// Silence both ways.
  static const zero = AudioLevels(rx: 0, tx: 0);

  /// The level of what is played.
  final double rx;

  /// The level of the microphone.
  final double tx;

  @override
  bool operator ==(Object other) => other is AudioLevels && other.rx == rx && other.tx == tx;

  @override
  int get hashCode => Object.hash(rx, tx);

  @override
  String toString() => 'AudioLevels(rx: $rx, tx: $tx)';
}

/// The audio side of a [PiccoloCallState].
@immutable
class AudioState {
  /// Creates an audio state.
  const AudioState({
    required this.canPublish,
    required this.isMuted,
    required this.isOutputMuted,
    required this.route,
    this.inputDevices = const [],
    this.outputDevices = const [],
    this.levels = AudioLevels.zero,
    this.mutedParticipants = const {},
  });

  /// Whether the SFU allows this participant to send audio.
  final bool canPublish;

  /// Whether the microphone is muted.
  final bool isMuted;

  /// Whether playback is muted.
  final bool isOutputMuted;

  /// Where audio plays.
  final AudioRoute route;

  /// The microphones to choose from.
  final List<AudioDevice> inputDevices;

  /// The outputs to choose from.
  final List<AudioDevice> outputDevices;

  /// The levels when this state was taken.
  final AudioLevels levels;

  /// The session ids of the participants muted on this device only.
  final Set<String> mutedParticipants;

  @override
  bool operator ==(Object other) =>
      other is AudioState &&
      other.canPublish == canPublish &&
      other.isMuted == isMuted &&
      other.isOutputMuted == isOutputMuted &&
      other.route == route &&
      listEquals(other.inputDevices, inputDevices) &&
      listEquals(other.outputDevices, outputDevices) &&
      other.levels == levels &&
      setEquals(other.mutedParticipants, mutedParticipants);

  @override
  int get hashCode => Object.hash(
    canPublish,
    isMuted,
    isOutputMuted,
    route,
    Object.hashAll(inputDevices),
    Object.hashAll(outputDevices),
    levels,
    Object.hashAllUnordered(mutedParticipants),
  );
}

/// One encoding of a [Track].
@immutable
class TrackEncoding {
  /// Creates a track encoding.
  const TrackEncoding({
    required this.codec,
    required this.payloadType,
    required this.rtxPayloadType,
    required this.redPayloadType,
    required this.clockRate,
    required this.channels,
    required this.dtx,
    this.fmtp,
  });

  /// The codec.
  final CodecId codec;

  /// The RTP payload type.
  final int payloadType;

  /// The RTP payload type of retransmissions, or 0 without them.
  final int rtxPayloadType;

  /// The RTP payload type of redundant audio, or 0 without it.
  final int redPayloadType;

  /// The RTP clock rate.
  final int clockRate;

  /// The number of audio channels.
  final int channels;

  /// Whether silence is not sent.
  final bool dtx;

  /// The codec's format parameters.
  final String? fmtp;

  @override
  bool operator ==(Object other) =>
      other is TrackEncoding &&
      other.codec == codec &&
      other.payloadType == payloadType &&
      other.rtxPayloadType == rtxPayloadType &&
      other.redPayloadType == redPayloadType &&
      other.clockRate == clockRate &&
      other.channels == channels &&
      other.dtx == dtx &&
      other.fmtp == fmtp;

  @override
  int get hashCode => Object.hash(
    codec,
    payloadType,
    rtxPayloadType,
    redPayloadType,
    clockRate,
    channels,
    dtx,
    fmtp,
  );
}

/// One RTP layer of a [Track].
@immutable
class TrackLayer {
  /// Creates a track layer.
  const TrackLayer({
    required this.ssrc,
    required this.rtxSsrc,
    required this.width,
    required this.height,
    required this.fps,
    required this.maxBitrateBps,
    required this.inactive,
    this.rid,
  });

  /// The RTP stream.
  final int ssrc;

  /// The RTP stream of retransmissions, or 0 without them.
  final int rtxSsrc;

  /// The layer's name.
  final String? rid;

  /// The width of a video layer.
  final int width;

  /// The height of a video layer.
  final int height;

  /// The frame rate of a video layer.
  final int fps;

  /// The most the layer sends, in bits per second.
  final int maxBitrateBps;

  /// Whether the layer is not being sent.
  final bool inactive;

  @override
  bool operator ==(Object other) =>
      other is TrackLayer &&
      other.ssrc == ssrc &&
      other.rtxSsrc == rtxSsrc &&
      other.rid == rid &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.maxBitrateBps == maxBitrateBps &&
      other.inactive == inactive;

  @override
  int get hashCode => Object.hash(ssrc, rtxSsrc, rid, width, height, fps, maxBitrateBps, inactive);
}

/// A track a participant publishes.
@immutable
class Track {
  /// Creates a track.
  const Track({
    required this.trackId,
    required this.trackType,
    required this.muted,
    required this.paused,
    this.encodings = const [],
    this.layers = const [],
  });

  /// The track's id within its participant.
  final int trackId;

  /// What the track carries.
  final TrackType trackType;

  /// Whether its publisher muted it.
  final bool muted;

  /// Whether it is paused.
  final bool paused;

  /// Its encodings.
  final List<TrackEncoding> encodings;

  /// Its RTP layers.
  final List<TrackLayer> layers;

  @override
  bool operator ==(Object other) =>
      other is Track &&
      other.trackId == trackId &&
      other.trackType == trackType &&
      other.muted == muted &&
      other.paused == paused &&
      listEquals(other.encodings, encodings) &&
      listEquals(other.layers, layers);

  @override
  int get hashCode => Object.hash(
    trackId,
    trackType,
    muted,
    paused,
    Object.hashAll(encodings),
    Object.hashAll(layers),
  );
}

/// What a participant's token says about them.
@immutable
class ParticipantMetadata {
  /// Creates participant metadata.
  ParticipantMetadata({
    required this.name,
    required this.image,
    required this.joinedAtOffsetSeconds,
    this.roles = const [],
    Uint8List? custom,
  }) : custom = custom ?? Uint8List(0);

  /// The name to show.
  final String name;

  /// The address of a picture.
  final String image;

  /// The participant's roles in the call.
  final List<String> roles;

  /// When the participant joined, in seconds after the call started.
  final int joinedAtOffsetSeconds;

  /// The application's own data, empty without any.
  final Uint8List custom;

  @override
  bool operator ==(Object other) =>
      other is ParticipantMetadata &&
      other.name == name &&
      other.image == image &&
      listEquals(other.roles, roles) &&
      other.joinedAtOffsetSeconds == joinedAtOffsetSeconds &&
      listEquals(other.custom, custom);

  @override
  int get hashCode => Object.hash(
    name,
    image,
    Object.hashAll(roles),
    joinedAtOffsetSeconds,
    Object.hashAll(custom),
  );
}

/// Someone in a call.
@immutable
class Participant {
  /// Creates a participant.
  const Participant({
    required this.participantId,
    required this.userId,
    required this.sessionId,
    this.backstage = false,
    this.tracks = const [],
    this.metadata,
  });

  /// The participant's id, which changes when the call moves to another node.
  final int participantId;

  /// Whether the participant is backstage, where the audience does not hear them.
  final bool backstage;

  /// The user this participant is.
  final String userId;

  /// The participant's id for as long as they are in the call.
  final String sessionId;

  /// What the participant publishes.
  final List<Track> tracks;

  /// What the participant's token says about them, when the call asked for it.
  final ParticipantMetadata? metadata;

  @override
  bool operator ==(Object other) =>
      other is Participant &&
      other.participantId == participantId &&
      other.backstage == backstage &&
      other.userId == userId &&
      other.sessionId == sessionId &&
      listEquals(other.tracks, tracks) &&
      other.metadata == metadata;

  @override
  int get hashCode =>
      Object.hash(participantId, backstage, userId, sessionId, Object.hashAll(tracks), metadata);

  @override
  String toString() => 'Participant($participantId, $userId, $sessionId)';
}

/// The call as the SFU describes it.
@immutable
class CallState {
  /// Creates a call state.
  const CallState({
    required this.epoch,
    required this.version,
    required this.truncated,
    required this.total,
    required this.anonymous,
    this.pins = const [],
    this.participants = const [],
  });

  /// Which run of the call on a node this is.
  final int epoch;

  /// The version of the state within its [epoch].
  final int version;

  /// Whether [participants] leaves some out.
  final bool truncated;

  /// How many participants the call has.
  final int total;

  /// How many of them are anonymous.
  final int anonymous;

  /// The ids of the pinned participants.
  final List<int> pins;

  /// The participants.
  final List<Participant> participants;

  @override
  bool operator ==(Object other) =>
      other is CallState &&
      other.epoch == epoch &&
      other.version == version &&
      other.truncated == truncated &&
      other.total == total &&
      other.anonymous == anonymous &&
      listEquals(other.pins, pins) &&
      listEquals(other.participants, participants);

  @override
  int get hashCode => Object.hash(
    epoch,
    version,
    truncated,
    total,
    anonymous,
    Object.hashAll(pins),
    Object.hashAll(participants),
  );
}

/// What the SFU allows this participant to publish.
@immutable
class CallGrants {
  /// Creates call grants.
  const CallGrants({
    required this.canPublishAudio,
    required this.canPublishVideo,
    required this.canScreenshare,
  });

  /// Whether audio may be sent.
  final bool canPublishAudio;

  /// Whether video may be sent.
  final bool canPublishVideo;

  /// Whether a screen may be shared.
  final bool canScreenshare;

  @override
  bool operator ==(Object other) =>
      other is CallGrants &&
      other.canPublishAudio == canPublishAudio &&
      other.canPublishVideo == canPublishVideo &&
      other.canScreenshare == canScreenshare;

  @override
  int get hashCode => Object.hash(canPublishAudio, canPublishVideo, canScreenshare);

  @override
  String toString() =>
      'CallGrants(audio: $canPublishAudio, video: $canPublishVideo, screen: $canScreenshare)';
}

/// A mute the SFU put on one of this participant's tracks.
@immutable
class RemoteMute {
  /// Creates a remote mute.
  const RemoteMute({required this.trackId, required this.reason});

  /// The muted track, or 0 for all of them.
  final int trackId;

  /// The SFU's reason code.
  final int reason;

  @override
  bool operator ==(Object other) =>
      other is RemoteMute && other.trackId == trackId && other.reason == reason;

  @override
  int get hashCode => Object.hash(trackId, reason);
}

/// A call's connection at a glance.
@immutable
class CallStats {
  /// Creates call stats.
  const CallStats({
    required this.state,
    required this.generation,
    required this.quality,
    this.transport,
    this.playedMs,
    this.underruns,
  });

  /// Where the connection stands.
  final ConnectionState state;

  /// The transport in use, once attached.
  final TransportKind? transport;

  /// How many times the call has attached, counting handovers and reconnects.
  final int generation;

  /// The platform SDK's estimate of the connection.
  final ConnectionQuality quality;

  /// How much audio was played, in milliseconds. iOS only.
  final int? playedMs;

  /// How many times playback ran out of audio. iOS only.
  final int? underruns;

  @override
  bool operator ==(Object other) =>
      other is CallStats &&
      other.state == state &&
      other.transport == transport &&
      other.generation == generation &&
      other.quality == quality &&
      other.playedMs == playedMs &&
      other.underruns == underruns;

  @override
  int get hashCode => Object.hash(state, transport, generation, quality, playedMs, underruns);
}

/// Everything a [PiccoloCall] knows about itself at one moment.
@immutable
class PiccoloCallState {
  /// Creates a call state.
  const PiccoloCallState({
    required this.connection,
    required this.sessionId,
    required this.selfParticipantId,
    required this.generation,
    required this.stats,
    required this.audio,
    this.transport,
    this.participants = const [],
    this.grants,
  });

  /// Where the connection stands.
  final ConnectionState connection;

  /// The transport in use, once attached.
  final TransportKind? transport;

  /// This participant's session id, empty until attached.
  final String sessionId;

  /// This participant's id, 0 until attached.
  final int selfParticipantId;

  /// How many times the call has attached, counting handovers and reconnects.
  final int generation;

  /// Everyone in the call, this participant included.
  final List<Participant> participants;

  /// What the SFU allows this participant to publish, once it has said so.
  final CallGrants? grants;

  /// The connection at a glance.
  final CallStats stats;

  /// The audio side.
  final AudioState audio;

  @override
  bool operator ==(Object other) =>
      other is PiccoloCallState &&
      other.connection == connection &&
      other.transport == transport &&
      other.sessionId == sessionId &&
      other.selfParticipantId == selfParticipantId &&
      other.generation == generation &&
      listEquals(other.participants, participants) &&
      other.grants == grants &&
      other.stats == stats &&
      other.audio == audio;

  @override
  int get hashCode => Object.hash(
    connection,
    transport,
    sessionId,
    selfParticipantId,
    generation,
    Object.hashAll(participants),
    grants,
    stats,
    audio,
  );
}

/// Something that happened in a call.
@immutable
sealed class CallEvent {
  const CallEvent();
}

/// The connection went from one state to another.
final class StateChangedEvent extends CallEvent {
  /// Creates a state change.
  const StateChangedEvent({required this.from, required this.to});

  /// The state before.
  final ConnectionState from;

  /// The state now.
  final ConnectionState to;

  @override
  bool operator ==(Object other) =>
      other is StateChangedEvent && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'StateChangedEvent(${from.name} to ${to.name})';
}

/// The call attached to the SFU: on joining, and again after a handover or a reconnect.
final class AttachedEvent extends CallEvent {
  /// Creates an attach.
  const AttachedEvent({
    required this.sessionId,
    required this.selfParticipantId,
    required this.epoch,
    required this.startedAtUnix,
    required this.e2eeEnabled,
    required this.generation,
    required this.url,
    required this.transport,
    required this.mediaCapable,
  });

  /// This participant's session id.
  final String sessionId;

  /// This participant's id.
  final int selfParticipantId;

  /// Which run of the call on a node this is.
  final int epoch;

  /// When the call started, in seconds since 1970.
  final int startedAtUnix;

  /// Whether the call is end-to-end encrypted.
  final bool e2eeEnabled;

  /// How many times the call has attached, counting this one.
  final int generation;

  /// The address the call is attached to.
  final String url;

  /// The transport in use.
  final TransportKind transport;

  /// Whether audio can flow on [transport].
  final bool mediaCapable;

  @override
  bool operator ==(Object other) =>
      other is AttachedEvent &&
      other.sessionId == sessionId &&
      other.selfParticipantId == selfParticipantId &&
      other.epoch == epoch &&
      other.startedAtUnix == startedAtUnix &&
      other.e2eeEnabled == e2eeEnabled &&
      other.generation == generation &&
      other.url == url &&
      other.transport == transport &&
      other.mediaCapable == mediaCapable;

  @override
  int get hashCode => Object.hash(
    sessionId,
    selfParticipantId,
    epoch,
    startedAtUnix,
    e2eeEnabled,
    generation,
    url,
    transport,
    mediaCapable,
  );

  @override
  String toString() => 'AttachedEvent($sessionId, ${transport.name}, generation $generation, $url)';
}

/// The SFU's description of the call changed.
final class CallStateEvent extends CallEvent {
  /// Creates a call state update.
  const CallStateEvent(this.state);

  /// The call now.
  final CallState state;

  @override
  bool operator ==(Object other) => other is CallStateEvent && other.state == state;

  @override
  int get hashCode => state.hashCode;

  @override
  String toString() => 'CallStateEvent(${state.participants.length} participants)';
}

/// What this participant may publish changed.
final class GrantsChangedEvent extends CallEvent {
  /// Creates a grants change.
  const GrantsChangedEvent(this.grants);

  /// The grants now.
  final CallGrants grants;

  @override
  bool operator ==(Object other) => other is GrantsChangedEvent && other.grants == grants;

  @override
  int get hashCode => grants.hashCode;

  @override
  String toString() => 'GrantsChangedEvent($grants)';
}

/// The SFU muted one of this participant's tracks.
final class RemoteMutedEvent extends CallEvent {
  /// Creates a remote mute event.
  const RemoteMutedEvent(this.mute);

  /// The mute.
  final RemoteMute mute;

  @override
  bool operator ==(Object other) => other is RemoteMutedEvent && other.mute == mute;

  @override
  int get hashCode => mute.hashCode;

  @override
  String toString() => 'RemoteMutedEvent(track ${mute.trackId}, reason ${mute.reason})';
}

/// An application event from the call.
final class CustomEvent extends CallEvent {
  /// Creates a custom event.
  const CustomEvent({required this.name, required this.data});

  /// The event's name.
  final String name;

  /// The event's payload.
  final Uint8List data;

  @override
  bool operator ==(Object other) =>
      other is CustomEvent && other.name == name && listEquals(other.data, data);

  @override
  int get hashCode => Object.hash(name, Object.hashAll(data));

  @override
  String toString() => 'CustomEvent($name, ${data.length} bytes)';
}

/// The call ended.
final class ClosedEvent extends CallEvent {
  /// Creates a close.
  const ClosedEvent({required this.code, required this.reason});

  /// Why it ended.
  final CloseCode code;

  /// The reason as the platform SDK names it, which can be one [code] has no value for.
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is ClosedEvent && other.code == code && other.reason == reason;

  @override
  int get hashCode => Object.hash(code, reason);

  @override
  String toString() => 'ClosedEvent(${code.name}, $reason)';
}

/// Something went wrong in the call. It may go on.
final class ErrorEvent extends CallEvent {
  /// Creates an error event.
  const ErrorEvent({required this.code, required this.message});

  /// The platform SDK's name for the error.
  final String code;

  /// What happened.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ErrorEvent && other.code == code && other.message == message;

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'ErrorEvent($code, $message)';
}

/// What a [PiccoloCall] throws when the platform SDK refuses or fails.
@immutable
class PiccoloException implements Exception {
  /// Creates an exception.
  const PiccoloException(this.code, [this.message]);

  /// The platform's name for the failure.
  final String code;

  /// What happened.
  final String? message;

  @override
  String toString() =>
      message == null ? 'PiccoloException($code)' : 'PiccoloException($code): $message';
}
