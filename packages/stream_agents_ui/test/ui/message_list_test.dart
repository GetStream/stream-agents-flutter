import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a message already shown is not built again while another is written', (
    tester,
  ) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await tester.runAsync(() async {
      await controller.createResponse('First question');
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't1'})
        ..send({'type': 'responded', 'turn_id': 't1', 'text': 'First reply.'});
      await waitUntil(() => controller.messages.value.lastOrNull?.text == 'First reply.');
    });
    final builds = <String>[];
    await show(
      tester,
      MessageList(
        controller: controller,
        userMessageBuilder: (_, message) {
          builds.add(message.text);
          return Text(message.text);
        },
        assistantMessageBuilder: (_, message, defaultView) {
          builds.add(message.text);
          return defaultView;
        },
      ),
    );
    builds.clear();

    await tester.runAsync(() async {
      await controller.createResponse('Second question');
      router.latestSocket.send({'type': 'responding', 'turn_id': 't2'});
    });
    for (final (delta, text) in const [('Second', 'Second'), (' reply', 'Second reply')]) {
      await tester.runAsync(() async {
        router.latestSocket.send({'type': 'response_delta', 'turn_id': 't2', 'text': delta});
        await waitUntil(() => controller.messages.value.last.text == text);
      });
      await tester.pump();
    }

    expect(builds, contains('Second reply'));
    expect(builds, isNot(contains('First question')));
    expect(builds, isNot(contains('First reply.')));
  });

  testWidgets('tapping a source of a reply hands its link to onTapLink', (tester) async {
    final opened = <String?>[];
    await show(
      tester,
      MessageList(
        controller: previewOf(messages: [_cited]),
        onTapLink: (_, href, _) => opened.add(href),
      ),
    );

    await tester.tap(find.text('Flutter Docs'));

    expect(opened, ['https://docs.flutter.dev']);
  });

  testWidgets('a reply that cites nothing shows no sources', (tester) async {
    await show(tester, MessageList(controller: previewOf(messages: [reply('m1')])));

    expect(find.byType(SourcesRow), findsNothing);
  });

  testWidgets('assistantMessageBuilder builds what shows in place of a reply', (tester) async {
    await show(
      tester,
      MessageList(
        controller: previewOf(messages: [_cited]),
        assistantMessageBuilder: (_, message, _) => Text('Mine: ${message.id}'),
      ),
    );

    expect(find.text('Mine: m-cited'), findsOneWidget);
    expect(find.byType(SourcesRow), findsNothing);
  });
}

final _cited = AIMessage(
  id: 'm-cited',
  role: MessageRole.assistant,
  text: 'Here is what I found.',
  sources: const [AISource(id: 's1', title: 'Flutter Docs', url: 'https://docs.flutter.dev')],
);
