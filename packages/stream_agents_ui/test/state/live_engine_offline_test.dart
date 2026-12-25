import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/internal.dart';

import '../support/chat_harness.dart' show FakeDeviceSignals;
import '../support/live_engine.dart';

void main() {
  late FakeDeviceSignals device;

  setUp(() {
    device = FakeDeviceSignals();
    deviceSignals = () => device;
  });
  tearDown(() => deviceSignals = NoopDeviceSignals.new);

  test('the conversation is offline while the device has lost its network', () async {
    final (router: _, :agents) = await startRouter();
    final live = liveEngine(agents.chat);

    device.say(const NetworkLost('wifi'));
    expect(live.state.isOffline.value, isTrue);

    device.say(const NetworkAvailable('wifi'));
    expect(live.state.isOffline.value, isFalse);
  });

  test('a device that starts with no network does not make the conversation offline', () async {
    final (router: _, :agents) = await startRouter();
    final live = liveEngine(agents.chat);

    device.say(const NetworkLost(null));

    expect(live.state.isOffline.value, isFalse);
  });
}
