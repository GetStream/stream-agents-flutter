import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_assistant/agent_chat.dart';
import 'package:flutter_assistant/device_tools.dart';
import 'package:flutter_assistant/trip_components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

// The only fake of Stream Chat's server is the UI package's, which doesn't export its test support.
import '../../../packages/stream_agents_ui/test/support/fake_stream_chat.dart';
import 'support/fake_router.dart';
import 'support/fake_sessions.dart';

void main() {
  group('AgentChat.reasoningEffortOf', () {
    test('is high for Think harder', () {
      final option = ChatOption(id: AgentChat.thinkHarder, text: 'Think harder');

      expect(AgentChat.reasoningEffortOf(option), 'high');
    });

    test('is none for another option or for none', () {
      final option = ChatOption(id: 'other', text: 'Other');

      expect(AgentChat.reasoningEffortOf(option), isNull);
      expect(AgentChat.reasoningEffortOf(null), isNull);
    });

    test('requestOptionsFor maps Think harder to reasoningEffort high', () {
      final option = ChatOption(id: AgentChat.thinkHarder, text: 'Think harder');
      final request = AIRequestContext(text: 'Plan a trip', chatOption: option);

      expect(AgentChat.requestOptionsFor(request).reasoningEffort, 'high');
    });
  });

  group('AgentChat', () {
    late FakeSessions sessions;

    setUp(() async => sessions = await FakeSessions.onRouter());
    tearDown(() => sessions.dispose());

    /// Closes [chat] once the test is over, before the router goes.
    AgentChat closing(AgentChat chat) {
      addTearDown(() async {
        await chat.close();
        chat.dispose();
      });
      return chat;
    }

    test('forwards Think harder reasoning effort through AgentSessionController', () async {
      final thinkHarder = ChatOption(id: AgentChat.thinkHarder, text: 'Think harder');
      final chat = closing(AgentChat(null, agents: sessions.agents));

      await chat.controller.createResponse('Plan a weekend in Ohrid', chatOption: thinkHarder);

      expect(sessions.askedBodies.single['text'], 'Plan a weekend in Ohrid');
      expect(sessions.askedBodies.single['reasoning_effort'], 'high');
    });

    test('a new conversation opens its session as its first message is written', () async {
      final chat = closing(AgentChat(null, agents: sessions.agents));

      chat.composer.text = 'Plan a weekend';

      expect(chat.controller.connection.value, const SessionConnectionConnecting());
    });

    test('a conversation from the list does not open as something is written', () async {
      final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));

      chat.composer.text = 'Plan a weekend';

      expect(chat.controller.connection.value, const SessionConnectionIdle());
    });

    test("sends a tap in a reply's UI as its label with the action", () async {
      final chat = closing(AgentChat(null, agents: sessions.agents));
      const action = AIUIAction(
        messageId: 'm1',
        format: AIUIFormat.openUI,
        name: 'continue_conversation',
        label: 'Book the terrace',
        payload: {'table': 'T4'},
      );

      await chat.ui.send(action);

      expect(sessions.askedBodies.single['text'], 'Book the terrace');
      expect(sessions.askedBodies.single['ui_action'], action.json);
    });

    test("close deletes a new conversation's session that was opened and never used", () async {
      final chat = AgentChat(null, agents: sessions.agents);
      await chat.controller.open();

      await chat.close();
      chat.dispose();

      expect(sessions.deleted, ['s1']);
    });

    test(
      'a new conversation tells its session once something is asked, and keeps it on close',
      () async {
        final started = <String>[];
        final chat = AgentChat(null, agents: sessions.agents, onSessionStarted: started.add);
        await chat.controller.open();
        expect(started, isEmpty);

        await chat.controller.createResponse('Plan a weekend in Ohrid');
        expect(started, ['s1']);

        await chat.close();
        chat.dispose();
        expect(sessions.deleted, isEmpty);
      },
    );

    /// Asks in a new conversation, and closes it before the chat shows the question.
    Future<void> closeWhileAsking(
      String text, {
      List<ComposerAttachment> attachments = const [],
    }) async {
      // Kept in a channel, which doesn't show the question yet.
      final streamChat = await FakeStreamChat.start(answers: [ChatAnswer.connect]);
      addTearDown(streamChat.close);
      sessions.answer('POST /v1/agents/sessions', 201, {
        ...sessionJson('s1'),
        'conversation_id': 'messaging:c1',
      });
      final agents = StreamAgents(url: sessions.url, customerId: 'acme', apiKey: 'key')
        // ignore: invalid_use_of_internal_member
        ..backend.chatUrl = streamChat.url
        ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
      addTearDown(() async {
        await agents.disconnect();
        agents.close();
      });
      final chat = AgentChat(null, agents: agents);
      await chat.controller.open();
      final posted = Completer<void>();
      sessions.holdRoute('POST /v1/agents/sessions/s1/responses', posted.future);
      final asking = chat.controller.createResponse(text, attachments: attachments);
      await until(() => sessions.asked == 1);

      await chat.close();
      // Again, as disposing does.
      await chat.close();
      chat.dispose();

      posted.complete();
      await asking;
    }

    test('a new conversation closed while its question is posted is kept', () async {
      await closeWhileAsking('Plan a weekend in Ohrid');

      expect(sessions.deleted, isEmpty);
    });

    test('a new conversation closed while its photo is still read is deleted', () async {
      final photo = Completer<Uint8List>();
      final chat = AgentChat(null, agents: sessions.agents);
      await chat.controller.open();
      final asking = chat.controller.createResponse(
        '',
        attachments: [
          ComposerAttachment.fromLoader(name: 'ohrid.jpg', readBytes: () => photo.future),
        ],
      );

      await chat.close();
      chat.dispose();
      photo.complete(base64Decode(_pixel));
      await asking;

      expect(sessions.asked, 0);
      expect(sessions.deleted, ['s1']);
    });

    test('a new conversation closed while a photo with no text is posted is kept', () async {
      final photo = ComposerAttachment.fromBytes(name: 'ohrid.jpg', bytes: base64Decode(_pixel));

      await closeWhileAsking('', attachments: [photo]);

      expect(sessions.deleted, isEmpty);
    });

    test('a new conversation whose photo the router failed on is kept', () async {
      sessions.answer('POST /v1/agents/sessions/s1/responses', 500);
      final photo = ComposerAttachment.fromBytes(name: 'ohrid.jpg', bytes: base64Decode(_pixel));
      final chat = AgentChat(null, agents: sessions.agents);
      await chat.controller.createResponse('', attachments: [photo]);

      await chat.close();
      chat.dispose();

      // The router may have taken it before it failed.
      expect(sessions.deleted, isEmpty);
    });

    group('a seat selector', () {
      const tables = <DiningTableItem>[
        (id: 'T1', zone: 'Cliff Terrace', seats: 2, available: false),
        (id: 'T4', zone: 'Harbor Window', seats: 4, available: true),
      ];
      const terrace = <DiningTableItem>[(id: 'T1', zone: 'Terrace', seats: 2, available: true)];
      const garden = <DiningTableItem>[(id: 'T1', zone: 'Garden', seats: 2, available: true)];

      const tools = 'POST /v1/agents/sessions/s1/tools';
      const removal = 'DELETE /v1/agents/sessions/s1/tools/reserve_table';

      /// Offers [tables] from reply m1, as its card does once it is written, and waits for the
      /// tool to be added.
      Future<void> offer(AgentChat chat) async {
        chat.offer('m1', tables);
        await until(() => sessions.routes.contains(tools));
      }

      /// Has the router call `reserve_table` for [tableId] in [zone], allows it as the person
      /// would, and returns the result sent back.
      Future<Map<String, Object?>> call(
        AgentChat chat,
        String tableId,
        String zone, {
        String id = 'c1',
      }) async {
        bool answered(String m) => m.contains('"tool_result"') && m.contains('"$id"');
        (await sessions.socket()).add(
          jsonEncode({
            'type': 'tool_call',
            'id': id,
            'name': SeatSelectorComponent.reserveTableTool,
            'arguments': jsonEncode({
              'table_id': tableId,
              'zone': zone,
              'when': 'tonight at 8pm',
              'summary': '$tableId in $zone, for 4, tonight at 8pm',
            }),
          }),
        );
        final session = chat.session!;
        await until(() => session.approvals.value.any((request) => request.call.id == id));
        session.decide(id, allowed: true);
        await until(() => sessions.said.any(answered));
        return jsonDecode(sessions.said.lastWhere(answered)) as Map<String, Object?>;
      }

      test('brings its tool to the session once, however often it shows', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();

        await offer(chat);
        chat.offer('m1', tables);
        // A booking's round trip comes after any change of the tool the second offer asked for.
        await call(chat, 'T4', 'Harbor Window');

        expect(sessions.routes.where((r) => r == tools), hasLength(1));
      });

      test('a card shown while its conversation opens brings its tool once it is open', () async {
        final socketOpens = Completer<void>();
        sessions.holdSockets(socketOpens.future);
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        final opening = chat.controller.open();
        await until(() => sessions.routes.contains('GET /v1/agents/sessions/s1'));

        chat.offer('m1', tables);
        socketOpens.complete();
        await opening;

        await until(() => sessions.routes.contains(tools));
      });

      test('brings no tool for a card with no free table', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        chat
          ..offer('m1', [(id: 'T1', zone: 'Terrace', seats: 2, available: false)])
          ..offer('m2', garden);
        await until(() => sessions.routes.contains(tools));

        // The tool was added for m2's free table only.
        expect(sessions.routes.where((r) => r == tools), hasLength(1));
        await call(chat, 'T1', 'Garden');
        // Nothing is left to book: m1 has no free table.
        await until(() => sessions.routes.contains(removal));
      });

      test('a card\'s action waiting for its tool is not sent once the chat has closed', () async {
        final added = Completer<void>();
        sessions.holdRoute(tools, added.future);
        final chat = AgentChat('s1', agents: sessions.agents, autoOpen: false);
        await chat.controller.open();
        chat.offer('m1', tables);
        await until(() => sessions.routes.contains(tools));

        final sent = chat.ui.send(
          AIUIAction(
            messageId: 'm1',
            format: AIUIFormat.openUI,
            name: 'select_table',
            label: 'Reserve table T4',
            payload: const {'id': 'T4'},
          ),
        );
        await pumpEventQueue();
        final closed = chat.close();
        added.complete();
        await sent;
        await closed;
        chat.dispose();

        expect(sessions.asked, 0);
      });

      test('a card shown while the tool is being taken back gets it again', () async {
        final taken = Completer<void>();
        sessions.holdRoute(removal, taken.future);
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        await offer(chat);
        await call(chat, 'T4', 'Harbor Window');
        await until(() => sessions.routes.contains(removal));

        chat.offer('m2', [(id: 'K3', zone: 'Garden', seats: 4, available: true)]);
        taken.complete();
        await until(() => sessions.routes.where((r) => r == tools).length == 2);

        expect(
          (await call(chat, 'K3', 'Garden', id: 'c2'))['output'],
          contains('Reserved table K3'),
        );
      });

      test(
        'a card\'s action waiting while the tool is taken back ends once the chat closes',
        () async {
          final taken = Completer<void>();
          sessions.holdRoute(removal, taken.future);
          final chat = AgentChat('s1', agents: sessions.agents, autoOpen: false);
          await chat.controller.open();
          await offer(chat);
          await call(chat, 'T4', 'Harbor Window');
          await until(() => sessions.routes.contains(removal));
          chat.offer('m2', [(id: 'K3', zone: 'Garden', seats: 4, available: true)]);
          final sent = chat.ui.send(
            AIUIAction(
              messageId: 'm2',
              format: AIUIFormat.openUI,
              name: 'select_table',
              label: 'Reserve table K3',
              payload: const {'id': 'K3'},
            ),
          );
          await pumpEventQueue();

          final closed = chat.close();
          taken.complete();

          await sent.timeout(const Duration(seconds: 5));
          await closed;
          chat.dispose();
          // Closed, the action is not asked and the tool is not added again.
          expect(sessions.asked, 0);
          expect(sessions.routes.where((r) => r == tools), hasLength(1));
        },
      );

      test('books the venue whose zone is named when two cards offer the same id', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        chat
          ..offer('m2', garden)
          // Cards are offered as they are built, which need not be the order they were written.
          ..offer('m1', terrace);
        await until(() => sessions.routes.contains(tools));

        await call(chat, 'T1', 'Garden');

        expect(chat.reservations.value['m2']?.table.zone, 'Garden');
        expect(chat.reservations.value['m1'], isNull);
      });

      test('books the newest reply\'s card when two offer the same table', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        final socket = await sessions.socket();
        socket
          ..add(jsonEncode({'type': 'heard', 'text': 'Question 1'}))
          ..add(jsonEncode({'type': 'responded', 'turn_id': 'm1', 'text': 'Terrace tonight'}))
          ..add(jsonEncode({'type': 'heard', 'text': 'Question 2'}))
          ..add(jsonEncode({'type': 'responded', 'turn_id': 'm2', 'text': 'Terrace again'}));
        await until(() => chat.messages.value.any((m) => m.id == 'm2'));
        chat
          // An opened conversation builds its newest replies first.
          ..offer('m2', terrace)
          ..offer('m1', terrace);
        await until(() => sessions.routes.contains(tools));

        await call(chat, 'T1', 'Terrace');

        expect(chat.reservations.value.keys, ['m2']);
      });

      test('books a table whose zone the card wrote with spaces around it', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        chat.offer('m1', [(id: 'T1', zone: ' Terrace ', seats: 2, available: true)]);
        await until(() => sessions.routes.contains(tools));

        final result = await call(chat, 'T1', ' Terrace ');

        expect(result['output'], contains('Reserved table T1'));
      });

      test('books another venue\'s table of the same id once one is booked', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        chat
          ..offer('m1', terrace)
          ..offer('m2', garden);
        await until(() => sessions.routes.contains(tools));
        await call(chat, 'T1', 'Terrace');

        final second = await call(chat, 'T1', 'Garden', id: 'c2');

        expect(second['output'], contains('Reserved table T1'));
        expect(chat.reservations.value['m1']?.table.zone, 'Terrace');
        expect(chat.reservations.value['m2']?.table.zone, 'Garden');
      });

      test('refuses a second booking of a booked card', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        chat
          ..offer('m1', terrace)
          ..offer('m2', garden);
        await until(() => sessions.routes.contains(tools));
        await call(chat, 'T1', 'Terrace');

        final second = await call(chat, 'T1', 'Terrace', id: 'c2');

        expect(second['error'], contains('T1 in Terrace is not a free table'));
        expect(second['error'], contains('T1 (Garden)'));
        expect(chat.reservations.value['m2'], isNull);
      });

      test('reserves a free table, keeps the booking and takes its tool back', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        await offer(chat);

        final result = await call(chat, 'T4', 'Harbor Window');

        expect(result['output'], contains('Reserved table T4'));
        expect(result['error'], isEmpty);
        expect(chat.reservations.value['m1']?.table.id, 'T4');
        expect(chat.reservations.value['m1']?.when, 'tonight at 8pm');
        await until(() => sessions.routes.contains(removal));
      });

      test('refuses a taken table, naming the free ones, and keeps its tool', () async {
        final chat = closing(AgentChat('s1', agents: sessions.agents, autoOpen: false));
        await chat.controller.open();
        await offer(chat);

        final result = await call(chat, 'T1', 'Cliff Terrace');

        expect(
          result['error'],
          allOf(
            contains('T1 in Cliff Terrace is not a free table'),
            contains('T4 (Harbor Window)'),
          ),
        );
        expect(chat.reservations.value, isEmpty);
        // The tool is still there to reserve a free table.
        expect(
          (await call(chat, 'T4', 'Harbor Window', id: 'c2'))['output'],
          contains('Reserved table T4'),
        );
      });

      // Booking on the chat let go of would throw from its disposed notifier instead.
      test('refuses a booking that arrives after the chat was let go of', () async {
        final chat = AgentChat('s1', agents: sessions.agents, autoOpen: false);
        chat.offer('m1', tables);
        await chat.close();
        chat.dispose();

        expect(
          () => chat.reserve('T4', 'Harbor Window', 'tonight at 8pm'),
          throwsA(isA<ToolFailure>()),
        );
      });
    });
  });
}

// A photo of one pixel.
const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
