// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'fake_call_server.dart';
import 'fake_webrtc.dart';

/// Lets this device join the calls of the sessions [agents] opens, with nobody else heard on them.
/// Leaving one takes until [leaving] completes.
///
/// [agents] needs an API key. The media server it returns is closed with the test.
Future<FakeCallServer> joinFakeCalls(StreamAgents agents, {Future<void>? leaving}) async {
  FakeWebRtcEngine.register().leaving = leaving;
  final server = await FakeCallServer.start();
  addTearDown(server.close);
  agents.backend
    ..videoUrl = server.url
    ..videoHintUrl = server.url.replace(path: '/hint');
  return server;
}
