// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question is sent without the spaces around it', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse('  Where is my order?  ');

    expect(questionsOf(router), ['Where is my order?']);
  });

  test('a question of only spaces is not sent', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse('   ');

    expect(router.asked, isEmpty);
  });

  test('a question asked after close is not sent', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();
    await controller.close();

    await controller.createResponse('Where is my order?');

    expect(router.asked, isEmpty);
  });

  test('a question is sent with its reasoning effort', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse('Where is my order?', reasoningEffort: 'high');

    expect(router.asked.single['reasoning_effort'], 'high');
  });

  test("a question is sent with its chat option's reasoning effort", () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse('Where is my order?', chatOption: _thinkHarder);

    expect(router.asked.single['reasoning_effort'], 'high');
  });

  test("a question's own reasoning effort comes before its chat option's", () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse(
      'Where is my order?',
      chatOption: _thinkHarder,
      reasoningEffort: 'low',
    );

    expect(router.asked.single['reasoning_effort'], 'low');
  });

  test('Retry sends a question with its reasoning effort again', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();
    router.failResponses = 500;
    await controller.createResponse('Where is my order?', reasoningEffort: 'high');
    router.failResponses = null;

    await controller.retry();

    expect(router.asked.last['reasoning_effort'], 'high');
  });

  test('a UI action is sent with its label and payload', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.createResponse(_pickSeat.label, uiAction: _pickSeat.json);

    expect(
      router.asked.single,
      allOf(containsPair('text', 'Pick seat A1'), containsPair('ui_action', _pickSeat.json)),
    );
  });

  test('a UI action with no label is reported rather than sent', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    final reports = <String>[];
    debugPartIssueReporter = reports.add;
    addTearDown(() => debugPartIssueReporter = null);

    await controller.createResponse('  ', uiAction: _pickSeat.json);

    expect(router.asked, isEmpty);
    expect(reports.single, contains("A UI action wasn't sent"));
  });

  test('a call carries the limit its own tool sets, in writing only', () async {
    final (:router, :agents) = await startRouter();
    AgentTool tool(String name, {Duration? timeout}) =>
        AgentTool(name: name, description: name, timeout: timeout, run: (_) => 'ok');
    final controller = sessionController(
      () => agents.chat(
        options: SessionOptions(
          toolTimeout: const Duration(seconds: 30),
          tools: [
            tool('get_location', timeout: const Duration(seconds: 45)),
            tool('add_reminder'),
          ],
        ),
      ),
    );
    await controller.open();
    router.latestSocket.send({'type': 'responding', 'turn_id': 't1'});
    for (final name in ['get_location', 'add_reminder', 'web_search']) {
      router.latestSocket.send({
        'type': 'tool_call.started',
        'turn_id': 't1',
        'tool_call_id': name,
        'tool': name,
        'status': 'waiting',
      });
    }
    await waitUntil(() => controller.activeToolCalls.value.length == 3);
    expect(controller.activeToolCalls.value.map((call) => call.timeout), [
      const Duration(seconds: 45),
      null,
      null,
    ]);

    // On a call the time starts only once the person said yes.
    router.latestSocket.send({'type': 'joined', 'on_call': true});
    await waitUntil(() => controller.activeToolCalls.value.every((call) => call.timeout == null));
  });

  test('regenerating a reply asks the question before it again', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.createResponse('Where is my order?');
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives tomorrow.'});
    await waitUntil(() => controller.status.value == const ThinkingStatusIdle());

    await controller.regenerate(controller.messages.value.last);

    expect(questionsOf(router), ['Where is my order?', 'Where is my order?']);
  });

  test('canSend is true until closed', () async {
    final (router: _, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    final before = controller.canSend;

    await controller.close();

    expect(before, isTrue);
    expect(controller.canSend, isFalse);
  });

  test('send asks the agent', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.send('Where is my order?');

    expect(questionsOf(router), ['Where is my order?']);
  });
}

const _thinkHarder = ChatOption(id: 'think_harder', title: 'Think harder', reasoningEffort: 'high');

const _pickSeat = AIUIAction(
  messageId: 'm1',
  format: AIUIFormat.openUI,
  name: 'pick_seat',
  label: 'Pick seat A1',
  payload: {'seat': 'A1'},
);
