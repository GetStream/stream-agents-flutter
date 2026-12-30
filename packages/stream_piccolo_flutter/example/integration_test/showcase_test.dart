// Calls against a running showcase SFU (`examples/showcase` of GetStream/PiccoloRTC), with the real
// plugin and the platform's PiccoloRTC SDK. Skipped unless its control URL is given:
//
//   flutter test integration_test -d <device> \
//     --dart-define=PICCOLO_SHOWCASE_CONTROL_URL=http://127.0.0.1:14545
//
// Allow the microphone first: `xcrun simctl privacy <device> grant microphone <bundle id>`, or
// `adb shell pm grant <package> android.permission.RECORD_AUDIO`.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';
import 'package:stream_piccolo_flutter_example/showcase.dart';

const _controlUrl = String.fromEnvironment('PICCOLO_SHOWCASE_CONTROL_URL');
const _patience = Duration(seconds: 20);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Showcase showcase;

  setUp(() => showcase = Showcase(_controlUrl));
  tearDown(() => showcase.close());

  Future<PiccoloCall> joinAs(String user) async {
    final status = await showcase.status();
    final call = PiccoloCall(
      PiccoloCallConfig(
        url: status.nodes.first,
        callCid: status.callCid,
        auth: PiccoloAuth.json({'user_id': user, 'name': user}),
        caPem: await showcase.caPem(),
        allowCrossHostMigrate: true,
      ),
    );
    addTearDown(call.leave);
    await call.join().timeout(_patience);
    return call;
  }

  Future<void> stateWhere(PiccoloCall call, bool Function(PiccoloCallState state) test) async {
    if (!test(call.state)) await call.states.firstWhere(test).timeout(_patience);
  }

  testWidgets('a call joins, hears the other participant and leaves', (tester) async {
    final call = await joinAs('flutter-join');

    expect(call.connection, ConnectionState.attached);
    expect(call.sessionId, isNotEmpty);
    await stateWhere(call, (state) => state.participants.any((p) => p.userId == 'aria'));
    final heard = await call.audio.levels.firstWhere((levels) => levels.rx > 0).timeout(_patience);
    expect(heard.rx, greaterThan(0));

    final sessionId = call.sessionId;
    expect((await showcase.status()).sessionIds, contains(sessionId));
    await call.leave();
    expect((await showcase.status()).sessionIds, isNot(contains(sessionId)));
  }, skip: _controlUrl.isEmpty);

  testWidgets('a call comes back after its link is cut', (tester) async {
    final call = await joinAs('flutter-recover');
    final generation = call.generation;
    final reconnecting = call.states.firstWhere(
      (state) => state.connection == ConnectionState.reconnecting,
    );

    await showcase.post('/drop', {'session_id': call.sessionId});

    await reconnecting.timeout(_patience);
    await stateWhere(
      call,
      (state) => state.connection == ConnectionState.attached && state.generation == generation + 1,
    );
  }, skip: _controlUrl.isEmpty);

  testWidgets('a custom event reaches the SFU and its answer comes back', (tester) async {
    final call = await joinAs('flutter-events');
    final pong = call.onEvent('metrics.pong').first;

    expect(await call.sendJson('metrics.ping', {'seq': 7}), isTrue);

    expect(jsonDecode(utf8.decode(await pong.timeout(_patience))), {'seq': 7});
  }, skip: _controlUrl.isEmpty);
}
