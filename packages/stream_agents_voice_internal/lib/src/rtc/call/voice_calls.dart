// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:developer' as developer;

import 'package:http/http.dart' as http;
import 'package:stream_agents_core/internal.dart' as core;
import 'package:stream_agents_core/stream_agents_core.dart';

import 'call_host.dart';
import 'voice_call_joining.dart';

/// The calls joined as one user, one at a time, kept so that signing out leaves them.
///
/// A call goes on after its user signs out unless something leaves it: its audio needs neither the
/// session's socket nor the token once it is joined, so the device would go on hearing what is
/// said to the last user, with their microphone open.
final class VoiceCalls {
  final _calls = <VoiceCallJoining>{};

  /// A call this user is about to join, made by the engine registered with [VoiceCallBuilder].
  /// Throws a [ConfigurationException] when there is none, or when it cannot make calls in this
  /// app.
  VoiceCallJoining call({required String type, required String id, required Backend backend}) {
    final make = VoiceCallBuilder.make;
    if (make == null) {
      throw const ConfigurationException(
        'voice needs a call engine in the app, and none is registered: add stream_agents_voice '
        'for calls over WebRTC, or stream_agents_piccolo for calls over PiccoloRTC on Android '
        'and iOS',
      );
    }
    final call = make(type: type, id: id, host: BackendCallHost(backend));
    _calls.add(call);
    return call;
  }

  /// Joins [call], leaving the one this user is on first: a person talks to one agent at a time.
  ///
  /// Throws a [CallFailedException] when this device is on the same call already, which goes on.
  Future<void> join(VoiceCallJoining call, {required bool muted}) async {
    final others = [..._calls]..remove(call);
    if (others.any((it) => it.cid == call.cid && !it.isOver)) {
      throw const CallFailedException('this device is on this call already');
    }
    _calls.removeAll(others);
    await Future.wait([
      for (final other in others)
        other
            .end(const CallFailedException('another call was joined'))
            .onError<Object>(
              (error, stackTrace) => developer.log(
                '${other.cid} was not left cleanly for another call',
                name: 'stream_agents_voice',
                error: error,
                stackTrace: stackTrace,
              ),
            ),
    ]);
    await call.join(muted: muted);
  }

  /// Lets go of [call], once it is left.
  void forget(VoiceCallJoining call) => _calls.remove(call);

  /// Ends every call still on, which whoever holds one is told of. One that throws keeps no other
  /// from ending.
  Future<void> endAll() async {
    final calls = [..._calls];
    _calls.clear();
    await Future.wait([for (final call in calls) call.end()]);
  }
}

/// A [CallHost] joining calls as the user of [_backend].
final class BackendCallHost implements CallHost {
  /// Creates a host going through [_backend].
  const BackendCallHost(this._backend);

  final Backend _backend;

  @override
  http.Client get httpClient => _backend.httpClient;

  @override
  Uri get videoUrl => _backend.videoUrl;

  @override
  Uri get videoHintUrl => _backend.videoHintUrl;

  @override
  Future<StreamCredentials> credentials() => _backend.streamCredentials();

  @override
  Future<StreamCredentials> renewed(StreamCredentials expired) async {
    final token = await _backend.streamTokenRenewer(expired.token)();
    if (_backend.user?.id != expired.user.id) {
      throw const ConfigurationException('the user changed while the call was being joined');
    }
    return StreamCredentials(apiKey: expired.apiKey, user: expired.user, token: token);
  }

  @override
  core.DeviceSignals deviceSignals() => core.deviceSignals();
}
