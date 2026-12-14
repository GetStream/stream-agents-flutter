// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_speech.dart';

void main() {
  late FakeSpeech speech;
  late MessageComposerController composer;
  String? sent;

  setUp(() {
    speech = installFakeSpeech();
    composer = MessageComposerController();
    sent = null;
  });

  tearDown(() => composer.dispose());

  Future<void> pumpComposer(WidgetTester tester, {bool enableVoiceDictation = true}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MessageComposer.standalone(
              controller: composer,
              enableVoiceDictation: enableVoiceDictation,
              onSend: (text, attachments, option) => sent = text,
            ),
          ),
        ),
      );

  Future<void> startDictating(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Dictate'));
    await tester.pump();
  }

  testWidgets('dictates after the text, shown once it stops', (tester) async {
    composer.text = 'Remind me';
    await pumpComposer(tester);

    await startDictating(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Cancel dictation'), findsOneWidget);
    expect(find.byTooltip('Stop dictation'), findsOneWidget);

    speech.hear('to call mum');
    await tester.tap(find.byTooltip('Stop dictation'));
    await tester.pump();

    expect(find.text('Remind me to call mum'), findsOneWidget);
    expect(find.byTooltip('Dictate'), findsOneWidget);
    // The recognizer waits a while for a final result after stopping.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('cancel puts the text back as it was', (tester) async {
    composer.text = 'Remind me';
    await pumpComposer(tester);

    await startDictating(tester);
    speech.hear('to call mum');
    await tester.tap(find.byTooltip('Cancel dictation'));
    await tester.pump();

    expect(composer.text, 'Remind me');
    expect(speech.cancels, 1);
  });

  testWidgets('send ends the dictation and sends what was heard', (tester) async {
    await pumpComposer(tester);

    await startDictating(tester);
    speech.hear('plan a weekend in Ohrid');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    speech.hear('plan a weekend in Ohrid in May', isFinal: true);
    await tester.pump();

    expect(sent, 'plan a weekend in Ohrid');
    expect(composer.text, isEmpty);
  });

  testWidgets('enableVoiceDictation: false leaves the button out', (tester) async {
    await pumpComposer(tester, enableVoiceDictation: false);

    expect(find.byTooltip('Dictate'), findsNothing);
  });
}
