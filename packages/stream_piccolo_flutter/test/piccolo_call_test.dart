import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_piccolo_flutter/src/platform/method_channel_piccolo.dart';
import 'package:stream_piccolo_flutter/src/platform/piccolo_platform.dart';
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';

import 'fake_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNative native;

  setUp(() {
    native = FakeNative();
    PiccoloPlatform.instance = MethodChannelPiccolo();
  });

  PiccoloCall newCall({PiccoloAuth auth = const PiccoloAuth.token('jwt')}) => PiccoloCall(
    PiccoloCallConfig(url: 'sfu.example.com:443', callCid: 'default:call-1', auth: auth),
  );

  test('the platform gets every field of the configuration', () async {
    final call = PiccoloCall(
      const PiccoloCallConfig(
        url: 'sfu.example.com:443',
        callCid: 'default:call-1',
        auth: PiccoloAuth.json({
          'user_id': 'ada',
          'roles': ['host'],
        }),
        caPem: '-----BEGIN CERTIFICATE-----',
        includeMetadata: false,
        watchNetwork: false,
        autoSubscribe: AutoSubscribePolicy.none,
        maxRetries: 3,
        allowCrossHostMigrate: true,
        audio: PiccoloAudioConfig(
          red: false,
          rtx: false,
          dtx: false,
          startMuted: true,
          startOutputMuted: true,
          echoCancellation: false,
          managesAudioSession: false,
          autoPublishWhenGranted: false,
          publish: false,
          bitrate: 24000,
          defaultRoute: AudioRoute.earpiece,
          voiceProcessing: false,
          manageAudioFocus: false,
        ),
        transportMode: TransportMode.tcp,
        reconnectBackoff: Duration(milliseconds: 250),
        maxBackoff: Duration(seconds: 8),
        attachTimeout: Duration(seconds: 4),
        tokenTimeout: Duration(seconds: 6),
        requireMediaCapable: true,
        statsInterval: null,
        unifiedSessionId: 'unified-1',
      ),
    );
    await call.join();

    expect(native.argumentsOf('create'), {
      'callId': 1,
      'config': {
        'url': 'sfu.example.com:443',
        'callCid': 'default:call-1',
        'auth': {
          'type': 'json',
          'fields': {
            'user_id': 'ada',
            'roles': ['host'],
          },
        },
        'caPem': '-----BEGIN CERTIFICATE-----',
        'includeMetadata': false,
        'watchNetwork': false,
        'autoSubscribe': 'none',
        'maxRetries': 3,
        'allowCrossHostMigrate': true,
        'transportMode': 'tcp',
        'reconnectBackoffMs': 250,
        'maxBackoffMs': 8000,
        'attachTimeoutMs': 4000,
        'tokenTimeoutMs': 6000,
        'requireMediaCapable': true,
        'statsIntervalMs': null,
        'unifiedSessionId': 'unified-1',
        'audio': {
          'red': false,
          'rtx': false,
          'dtx': false,
          'startMuted': true,
          'startOutputMuted': true,
          'echoCancellation': false,
          'managesAudioSession': false,
          'autoPublishWhenGranted': false,
          'publish': false,
          'bitrate': 24000,
          'defaultRoute': 'earpiece',
          'voiceProcessing': false,
          'manageAudioFocus': false,
        },
      },
    });
  });

  test(
    'the calls a hot restart left on the platform are closed before a new one is made',
    () async {
      await newCall().join();

      expect(native.calls.map((call) => call.method), ['reset', 'create', 'join']);
    },
  );

  test('a state from the platform becomes the state of the call', () async {
    final call = newCall();
    await call.join();
    final states = <PiccoloCallState>[];
    call.states.listen(states.add);

    native.emitState(1, {
      'connection': 'attached',
      'transport': 'quic',
      'sessionId': 'session-ada',
      'selfParticipantId': 7,
      'generation': 2,
      'participants': [
        {
          'participantId': 7,
          'backstage': false,
          'userId': 'ada',
          'sessionId': 'session-ada',
          'tracks': [
            {
              'trackId': 1,
              'trackType': 'audio',
              'muted': false,
              'paused': false,
              'encodings': [
                {
                  'codec': 'opus',
                  'payloadType': 111,
                  'rtxPayloadType': 112,
                  'redPayloadType': 63,
                  'clockRate': 48000,
                  'channels': 1,
                  'dtx': true,
                  'fmtp': 'useinbandfec=1',
                },
              ],
              'layers': [
                {
                  'ssrc': 4000000000,
                  'rtxSsrc': 12,
                  'rid': null,
                  'width': 0,
                  'height': 0,
                  'fps': 0,
                  'maxBitrateBps': 32000,
                  'inactive': false,
                },
              ],
            },
          ],
          'metadata': {
            'name': 'Ada',
            'image': 'https://example.com/ada.png',
            'roles': ['host'],
            'joinedAtOffsetSeconds': 3,
            'custom': Uint8List.fromList([1, 2]),
          },
        },
        {'participantId': 8, 'backstage': true, 'userId': 'aria', 'sessionId': 'session-aria'},
      ],
      'grants': {'canPublishAudio': true, 'canPublishVideo': false, 'canScreenshare': false},
      'stats': {
        'state': 'attached',
        'transport': 'quic',
        'generation': 2,
        'quality': 'good',
        'playedMs': 1200,
        'underruns': 1,
      },
      'audio': {
        'canPublish': true,
        'isMuted': false,
        'isOutputMuted': true,
        'route': 'bluetooth',
        'inputDevices': [
          {'id': 'mic', 'name': 'Microphone', 'kind': 'input', 'route': 'earpiece'},
        ],
        'outputDevices': [
          {'id': 'buds', 'name': 'Buds', 'kind': 'output', 'route': 'bluetooth'},
        ],
        'levels': {'rx': 0.25, 'tx': 0.5},
        'mutedParticipants': ['session-aria'],
      },
    });
    await pumpEventQueue();

    final expected = PiccoloCallState(
      connection: ConnectionState.attached,
      transport: TransportKind.quic,
      sessionId: 'session-ada',
      selfParticipantId: 7,
      generation: 2,
      participants: [
        Participant(
          participantId: 7,
          userId: 'ada',
          sessionId: 'session-ada',
          tracks: const [
            Track(
              trackId: 1,
              trackType: TrackType.audio,
              muted: false,
              paused: false,
              encodings: [
                TrackEncoding(
                  codec: CodecId.opus,
                  payloadType: 111,
                  rtxPayloadType: 112,
                  redPayloadType: 63,
                  clockRate: 48000,
                  channels: 1,
                  dtx: true,
                  fmtp: 'useinbandfec=1',
                ),
              ],
              layers: [
                TrackLayer(
                  ssrc: 4000000000,
                  rtxSsrc: 12,
                  width: 0,
                  height: 0,
                  fps: 0,
                  maxBitrateBps: 32000,
                  inactive: false,
                ),
              ],
            ),
          ],
          metadata: ParticipantMetadata(
            name: 'Ada',
            image: 'https://example.com/ada.png',
            roles: const ['host'],
            joinedAtOffsetSeconds: 3,
            custom: Uint8List.fromList([1, 2]),
          ),
        ),
        const Participant(
          participantId: 8,
          backstage: true,
          userId: 'aria',
          sessionId: 'session-aria',
        ),
      ],
      grants: const CallGrants(
        canPublishAudio: true,
        canPublishVideo: false,
        canScreenshare: false,
      ),
      stats: const CallStats(
        state: ConnectionState.attached,
        transport: TransportKind.quic,
        generation: 2,
        quality: ConnectionQuality.good,
        playedMs: 1200,
        underruns: 1,
      ),
      audio: const AudioState(
        canPublish: true,
        isMuted: false,
        isOutputMuted: true,
        route: AudioRoute.bluetooth,
        inputDevices: [
          AudioDevice(
            id: 'mic',
            name: 'Microphone',
            kind: AudioDeviceKind.input,
            route: AudioRoute.earpiece,
          ),
        ],
        outputDevices: [
          AudioDevice(
            id: 'buds',
            name: 'Buds',
            kind: AudioDeviceKind.output,
            route: AudioRoute.bluetooth,
          ),
        ],
        levels: AudioLevels(rx: 0.25, tx: 0.5),
        mutedParticipants: {'session-aria'},
      ),
    );
    expect(states, [expected]);
    expect(call.state, expected);
    expect(call.connection, ConnectionState.attached);
    expect(call.participants.map((participant) => participant.userId), ['ada', 'aria']);
    expect(call.audio.isParticipantMuted('session-aria'), isTrue);
  });

  test('events from the platform arrive as call events', () async {
    final call = newCall();
    await call.join();
    final events = <CallEvent>[];
    final pongs = <String>[];
    call.events.listen(events.add);
    call.onEvent('metrics.pong').listen((data) => pongs.add(utf8.decode(data)));

    native
      ..emitEvent(1, {'type': 'stateChanged', 'from': 'idle', 'to': 'connecting'})
      ..emitEvent(1, {
        'type': 'attached',
        'sessionId': 'session-ada',
        'selfParticipantId': 7,
        'epoch': 4,
        'startedAtUnix': 1790000000,
        'e2eeEnabled': false,
        'generation': 1,
        'url': 'sfu.example.com:443',
        'transport': 'quic',
        'mediaCapable': true,
      })
      ..emitEvent(1, {
        'type': 'callState',
        'state': {
          'epoch': 4,
          'version': 9,
          'truncated': false,
          'total': 2,
          'anonymous': 1,
          'pins': [8],
          'participants': [
            {'participantId': 8, 'userId': 'aria', 'sessionId': 'session-aria'},
          ],
        },
      })
      ..emitEvent(1, {
        'type': 'grantsChanged',
        'grants': {'canPublishAudio': true, 'canPublishVideo': false, 'canScreenshare': false},
      })
      ..emitEvent(1, {'type': 'remoteMuted', 'trackId': 1, 'reason': 2})
      ..emitEvent(1, {
        'type': 'customEvent',
        'name': 'metrics.pong',
        'data': utf8.encode('{"seq":1}'),
      })
      ..emitEvent(1, {'type': 'error', 'code': 'audio_error', 'message': 'no route'})
      ..emitEvent(1, {'type': 'closed', 'code': 'kicked', 'reason': 'kicked'});
    await pumpEventQueue();

    expect(events, [
      const StateChangedEvent(from: ConnectionState.idle, to: ConnectionState.connecting),
      const AttachedEvent(
        sessionId: 'session-ada',
        selfParticipantId: 7,
        epoch: 4,
        startedAtUnix: 1790000000,
        e2eeEnabled: false,
        generation: 1,
        url: 'sfu.example.com:443',
        transport: TransportKind.quic,
        mediaCapable: true,
      ),
      const CallStateEvent(
        CallState(
          epoch: 4,
          version: 9,
          truncated: false,
          total: 2,
          anonymous: 1,
          pins: [8],
          participants: [Participant(participantId: 8, userId: 'aria', sessionId: 'session-aria')],
        ),
      ),
      const GrantsChangedEvent(
        CallGrants(canPublishAudio: true, canPublishVideo: false, canScreenshare: false),
      ),
      const RemoteMutedEvent(RemoteMute(trackId: 1, reason: 2)),
      CustomEvent(name: 'metrics.pong', data: utf8.encode('{"seq":1}')),
      const ErrorEvent(code: 'audio_error', message: 'no route'),
      const ClosedEvent(code: CloseCode.kicked, reason: 'kicked'),
    ]);
    expect(pongs, ['{"seq":1}']);
  });

  test('join completes once the platform has attached', () async {
    final attached = Completer<void>();
    native.answers['join'] = (_) async {
      await attached.future;
      return {'connection': 'attached', 'sessionId': 'session-ada'};
    };
    final call = newCall();
    var joined = false;
    final join = call.join().then((_) => joined = true);
    await pumpEventQueue();
    expect(joined, isFalse);

    attached.complete();
    await join;

    expect(call.connection, ConnectionState.attached);
    expect(call.sessionId, 'session-ada');
  });

  test('join throws what the platform refused with', () async {
    native.answers['join'] = (_) => throw PlatformException(
      code: 'unauthorized',
      message: 'call closed before attach: unauthorized',
    );

    await expectLater(
      newCall().join(),
      throwsA(
        isA<PiccoloException>()
            .having((error) => error.code, 'code', 'unauthorized')
            .having((error) => error.message, 'message', contains('before attach')),
      ),
    );
  });

  test('a token request from the platform gets the answer of the provider', () async {
    final call = newCall(
      auth: PiccoloAuth.provider((reason) => reason == 'join' ? 'jwt-for-join' : null),
    );
    await call.join();

    expect(await native.requestToken(1, 'join'), 'jwt-for-join');
    expect(await native.requestToken(1, 'reconnect_join'), isNull);
    expect(await native.requestToken(1, null), isNull);
  });

  test('a listener from before the join gets every event of it, in order', () async {
    final call = newCall();
    final events = <CallEvent>[];
    call.events.listen(events.add);
    native.answers['join'] = (_) {
      native
        ..emitEvent(1, {'type': 'stateChanged', 'from': 'idle', 'to': 'connecting'})
        ..emitEvent(1, {'type': 'attached', 'sessionId': 'session-ada', 'transport': 'quic'})
        ..emitEvent(1, {'type': 'remoteMuted', 'trackId': 1, 'reason': 2});
      return null;
    };

    await call.join();
    await pumpEventQueue();

    expect(events.map((event) => event.runtimeType), [
      StateChangedEvent,
      AttachedEvent,
      RemoteMutedEvent,
    ]);
  });

  test('a command leaves the state current when it completes', () async {
    native.answers['setMuted'] = (_) => {
      'connection': 'attached',
      'audio': {'canPublish': true, 'isMuted': true, 'isOutputMuted': false, 'route': 'speaker'},
    };
    final call = newCall();
    await call.join();

    await call.audio.setMuted(muted: true);

    expect(native.argumentsOf('setMuted'), {'callId': 1, 'muted': true});
    expect(call.audio.state.isMuted, isTrue);
  });

  test('an answer that arrives late does not put the call back to an older state', () async {
    native.answers['setMuted'] = (_) => {'seq': 4, 'connection': 'connecting'};
    final call = newCall();
    await call.join();
    native.emitState(1, {'seq': 5, 'connection': 'attached'});
    await pumpEventQueue();

    await call.audio.setMuted(muted: true);

    expect(call.connection, ConnectionState.attached);
  });

  test('leave ends the streams of the call and leaves another call alone', () async {
    final first = newCall();
    final second = newCall();
    await first.join();
    await second.join();
    final firstEvents = <CallEvent>[];
    final secondEvents = <CallEvent>[];
    var firstDone = false;
    first.events.listen(firstEvents.add, onDone: () => firstDone = true);
    second.events.listen(secondEvents.add);
    const error = {'type': 'error', 'code': 'audio_error', 'message': 'no route'};

    native.emitEvent(1, error);
    await pumpEventQueue();
    expect(firstEvents, hasLength(1));
    expect(secondEvents, isEmpty);

    await first.leave();
    native
      ..emitEvent(1, error)
      ..emitEvent(2, error);
    await pumpEventQueue();

    expect(firstDone, isTrue);
    expect(firstEvents, hasLength(1));
    expect(secondEvents, hasLength(1));
    expect(native.argumentsOf('leave'), {'callId': 1});
    await expectLater(
      first.join(),
      throwsA(isA<PiccoloException>().having((error) => error.code, 'code', 'closed')),
    );
  });

  test('levels are measured only while listened to', () async {
    final call = newCall();
    await call.join();
    expect(native.levelSink, isNull);

    final levels = <AudioLevels>[];
    final subscription = call.audio.levels.listen(levels.add);
    await pumpEventQueue();
    native.levelSink!
      ..success({'callId': 1, 'rx': 0.5, 'tx': 0.125})
      ..success({'callId': 2, 'rx': 1.0, 'tx': 1.0});
    await pumpEventQueue();
    expect(levels, [const AudioLevels(rx: 0.5, tx: 0.125)]);

    await subscription.cancel();
    await pumpEventQueue();
    expect(native.levelSink, isNull);
  });
}
