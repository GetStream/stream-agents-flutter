import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_video_flutter/stream_video_flutter.dart' as video;

/// Lets this device join the calls of the sessions [agents] opens, as the user [userId], with
/// nobody else heard on them.
void joinFakeCalls(StreamAgents agents, {required String userId}) =>
    agents.useVideo(_FakeVideo(userId));

class _FakeVideo extends Fake implements video.StreamVideo {
  _FakeVideo(String userId) : currentUser = video.UserInfo(id: userId);

  @override
  final video.UserInfo currentUser;

  @override
  video.Call makeCall({
    required video.StreamCallType callType,
    required String id,
    video.CallPreferences? preferences,
  }) => _FakeCall();
}

class _FakeCall extends Fake implements video.Call {
  @override
  final video.StateEmitter<video.CallState> state = _FakeState();

  @override
  Future<video.Result<video.None>> join({
    video.CallConnectOptions? connectOptions,
    int maxJoinRetries = 3,
    Duration joinTimeout = Duration.zero,
    int? membersLimit,
    bool? hintHighScaleLivestreamPublisher,
  }) async => const video.Result.success(video.none);

  @override
  Future<video.Result<video.None>> leave({video.DisconnectReason? reason}) async =>
      const video.Result.success(video.none);
}

class _FakeState extends Fake implements video.StateEmitter<video.CallState> {
  @override
  final video.CallState value = _Alone();

  @override
  Stream<video.CallState> get valueStream => Stream.value(value);
}

// Compared by identity, as there is only one.
// ignore: avoid_implementing_value_types
class _Alone extends Fake implements video.CallState {
  @override
  List<video.CallParticipantState> get callParticipants => const [];

  @override
  List<video.CallParticipantState> get activeSpeakers => const [];

  @override
  video.CallParticipantState? get localParticipant => null;
}
