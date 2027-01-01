import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';

import '../piccolo_config.dart';
import '../piccolo_types.dart';
import 'codec.dart';
import 'piccolo_platform.dart';

/// The [PiccoloPlatform] of iOS and Android, over the plugin's channels.
class MethodChannelPiccolo extends PiccoloPlatform {
  /// What Flutter runs before `main`, also after a hot restart: closes the calls the platform
  /// still holds for the Dart code that is gone.
  static void registerWith() {
    // No binding exists yet, so the message goes straight to the engine.
    PlatformDispatcher.instance.sendPlatformMessage(
      _methods.name,
      _methods.codec.encodeMethodCall(const MethodCall('reset')),
      null,
    );
  }

  static const _methods = MethodChannel('io.getstream.piccolo.flutter/methods');
  static const _events = EventChannel('io.getstream.piccolo.flutter/events');
  static const _levels = EventChannel('io.getstream.piccolo.flutter/levels');

  final _calls = <int, _ChannelCall>{};
  var _lastCallId = 0;
  Future<void>? _started;

  late final Stream<Object?> _levelEvents = _levels.receiveBroadcastStream();

  @override
  PiccoloPlatformCall createCall(PiccoloCallConfig config) {
    final id = ++_lastCallId;
    return _calls[id] = _ChannelCall(this, id, config);
  }

  @override
  Future<bool> requestMicrophonePermission() async =>
      await _invoke<bool>('requestMicrophonePermission') ?? false;

  Future<void> _start() => _started ??= _reset();

  Future<void> _reset() async {
    _methods.setMethodCallHandler(_onPlatformCall);
    _events.receiveBroadcastStream().listen(_onEvent);
    // For a start that did not go through [registerWith].
    await _invoke<void>('reset');
  }

  void _onEvent(Object? message) {
    if (message is! WireMap) return;
    final call = _calls[message['callId']];
    if (call == null) return;
    if (message['state'] case final WireMap state) call._onState(state);
    if (message['event'] case final WireMap event) call._onEvent(event);
  }

  Future<Object?> _onPlatformCall(MethodCall call) async {
    if (call.method != 'requestToken') throw MissingPluginException();
    final arguments = call.arguments as WireMap;
    final provider = _calls[arguments['callId']]?._tokenProvider;
    return provider?.call(arguments['reason'] as String?);
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _methods.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw PiccoloException(error.code, error.message);
    }
  }
}

class _ChannelCall implements PiccoloPlatformCall {
  _ChannelCall(this._platform, this._id, PiccoloCallConfig config)
    : _state = initialState(config),
      _tokenProvider = switch (config.auth) {
        PiccoloProviderAuth(:final fetch) => fetch,
        _ => null,
      } {
    // Whoever uses the call first gets the error.
    _created = _create(config)..ignore();
  }

  final MethodChannelPiccolo _platform;
  final int _id;
  final PiccoloTokenProvider? _tokenProvider;

  final _states = StreamController<PiccoloCallState>.broadcast();
  final _events = StreamController<CallEvent>.broadcast();
  late final _levels = StreamController<AudioLevels>.broadcast(
    onListen: () => _levelsSubscription = _platform._levelEvents.listen(_onLevels),
    onCancel: () => _levelsSubscription?.cancel(),
  );
  StreamSubscription<Object?>? _levelsSubscription;

  late final Future<void> _created;
  Future<void>? _left;
  PiccoloCallState _state;
  var _stateSeq = 0;

  @override
  PiccoloCallState get state => _state;

  @override
  Stream<PiccoloCallState> get states => _states.stream;

  @override
  Stream<CallEvent> get events => _events.stream;

  @override
  Stream<AudioLevels> get levels => _levels.stream;

  @override
  Future<void> join() => _command('join');

  @override
  Future<void> leave() => _left ??= _leave();

  @override
  Future<void> networkChanged() => _command('networkChanged');

  @override
  Future<bool> send(String name, Uint8List data, {required bool reliable}) async =>
      await _invoke<bool>('send', {'name': name, 'data': data, 'reliable': reliable}) ?? false;

  @override
  Future<void> setMuted({required bool muted}) => _command('setMuted', {'muted': muted});

  @override
  Future<void> setOutputMuted({required bool muted}) =>
      _command('setOutputMuted', {'muted': muted});

  @override
  Future<void> setRoute(AudioRoute route) => _command('setRoute', {'route': route.name});

  @override
  Future<void> setInputDevice(String? id) => _command('setInputDevice', {'id': id});

  @override
  Future<void> setOutputDevice(String? id) => _command('setOutputDevice', {'id': id});

  @override
  Future<void> setEchoCancellation({required bool enabled}) =>
      _command('setEchoCancellation', {'enabled': enabled});

  @override
  Future<void> setParticipantMuted(String sessionId, {required bool muted}) =>
      _command('setParticipantMuted', {'sessionId': sessionId, 'muted': muted});

  Future<void> _create(PiccoloCallConfig config) async {
    await _platform._start();
    final state = await _platform._invoke<WireMap>('create', {
      'callId': _id,
      'config': encodeConfig(config),
    });
    if (state != null) _onState(state);
  }

  Future<void> _leave() async {
    try {
      final created = await _created.then((_) => true, onError: (_) => false);
      if (created) {
        final state = await _platform._invoke<WireMap>('leave', {'callId': _id});
        if (state != null) _onState(state);
      }
    } finally {
      _platform._calls.remove(_id);
      await _levelsSubscription?.cancel();
      unawaited(_states.close());
      unawaited(_events.close());
      unawaited(_levels.close());
    }
  }

  /// Runs a command that answers with the state it left the call in, so that the state is
  /// current by the time the command completes.
  Future<void> _command(String method, [Map<String, Object?> arguments = const {}]) async {
    final state = await _invoke<WireMap>(method, arguments);
    if (state != null) _onState(state);
  }

  Future<T?> _invoke<T>(String method, Map<String, Object?> arguments) async {
    if (_left != null) throw const PiccoloException('closed', 'The call was left.');
    await _created;
    return _platform._invoke<T>(method, {'callId': _id, ...arguments});
  }

  void _onState(WireMap map) {
    // A command's answer can arrive after a state that the platform sent later.
    final seq = map['seq'] as int?;
    if (seq != null) {
      if (seq <= _stateSeq) return;
      _stateSeq = seq;
    }
    final state = decodeState(map);
    if (state == _state || _states.isClosed) return;
    _state = state;
    _states.add(state);
  }

  void _onEvent(WireMap map) {
    final event = decodeEvent(map);
    if (event != null && !_events.isClosed) _events.add(event);
  }

  void _onLevels(Object? message) {
    if (message is WireMap && message['callId'] == _id) _levels.add(decodeLevels(message));
  }
}
