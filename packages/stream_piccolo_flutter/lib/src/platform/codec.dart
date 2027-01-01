import 'dart:typed_data';

import '../piccolo_config.dart';
import '../piccolo_types.dart';

/// What the method channel carries: maps in, maps out.
typedef WireMap = Map<Object?, Object?>;

/// The call's state before the platform has said anything.
PiccoloCallState initialState(PiccoloCallConfig config) => PiccoloCallState(
  connection: ConnectionState.idle,
  sessionId: '',
  selfParticipantId: 0,
  generation: 0,
  stats: initialStats,
  audio: AudioState(
    canPublish: false,
    isMuted: config.audio.startMuted,
    isOutputMuted: config.audio.startOutputMuted,
    route: AudioRoute.unknown,
  ),
);

/// [config] for the platform, without the token provider, which stays in Dart.
Map<String, Object?> encodeConfig(PiccoloCallConfig config) => {
  'url': config.url,
  'callCid': config.callCid,
  'auth': switch (config.auth) {
    PiccoloTokenAuth(:final token) => {'type': 'token', 'token': token},
    PiccoloJsonAuth(:final fields) => {'type': 'json', 'fields': fields},
    PiccoloProviderAuth() => {'type': 'provider'},
  },
  'caPem': config.caPem,
  'includeMetadata': config.includeMetadata,
  'watchNetwork': config.watchNetwork,
  'autoSubscribe': config.autoSubscribe.name,
  'maxRetries': config.maxRetries,
  'allowCrossHostMigrate': config.allowCrossHostMigrate,
  'transportMode': config.transportMode.name,
  'reconnectBackoffMs': config.reconnectBackoff.inMilliseconds,
  'maxBackoffMs': config.maxBackoff.inMilliseconds,
  'attachTimeoutMs': config.attachTimeout.inMilliseconds,
  'tokenTimeoutMs': config.tokenTimeout.inMilliseconds,
  'requireMediaCapable': config.requireMediaCapable,
  'statsIntervalMs': config.statsInterval?.inMilliseconds,
  'unifiedSessionId': config.unifiedSessionId,
  'audio': {
    'red': config.audio.red,
    'rtx': config.audio.rtx,
    'dtx': config.audio.dtx,
    'startMuted': config.audio.startMuted,
    'startOutputMuted': config.audio.startOutputMuted,
    'echoCancellation': config.audio.echoCancellation,
    'managesAudioSession': config.audio.managesAudioSession,
    'autoPublishWhenGranted': config.audio.autoPublishWhenGranted,
    'publish': config.audio.publish,
    'bitrate': config.audio.bitrate,
    'defaultRoute': config.audio.defaultRoute.name,
    'voiceProcessing': config.audio.voiceProcessing,
    'manageAudioFocus': config.audio.manageAudioFocus,
  },
};

/// A state snapshot from the platform.
PiccoloCallState decodeState(WireMap map) => PiccoloCallState(
  connection: _connection(map['connection']),
  transport: _transport(map['transport']),
  sessionId: _string(map['sessionId']),
  selfParticipantId: _int(map['selfParticipantId']),
  generation: _int(map['generation']),
  participants: _list(map['participants'], _participant),
  grants: _maybe(map['grants'], _grants),
  stats: _maybe(map['stats'], _stats) ?? initialStats,
  audio: _maybe(map['audio'], _audio) ?? initialAudio,
);

/// The stats of a state the platform sent none for.
const initialStats = CallStats(
  state: ConnectionState.idle,
  generation: 0,
  quality: ConnectionQuality.unknown,
);

/// The audio of a state the platform sent none for.
const initialAudio = AudioState(
  canPublish: false,
  isMuted: false,
  isOutputMuted: false,
  route: AudioRoute.unknown,
);

/// An event from the platform, or null for a kind this version does not know.
CallEvent? decodeEvent(WireMap map) => switch (map['type']) {
  'stateChanged' => StateChangedEvent(from: _connection(map['from']), to: _connection(map['to'])),
  'attached' => AttachedEvent(
    sessionId: _string(map['sessionId']),
    selfParticipantId: _int(map['selfParticipantId']),
    epoch: _int(map['epoch']),
    startedAtUnix: _int(map['startedAtUnix']),
    e2eeEnabled: _bool(map['e2eeEnabled']),
    generation: _int(map['generation']),
    url: _string(map['url']),
    transport: _transport(map['transport']) ?? TransportKind.ws,
    mediaCapable: _bool(map['mediaCapable']),
  ),
  'callState' => CallStateEvent(_maybe(map['state'], _callState) ?? _callState(const {})),
  'grantsChanged' => GrantsChangedEvent(_maybe(map['grants'], _grants) ?? _grants(const {})),
  'remoteMuted' => RemoteMutedEvent(
    RemoteMute(trackId: _int(map['trackId']), reason: _int(map['reason'])),
  ),
  'customEvent' => CustomEvent(name: _string(map['name']), data: _bytes(map['data'])),
  'closed' => ClosedEvent(
    code: _enum(CloseCode.values, map['code'], CloseCode.unspecified),
    reason: _string(map['reason']),
  ),
  'error' => ErrorEvent(code: _string(map['code']), message: _string(map['message'])),
  _ => null,
};

