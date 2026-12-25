import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The platform's part of the camera of a call: it gives the lens asked for, and shows what a test
/// says.
final class FakeCamera {
  /// Answers what `channel` is asked until the test ends.
  FakeCamera(this._channel) {
    _messenger.setMockMethodCallHandler(_channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final MethodChannel _channel;
  int? _turn;

  /// Each lens it was started on.
  final starts = <String>[];

  /// Whether it is on.
  bool isOn = false;

  /// Why it cannot be had, or null.
  String? refusal;

  /// Holds a start back until it completes.
  Completer<void>? gate;

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'start':
        final asked = call.arguments as Map;
        starts.add(asked['facing'] as String);
        final turn = _turn = asked['turn'] as int;
        await gate?.future;
        if (refusal case final code?) {
          throw PlatformException(code: code);
        }
        if (_turn != turn) {
          return null;
        }
        isOn = true;
        return {
          'facing': asked['facing'],
          'texture': 5,
          'width': 1280,
          'height': 720,
          'turns': 1,
          'mirrored': asked['facing'] == 'front',
        };
      case 'stop':
        _turn = null;
        isOn = false;
        return null;
      case 'jpeg':
        return Uint8List.fromList([call.arguments as int]);
    }
    return null;
  }

  /// Keeps picture [id], taken at [at].
  Future<void> show(int id, DateTime at) =>
      _say('picture', {'id': id, 'at': at.millisecondsSinceEpoch});

  /// Goes off by itself.
  Future<void> end(String reason) {
    isOn = false;
    return _say('ended', {'reason': reason});
  }

  Future<void> _say(String method, Map<String, Object?> what) => _messenger.handlePlatformMessage(
    _channel.name,
    _channel.codec.encodeMethodCall(MethodCall(method, {'turn': _turn, ...what})),
    (_) {},
  );
}
