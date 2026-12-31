import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a composer left generating by another conversation stops with a new controller', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer()..setGenerating(true);

    _controller(agents, composer);

    expect(composer.isGenerating, isFalse);
  });

  test('what listens to the composer starting to generate reads the status as Thinking', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);
    await controller.open();
    final statuses = <ThinkingStatus>[];
    composer.addListener(() => statuses.add(controller.status.value));

    await controller.createResponse('Where is my order?');

    expect(statuses, [const ThinkingStatusThinking()]);
  });

  test('the composer is on send again once the question fails', () async {
    final (:router, :agents) = await _startRouter();
    router.failResponses = 500;
    final composer = _composer();
    final controller = _controller(agents, composer);

    await controller.createResponse('Where is my order?');

    expect(composer.isGenerating, isFalse);
  });

  test('dispose leaves a composer given to the controller usable', () {
    final composer = _composer();

    AgentSessionController.preview(composer: composer).dispose();

    expect(() => composer.text = 'Hi', returnsNormally);
  });

  test('dispose disposes the composer the controller made', () {
    final controller = AgentSessionController.preview();
    final composer = controller.composer;

    controller.dispose();

    expect(() => composer.addListener(() {}), throwsFlutterError);
  });

  test('a question stopped before it was sent goes back into the composer', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);

    final asking = controller.createResponse('Where is my order?');
    await controller.interrupt();
    await asking;

    expect(composer.text, 'Where is my order?');
  });

  test('a question stopped before it was sent leaves what was written since', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);

    final asking = controller.createResponse('Where is my order?');
    await controller.interrupt();
    composer.text = 'And my refund?';
    await asking;

    expect(composer.text, 'And my refund?');
  });

  test('a stopped question asked again for a reply does not go into the composer', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);

    final asking = controller.createResponse('Where is my order?', isRegenerate: true);
    await controller.interrupt();
    await asking;

    expect(composer.text, isEmpty);
  });

  test('a UI action stopped before it was sent does not go into the composer', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);

    final asking = controller.createResponse('Book it', uiAction: const {'name': 'book'});
    await controller.interrupt();
    await asking;

    expect(composer.text, isEmpty);
  });

  test('Dismiss puts a question back into the composer without the photos not read', () async {
    final (:router, :agents) = await _startRouter();
    final composer = _composer();
    final controller = _controller(agents, composer);
    final readable = ComposerAttachment.fromLoader(
      name: 'dog.jpg',
      readBytes: () async => base64Decode(_pixel),
    );
    final unreadable = ComposerAttachment.fromLoader(
      name: 'cat.jpg',
      readBytes: () async => throw const FileSystemException('unreadable'),
    );
    await controller.createResponse('What are these?', attachments: [readable, unreadable]);

    controller.clearError();

    expect(composer.attachments, [readable]);
  });
}

// A PNG of one pixel.
const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

MessageComposerController _composer() {
  final composer = MessageComposerController();
  addTearDown(composer.dispose);
  return composer;
}

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

AgentSessionController _controller(StreamAgents agents, MessageComposerController composer) {
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    startsImmediately: false,
    composer: composer,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return controller;
}
