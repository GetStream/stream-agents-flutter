// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_assistant/settings.dart';
import 'package:flutter_assistant/voice_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:stream_core_flutter/core.dart';

void main() {
  tearDown(() => VoiceTransport.chosen.value = VoiceTransport.piccolo);

  group('New calls in Settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [StreamTheme.light()]),
          home: const Scaffold(body: SettingsSheet()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder chosen(String title) => find.descendant(
      of: find.widgetWithText(StreamListTile, title),
      matching: find.byIcon(Icons.check),
    );

    testWidgets('go over Piccolo until WebRTC is chosen', (tester) async {
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
      await VoiceTransport.load();

      await openSettings(tester);

      expect(chosen('Piccolo'), findsOneWidget);
      expect(chosen('WebRTC'), findsNothing);
    });

    testWidgets('go over the one chosen at an earlier launch, and the next one is kept', (
      tester,
    ) async {
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
        'voiceTransport': 'webrtc',
      });
      await VoiceTransport.load();

      await openSettings(tester);
      expect(chosen('WebRTC'), findsOneWidget);
      expect(chosen('Piccolo'), findsNothing);

      await tester.tap(find.text('Piccolo'));
      await tester.pumpAndSettle();

      expect(chosen('Piccolo'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('voiceTransport'), 'piccolo');
    });
  });
}
