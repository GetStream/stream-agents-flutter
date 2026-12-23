// Goes with the deprecated members in 1.0.0.
// ignore_for_file: deprecated_member_use_from_same_package, the deprecated members are what this tests.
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

  test('canSend is true until closed', () async {
    final (router: _, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    final before = controller.canSend;

    await controller.close();

    expect(before, isTrue);
    expect(controller.canSend, isFalse);
  });

  test('canRetry and canClearError are true for a question that failed to send', () async {
    final (:router, :agents) = await startRouter();
    router.failResponses = 500;
    final controller = sessionController(agents.chat);

    await controller.createResponse('Where is my order?');

    expect(controller.canRetry, isTrue);
    expect(controller.canClearError, isTrue);
  });

  test('canRetry is false for the agent failing to answer', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();

    router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': 'provider 500'});
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(controller.canRetry, isFalse);
  });

  test('canClearError is false for a failure to open', () async {
    final controller = sessionController(
      () async => throw const RouterException(503, 'unavailable'),
    );
    await expectLater(controller.open(), throwsA(isA<RouterException>()));

    expect(controller.canClearError, isFalse);
  });

  test('retryOpen opens again after a failure to open', () async {
    final (:router, :agents) = await startRouter();
    router.failGet = true;
    final controller = sessionController(() => agents.sessions.attach('s1', start: false));
    await expectLater(controller.open(), throwsA(isA<RouterException>()));
    router.failGet = false;

    await controller.retryOpen();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('retryOpen shows another failure to open in error rather than throwing', () async {
    final controller = sessionController(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await controller.retryOpen();

    expect(controller.error.value, isA<RouterException>());
  });

  test('send asks the agent', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);

    await controller.send('Where is my order?');

    expect(questionsOf(router), ['Where is my order?']);
  });

  test('stop ends the wait for a reply', () async {
    final (router: _, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.createResponse('Where is my order?');

    await controller.stop();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('authorizeTool opens the sign-in page the reply shows', () async {
    final opened = <String>[];
    final controller = AgentSessionController.preview(
      messages: [
        AIMessage(id: 'm1', role: MessageRole.assistant, text: '', parts: [_signIn]),
      ],
      onSignIn: (url) async {
        opened.add(url);
        return true;
      },
    );
    addTearDown(controller.dispose);

    await controller.authorizeTool(_signIn.toolCall!);

    expect(opened, ['https://auth.example/linear']);
  });

  test('a preview made with an activity shows its label and skills', () {
    final controller = AgentSessionController.preview(
      status: const ThinkingStatusThinking(),
      activity: const AIAgentActivity(
        state: AIAgentActivityState.checkingExternalSources,
        skills: ['web_search'],
      ),
    );
    addTearDown(controller.dispose);

    expect(
      controller.status.value,
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('a preview made with an error shows it as a failure to open', () {
    const error = TransportException('no internet');

    final controller = AgentSessionController.preview(error: error);
    addTearDown(controller.dispose);

    expect(
      controller.connection.value,
      isA<SessionConnectionFailed>().having((failed) => failed.cause, 'cause', error),
    );
  });

  test('retryOpen of a preview that failed to open makes it ready', () async {
    final controller = AgentSessionController.preview(
      error: const TransportException('no internet'),
    );
    addTearDown(controller.dispose);

    await controller.retryOpen();

    expect(controller.error.value, isNull);
    expect(controller.connection.value, const SessionConnectionReady());
  });
}

final _signIn = MessagePart(
  id: 'c1',
  kind: MessagePartKind.toolCall,
  payload: const {
    'id': 'c1',
    'name': 'linear__list_issues',
    'status': 'awaiting_authorization',
    'authorization': {'title': 'Connect Linear', 'url': 'https://auth.example/linear'},
  },
);
