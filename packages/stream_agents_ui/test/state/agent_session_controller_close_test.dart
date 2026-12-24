import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_controller.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('dispose from what listens to the controller ends the session', () async {
    _ignoreFlutterErrors();
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    await controller.open();
    controller.addListener(controller.dispose);

    unawaited(controller.createResponse('Where is my order?'));
    await waitUntil(() => _closeCommands(router).isNotEmpty);

    expect(router.asked, isEmpty);
  });

  test('dispose from what listens to the controller runs what goes before the close', () async {
    _ignoreFlutterErrors();
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    await controller.open();
    var ran = 0;
    controller
      ..attachLifecycleHooks(onBeforeClose: () async => ran += 1)
      ..addListener(controller.dispose);

    unawaited(controller.createResponse('Where is my order?'));
    await waitUntil(() => _closeCommands(router).isNotEmpty);

    expect(ran, 1);
  });

  test('dispose without close ends the session', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    await controller.open();

    controller.dispose();
    await waitUntil(() => _closeCommands(router).isNotEmpty);

    expect(_closeCommands(router), hasLength(1));
  });

  test('dispose without close detaches the session with closeOnDispose false', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(
      createSession: agents.chat,
      closeOnDispose: false,
    );
    final session = await controller.open();

    controller.dispose();
    await waitUntil(() => !session.isConnected.value);

    expect(_closeCommands(router), isEmpty);
  });

  test('dispose twice tells what was attached to it once', () {
    final controller = AgentSessionController.preview();
    var disposed = 0;
    controller.attachLifecycleHooks(onDispose: () => disposed += 1);

    controller
      ..dispose()
      ..dispose();

    expect(disposed, 1);
  });

  test('dispose as the connection turns to Connecting ends the session being made', () async {
    _ignoreFlutterErrors();
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(
      createSession: agents.chat,
      startsImmediately: false,
    );
    controller.connection.addListener(controller.dispose);

    await expectLater(controller.open(), throwsA(isA<AIConversationCancelledException>()));
    await waitUntil(() => _closeCommands(router).isNotEmpty);

    expect(_closeCommands(router), hasLength(1));
  });

  test('close from what listens to the controller ends the session once', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(controller.dispose);
    await controller.open();
    controller.addListener(() {
      if (controller.status.value is ThinkingStatusError) unawaited(controller.close());
    });

    router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': 'provider 500'});
    await waitUntil(() => _closeCommands(router).isNotEmpty);
    await controller.close();

    expect(_closeCommands(router), hasLength(1));
  });

  test('close from what listens to the close waits until the session is released', () async {
    final (router: _, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(controller.dispose);
    final session = await controller.open();
    Future<bool>? connected;
    controller.addListener(
      () => connected ??= controller.close().then((_) => session.isConnected.value),
    );

    await controller.close();

    expect(await connected, isFalse);
  });

  test('close from what goes before a dispose waits until the session is released', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    final session = await controller.open();
    late final Future<bool> connected;
    late final bool connectedBefore;
    controller.attachLifecycleHooks(
      onBeforeClose: () async {
        connected = controller.close().then((_) => session.isConnected.value);
        // Long enough for a close that doesn't wait for this to release the session.
        await Future<void>.delayed(const Duration(milliseconds: 100));
        connectedBefore = session.isConnected.value;
      },
    );

    controller.dispose();
    await controller.close();

    expect((connectedBefore, await connected), (true, false));
    expect(_closeCommands(router), hasLength(1));
  });

  test('close from what listens to the status leaves nothing reconnecting', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(controller.dispose);
    controller.attachLifecycleHooks(onBeforeClose: pumpEventQueue);
    await controller.createResponse('Where is my order?');
    _streamReply(router);
    await waitUntil(() => controller.status.value is ThinkingStatusStreaming);
    router.socketGate = Completer<void>();
    controller.status.addListener(() => unawaited(controller.close()));

    await router.latestSocket.drop();
    await waitUntil(() => controller.session == null);
    await controller.close();

    expect(controller.isReconnecting.value, isFalse);
    router.socketGate!.complete();
  });

  test('close from what listens to the activity leaves the status Idle', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(controller.dispose);
    await controller.createResponse('Where is my order?');
    // ignore: deprecated_member_use_from_same_package, set before the status.
    controller.activity.addListener(() => unawaited(controller.close()));

    _streamReply(router);
    await waitUntil(() => controller.session == null);
    await controller.close();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('close from what listens to the messages clears a question that failed to send', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(controller.dispose);
    router.failResponses = 500;
    await controller.createResponse('Where is my order?');
    final failed = controller.pendingMessage.value;
    controller.messages.addListener(() => unawaited(controller.close()));

    _streamReply(router);
    await waitUntil(() => controller.session == null);
    await controller.close();

    expect(failed, isNotNull);
    expect(controller.pendingMessage.value, isNull);
  });
}

Iterable<Object?> _closeCommands(FakeTestRouter router) =>
    router.commands.where((command) => command['type'] == 'close');

void _streamReply(FakeTestRouter router) => router.latestSocket
  ..send({'type': 'responding', 'turn_id': 't1'})
  ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});

// Disposing a notifier while it tells its listeners is reported in debug builds.
void _ignoreFlutterErrors() {
  final onError = FlutterError.onError;
  FlutterError.onError = (_) {};
  addTearDown(() => FlutterError.onError = onError);
}

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}