/// Audio levels from the platform.
AudioLevels decodeLevels(WireMap map) =>
    AudioLevels(rx: _double(map['rx']), tx: _double(map['tx']));

CallState _callState(WireMap map) => CallState(
  epoch: _int(map['epoch']),
  version: _int(map['version']),
  truncated: _bool(map['truncated']),
  total: _int(map['total']),
  anonymous: _int(map['anonymous']),
  pins: [for (final pin in map['pins'] as List<Object?>? ?? const []) _int(pin)],
  participants: _list(map['participants'], _participant),
);

Participant _participant(WireMap map) => Participant(
  participantId: _int(map['participantId']),
  backstage: _bool(map['backstage']),
  userId: _string(map['userId']),
  sessionId: _string(map['sessionId']),
  tracks: _list(map['tracks'], _track),
  metadata: _maybe(map['metadata'], _metadata),
);

ParticipantMetadata _metadata(WireMap map) => ParticipantMetadata(
  name: _string(map['name']),
  image: _string(map['image']),
  roles: [for (final role in map['roles'] as List<Object?>? ?? const []) _string(role)],
  joinedAtOffsetSeconds: _int(map['joinedAtOffsetSeconds']),
  custom: _bytes(map['custom']),
);

Track _track(WireMap map) => Track(
  trackId: _int(map['trackId']),
  trackType: _enum(TrackType.values, map['trackType'], TrackType.unspecified),
  muted: _bool(map['muted']),
  paused: _bool(map['paused']),
  encodings: _list(map['encodings'], _encoding),
  layers: _list(map['layers'], _layer),
);

TrackEncoding _encoding(WireMap map) => TrackEncoding(
  codec: _enum(CodecId.values, map['codec'], CodecId.unspecified),
  payloadType: _int(map['payloadType']),
  rtxPayloadType: _int(map['rtxPayloadType']),
  redPayloadType: _int(map['redPayloadType']),
  clockRate: _int(map['clockRate']),
  channels: _int(map['channels']),
  dtx: _bool(map['dtx']),
  fmtp: map['fmtp'] as String?,
);

TrackLayer _layer(WireMap map) => TrackLayer(
  ssrc: _int(map['ssrc']),
  rtxSsrc: _int(map['rtxSsrc']),
  rid: map['rid'] as String?,
  width: _int(map['width']),
  height: _int(map['height']),
  fps: _int(map['fps']),
  maxBitrateBps: _int(map['maxBitrateBps']),
  inactive: _bool(map['inactive']),
);

CallGrants _grants(WireMap map) => CallGrants(
  canPublishAudio: _bool(map['canPublishAudio']),
  canPublishVideo: _bool(map['canPublishVideo']),
  canScreenshare: _bool(map['canScreenshare']),
);

CallStats _stats(WireMap map) => CallStats(
  state: _connection(map['state']),
  transport: _transport(map['transport']),
  generation: _int(map['generation']),
  quality: _enum(ConnectionQuality.values, map['quality'], ConnectionQuality.unknown),
  playedMs: map['playedMs'] as int?,
  underruns: map['underruns'] as int?,
);

AudioState _audio(WireMap map) => AudioState(
  canPublish: _bool(map['canPublish']),
  isMuted: _bool(map['isMuted']),
  isOutputMuted: _bool(map['isOutputMuted']),
  route: _route(map['route']),
  inputDevices: _list(map['inputDevices'], _device),
  outputDevices: _list(map['outputDevices'], _device),
  levels: _maybe(map['levels'], decodeLevels) ?? AudioLevels.zero,
  mutedParticipants: {
    for (final id in map['mutedParticipants'] as List<Object?>? ?? const []) _string(id),
  },
);

AudioDevice _device(WireMap map) => AudioDevice(
  id: _string(map['id']),
  name: _string(map['name']),
  kind: _enum(AudioDeviceKind.values, map['kind'], AudioDeviceKind.output),
  route: _route(map['route']),
);

ConnectionState _connection(Object? name) =>
    _enum(ConnectionState.values, name, ConnectionState.closed);

AudioRoute _route(Object? name) => _enum(AudioRoute.values, name, AudioRoute.unknown);

TransportKind? _transport(Object? name) {
  for (final kind in TransportKind.values) {
    if (kind.name == name) return kind;
  }
  return null;
}

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

List<T> _list<T>(Object? list, T Function(WireMap) decode) => [
  for (final item in list as List<Object?>? ?? const [])
    if (item is WireMap) decode(item),
];

T? _maybe<T>(Object? map, T Function(WireMap) decode) => map is WireMap ? decode(map) : null;

String _string(Object? value) => value as String? ?? '';

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

double _double(Object? value) => (value as num?)?.toDouble() ?? 0;

bool _bool(Object? value) => value as bool? ?? false;

Uint8List _bytes(Object? value) => value as Uint8List? ?? Uint8List(0);
