// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('VoiceController, deprecated', () {
    late VoiceTestRouter router;
    late StreamAgents agents;

    setUp(() async {
      router = await VoiceTestRouter.start();
      agents = StreamAgents(url: router.url, customerId: 'acme')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    });

    tearDown(() async {
      agents.close();
      await router.close();
    });

    /// A call on a chat, with a tool's question waiting.
    Future<VoiceController> asked() async {
      final chat = await agents.chat(
        tools: [
          AgentTool(
            name: 'book_flight',
            description: 'Book a flight',
            approval: const ToolApproval('Book flight?'),
            run: (_) => 'booked',
          ),
        ],
      );
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();
      router.latestSocket.send({
        'type': 'tool_call',
        'id': 'call-1',
        'name': 'book_flight',
        'arguments': '{}',
        'run': true,
      });
      await waitUntil(() => controller.pendingApproval.value != null);
      return controller;
    }

    bool answered({required bool allowed, String summary = ''}) => router.commands.any(
      (c) =>
          c['type'] == 'tool_approval' &&
          c['tool_call_id'] == 'call-1' &&
          c['allowed'] == allowed &&
          (c['summary'] ?? '') == summary,
    );

    test('leave hangs up', () async {
      final chat = await agents.chat();
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();

      await controller.leave();

      expect(controller.voiceSession, isNull);
      expect(router.voiceStoppedIds, ['s1']);
    });

    test('approve allows the request it is given', () async {
      final controller = await asked();

      await controller.approve(controller.pendingApproval.value!);

      await waitUntil(() => answered(allowed: true));
      expect(controller.pendingApproval.value, isNull);
    });

    test('decline declines the request it is given, with its summary', () async {
      final controller = await asked();

      await controller.decline(controller.pendingApproval.value!, summary: 'Too expensive');

      await waitUntil(() => answered(allowed: false, summary: 'Too expensive'));
      expect(controller.pendingApproval.value, isNull);
    });

    test('standalone starts a voice session with its agent, tools and options', () async {
      final saveReminder = AgentTool(
        name: 'save_reminder',
        description: 'Save a reminder.',
        parameters: const {'title': ToolParam.string('Reminder title')},
        run: (args) => 'Saved ${args.string('title')}',
      );
      final fromOptions = AgentTool(name: 'ping', description: 'Ping.', run: (_) => 'pong');

      final controller = VoiceController.standalone(
        agents: agents,
        agent: 'voice-agent',
        tools: [saveReminder],
        options: SessionOptions(incognito: true, tools: [fromOptions]),
      );
      addTearDown(controller.dispose);

      await controller.start();

      final created = router.createdBodies.single;
      expect(created['agent'], 'voice-agent');
      expect(created['incognito'], isTrue);
      final declaredTools = created['tools']! as List<Object?>;
      expect(declaredTools.map((tool) => (tool! as Map<String, Object?>)['name']), [
        'ping',
        'save_reminder',
      ]);
    });
  });
}
