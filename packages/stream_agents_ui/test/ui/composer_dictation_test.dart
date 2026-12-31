import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/flutter/flutter.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart';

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

  Future<void> pumpComposer(
    WidgetTester tester, {
    bool enableVoiceDictation = true,
    MessageComposerController? controller,
    Widget? body,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: body,
        bottomNavigationBar: MessageComposer.standalone(
          controller: controller ?? composer,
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

    speech.hear('to call');
    await tester.tap(find.byTooltip('Stop dictation'));
    await tester.pump();
    expect(find.text('Transcribing…'), findsOneWidget);

    speech.hear('to call mum', isFinal: true);
    await tester.pump();

    expect(find.text('Remind me to call mum'), findsOneWidget);
    expect(find.byTooltip('Dictate'), findsOneWidget);
    expect(speech.cancels, 0);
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

  testWidgets('send waits for the last of the dictation, then sends all of it', (tester) async {
    await pumpComposer(tester);

    await startDictating(tester);
    speech.hear('plan a weekend in Ohrid');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    expect(find.text('Transcribing…'), findsOneWidget);
    expect(sent, isNull);

    speech.hear('plan a weekend in Ohrid in May', isFinal: true);
    await tester.pump();

    expect(sent, 'plan a weekend in Ohrid in May');
    expect(composer.text, isEmpty);
    expect(speech.cancels, 0);
  });

  testWidgets('leaving the tree while dictating turns the microphone off', (tester) async {
    await pumpComposer(tester);
    await startDictating(tester);

    await tester.pumpWidget(const SizedBox());

    expect(speech.cancels, 1);
  });

  testWidgets('closing the conversation while dictating stops the microphone and keeps the text', (
    tester,
  ) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: MessageComposer(session: session)),
      ),
    );
    await startDictating(tester);
    speech.hear('to call mum');

    await session.close();
    speech.hear('to call mum', isFinal: true);
    await tester.pump();

    expect(speech.stops, 1);
    expect(session.composer.text, 'to call mum');
  });

  testWidgets('moving to another conversation keeps what is heard out of its draft', (
    tester,
  ) async {
    final other = MessageComposerController();
    addTearDown(other.dispose);
    await pumpComposer(tester);
    await startDictating(tester);

    await pumpComposer(tester, controller: other);
    speech.hear('to call mum', isFinal: true);
    await tester.pump();

    expect(speech.cancels, 1);
    expect(other.text, isEmpty);
    expect(composer.text, isEmpty);
  });

  testWidgets('editing the text another way ends the dictation and keeps the text', (tester) async {
    await pumpComposer(tester);
    await startDictating(tester);
    speech.hear('to call');

    composer.text = 'Typed instead';
    await tester.pump();
    speech.hear('to call mum', isFinal: true);
    await tester.pump();

    expect(speech.cancels, 1);
    expect(composer.text, 'Typed instead');
    expect(find.byTooltip('Dictate'), findsOneWidget);
  });

  testWidgets('leaving during the permission prompt lets the next dictation start', (tester) async {
    speech.initGate = Completer();
    await pumpComposer(tester);
    await startDictating(tester);

    await tester.pumpWidget(const SizedBox());
    // The prompt that never answers doesn't hold the next dictation.
    speech
      ..initGate = null
      ..initResult = true;
    await pumpComposer(tester);
    await startDictating(tester);

    expect(find.byTooltip('Stop dictation'), findsOneWidget);
    expect(speech.listens, 1);
  });

  testWidgets("one composer's dictation disables the other's button", (tester) async {
    final other = MessageComposerController();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              MessageComposer.standalone(controller: other),
              MessageComposer.standalone(controller: composer),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Dictate').last);
    await tester.pump();

    final button = tester.widget<StreamButton>(
      find.ancestor(of: find.byTooltip('Dictate'), matching: find.byType(StreamButton)),
    );
    expect(button.props.onPressed, isNull);
  });

  testWidgets('a voice call stops a dictation, keeps its text, and disables the button', (
    tester,
  ) async {
    final call = Object();
    addTearDown(() => voiceActivity.setLive(call, isLive: false));
    await pumpComposer(tester);
    await startDictating(tester);
    speech.hear('call mum');

    voiceActivity.setLive(call, isLive: true);
    await tester.pump();
    speech.hear('call mum', isFinal: true);
    await tester.pump();

    expect(speech.stops, 1);
    expect(composer.text, 'call mum');
    StreamButton button() => tester.widget<StreamButton>(
      find.ancestor(of: find.byTooltip('Dictate'), matching: find.byType(StreamButton)),
    );
    expect(button().props.onPressed, isNull);

    voiceActivity.setLive(call, isLive: false);
    await tester.pump();
    expect(button().props.onPressed, isNotNull);
  });

  testWidgets('the button follows a call that lasts as long as its screen', (tester) async {
    bool isEnabled() =>
        tester
            .widget<StreamButton>(
              find.ancestor(of: find.byTooltip('Dictate'), matching: find.byType(StreamButton)),
            )
            .props
            .onPressed !=
        null;
    await pumpComposer(tester);
    await startDictating(tester);
    speech.hear('call mum');

    await pumpComposer(tester, body: const _CallScreen());
    speech.hear('call mum', isFinal: true);
    await tester.pump();
    expect(speech.stops, 1);
    expect(isEnabled(), isFalse);

    await pumpComposer(tester);
    await tester.pump();
    expect(isEnabled(), isTrue);
  });

  testWidgets('enableVoiceDictation: false leaves the button out', (tester) async {
    await pumpComposer(tester, enableVoiceDictation: false);

    expect(find.byTooltip('Dictate'), findsNothing);
  });
}

// Starts its call as it is first built, and hangs up as it is disposed.
class _CallScreen extends StatefulWidget {
  const _CallScreen();

  @override
  State<_CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<_CallScreen> {
  @override
  void initState() {
    super.initState();
    voiceActivity.setLive(this, isLive: true);
  }

  @override
  void dispose() {
    voiceActivity.setLive(this, isLive: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
