import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_piccolo/register.dart';
import 'package:stream_agents_piccolo/src/rtc/call/piccolo_voice_call.dart';
import 'package:stream_agents_piccolo/src/rtc/call/stream_agents_piccolo_rtc.dart';
import 'package:stream_agents_piccolo/stream_agents_piccolo.dart';
import 'package:stream_agents_voice_internal/engine.dart';

import '../../../stream_agents_voice_internal/test/support/fake_voice_call.dart';

void main() {
  late StreamAgents agents;

  setUp(() {
    agents = StreamAgents(apiKey: 'key');
    addTearDown(agents.close);
    addTearDown(() => VoiceCallBuilder.make = null);
  });

  /// The call the app's next voice session would join.
  VoiceCallJoining nextCall() =>
      VoiceCallBuilder.make!(type: 'agent', id: 's1', host: BackendCallHost(agents.backend));

  group('An Android or iOS app with PiccoloRTC and another call engine', () {
    // What Flutter does for each when the app starts is [StreamAgentsPiccoloRtc.registerWith] and,
    // for WebRTC, a registration that leaves an engine registered already.
    test('calls over PiccoloRTC when the other one registered first', () {
      FakeVoiceEngine.register();

      StreamAgentsPiccoloRtc.registerWith();

      expect(nextCall(), isA<PiccoloVoiceCall>());
    });

    test('calls over PiccoloRTC when the other one registers after it', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final other = FakeVoiceCall(callType: 'agent', callId: 's1');
      StreamAgentsPiccoloRtc.registerWith();

      VoiceCallBuilder.registerIfNeeded(({required type, required id, required host}) => other);

      expect(nextCall(), isA<PiccoloVoiceCall>());
    });
  });

  group('streamAgentsPiccoloRegister', () {
    test('has the next call go over PiccoloRTC, whatever carried calls before', () {
      FakeVoiceEngine.register();

      streamAgentsPiccoloRegister();

      expect(nextCall(), isA<PiccoloVoiceCall>());
    });

    test('has a call fail with why where PiccoloRTC has none', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      streamAgentsPiccoloRegister();

      expect(
        nextCall,
        throwsA(
          isA<ConfigurationException>().having(
            (e) => e.message,
            'message',
            contains('Android and iOS'),
          ),
        ),
      );
    });
  });
}
