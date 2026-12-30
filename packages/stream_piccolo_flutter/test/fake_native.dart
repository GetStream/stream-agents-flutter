import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The native side of the plugin's channels, for tests.
class FakeNative {
  FakeNative() {
    _messenger
      ..setMockMethodCallHandler(_methods, _onCall)
      ..setMockStreamHandler(
        _events,
        MockStreamHandler.inline(onListen: (_, sink) => _eventSink = sink),
      )
      ..setMockStreamHandler(
        _levels,
        MockStreamHandler.inline(
          onListen: (_, sink) => levelSink = sink,
          onCancel: (_) => levelSink = null,
        ),
      );
  }

  static const _methods = MethodChannel('io.getstream.piccolo.flutter/methods');
  static const _events = EventChannel('io.getstream.piccolo.flutter/events');
  static const _levels = EventChannel('io.getstream.piccolo.flutter/levels');

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every call the plugin made, in order.
  final calls = <MethodCall>[];

  /// What a method answers with. One without an entry answers null.
  final answers = <String, FutureOr<Object?> Function(MethodCall call)>{};

  /// Where levels go while the plugin listens for them, and null while it does not.
  MockStreamHandlerEventSink? levelSink;

  late MockStreamHandlerEventSink _eventSink;

  /// The arguments of the last call of [method].
  Map<Object?, Object?> argumentsOf(String method) =>
      calls.lastWhere((call) => call.method == method).arguments as Map<Object?, Object?>;

  /// Sends a state snapshot of the call with [callId].
  void emitState(int callId, Map<String, Object?> state) =>
      _eventSink.success({'callId': callId, 'state': state});

  /// Sends an event of the call with [callId].
  void emitEvent(int callId, Map<String, Object?> event) =>
      _eventSink.success({'callId': callId, 'event': event});

  /// Asks the plugin for a token, as the native SDK does, and returns its answer.
  Future<Object?> requestToken(int callId, String? reason) async {
    final answer = Completer<ByteData?>();
    await _messenger.handlePlatformMessage(
      _methods.name,
      _methods.codec.encodeMethodCall(
        MethodCall('requestToken', {'callId': callId, 'reason': reason}),
      ),
      answer.complete,
    );
    return _methods.codec.decodeEnvelope((await answer.future)!);
  }

  Future<Object?> _onCall(MethodCall call) async {
    calls.add(call);
    return answers[call.method]?.call(call);
  }
}
