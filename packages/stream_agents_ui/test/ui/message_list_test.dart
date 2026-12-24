import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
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

  testWidgets('a new question scrolls to the top with 16 above it', (tester) async {
    final list = await _showList(tester);
    await _ask(tester, list, 'First question', 'First reply.', 't1');
    await _ask(tester, list, 'Second question', 'Second reply.', 't2');

    final listTop = tester.getTopLeft(find.byType(MessageList)).dy;

    expect(tester.getRect(find.text('U:Second question')).top - listTop, moreOrLessEquals(16));
  });

  testWidgets('turns are 24 apart and the parts of a turn 16', (tester) async {
    final list = await _showList(tester);
    await _ask(tester, list, 'First question', 'First reply.', 't1');
    await _ask(tester, list, 'Second question', 'Second reply.', 't2');

    final firstReply = tester.getRect(find.text('A:First reply.'));
    final secondQuestion = tester.getRect(find.text('U:Second question'));
    final secondReply = tester.getRect(find.text('A:Second reply.'));

    expect(secondQuestion.top - firstReply.bottom, moreOrLessEquals(24));
    expect(secondReply.top - secondQuestion.bottom, moreOrLessEquals(16));
  });

  testWidgets('a new question taller than the list scrolls to the top with 16 above it', (
    tester,
  ) async {
    final list = await _showList(tester);
    await _ask(tester, list, 'First question', 'First reply.', 't1');
    await _ask(tester, list, _tall, 'Second reply.', 't2');

    final listTop = tester.getTopLeft(find.byType(MessageList)).dy;

    expect(tester.getRect(find.text('U:$_tall')).top - listTop, moreOrLessEquals(16));
  });

  testWidgets('turns stay 24 apart where older messages loaded, with 16 above the oldest', (
    tester,
  ) async {
    final (:router, :controller) = await _showList(
      tester,
      history: [for (var i = 0; i < 30; i++) 'q$i'],
    );
    await tester.pumpAndSettle();
    router.page = ['older'];
    await tester.runAsync(controller.loadOlderMessages);
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();

    final listTop = tester.getTopLeft(find.byType(MessageList)).dy;
    final older = tester.getRect(find.text('U:older'));

    expect(older.top - listTop, moreOrLessEquals(16));
    expect(tester.getRect(find.text('U:q0')).top - older.bottom, moreOrLessEquals(24));
  });

  testWidgets('a footer that shows nothing leaves no gap', (tester) async {
    final list = await _showList(tester, footer: const SizedBox.shrink());
    await _ask(tester, list, 'First question', 'First reply.', 't1');
    await _ask(tester, list, 'Second question', _tall, 't2');
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    final listBottom = tester.getBottomLeft(find.byType(MessageList)).dy;

    expect(listBottom - tester.getRect(find.text('A:$_tall')).bottom, moreOrLessEquals(16));
  });
}

final _tall = List.filled(60, 'line').join('\n');

typedef _List = ({FakeTestRouter router, AgentSessionController controller});

// Shows the list of an open conversation, kept in a channel when it has a [history].
Future<_List> _showList(
  WidgetTester tester, {
  List<String> history = const [],
  Widget? footer,
}) async {
  final (:router, :agents) = await startRouterFor(tester);
  if (history.isNotEmpty) {
    await keepConversationFor(tester, router, agents);
    router.page = history;
  }
  final controller = await openController(tester, agents);
  await show(
    tester,
    MessageList(
      controller: controller,
      userMessageBuilder: (_, message) => Text('U:${message.text}'),
      assistantMessageBuilder: (_, message, _) => Text('A:${message.text}'),
      footer: footer,
    ),
  );
  return (router: router, controller: controller);
}

Future<void> _ask(
  WidgetTester tester,
  _List list,
  String question,
  String reply,
  String turnId,
) async {
  final (:router, :controller) = list;
  await tester.runAsync(() async {
    await controller.createResponse(question);
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': turnId})
      ..send({'type': 'responded', 'turn_id': turnId, 'text': reply});
    await waitUntil(() => controller.messages.value.any((message) => message.text == reply));
  });
  await tester.pumpAndSettle();
}

final _cited = AIMessage(
  id: 'm-cited',
  role: MessageRole.assistant,
  text: 'Here is what I found.',
  sources: const [AISource(id: 's1', title: 'Flutter Docs', url: 'https://docs.flutter.dev')],
);
