// Tests exercise internal AIChannelSync directly without exposing it publicly.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/chat/chat_channel.dart';
import 'package:stream_agents_ui/src/chat/chat_connection.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

class _Harness {
  _Harness._(this.router, this.chat, this.agents, this.session);

  final FakeTestRouter router;
  final FakeStreamChat chat;
  final StreamAgents agents;
  final AgentSession session;
  final _cleanups = <void Function()>[];
  final _connections = <ChatConnection>[];

  static Future<_Harness> start() async {
    final router = await FakeTestRouter.start();
    final chat = await FakeStreamChat.start();
    final agents = StreamAgents(url: router.url, apiKey: 'key')
      ..backend.chatUrl = chat.url
      ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
    final session = await agents.sessions.attach('s1');
    return _Harness._(router, chat, agents, session);
  }

  /// The conversation's channel, watched, holding [messages].
  Future<ChatChannel> channelOf([List<Map<String, Object?>> messages = const []]) async {
    chat.page = messages;
    final connection = await ChatConnection.open(
      agents.backend,
      await agents.backend.streamCredentials(),
    );
    _connections.add(connection);
    final channel = ChatChannel(ChannelId.parse('messaging:c1'), connection);
    await channel.start();
    return channel;
  }

  void receive(Map<String, Object?> message) => chat.send(chatEvent('message.new', message));

  void update(Map<String, Object?> message, {String cid = 'messaging:c1'}) =>
      chat.send(chatEvent('message.updated', message, cid: cid));

  void track(void Function() cleanup) => _cleanups.add(cleanup);

  Future<void> dispose() async {
    for (final cleanup in _cleanups.reversed) {
      cleanup();
    }
    _cleanups.clear();
    for (final connection in _connections) {
      await connection.dispose();
    }
    await session.close();
    agents.close();
    await router.close();
    await chat.close();
  }
}

class _Watcher {
  _Watcher(AgentSession session, ChatChannel? channel) {
    sync = AIChannelSync(
      session,
      channel,
      onMessages: (messages, older) {
        this.messages = messages;
        hasOlderMessages = older;
        notifications++;
      },
      onActivity: (activity) => this.activity = activity,
    );
  }

  late final AIChannelSync sync;
  List<AIMessage> messages = const [];
  bool hasOlderMessages = false;
  AIAgentActivity? activity;
  int notifications = 0;
}

Future<void> _withHarness(Future<void> Function(_Harness h) body) async {
  final harness = await _Harness.start();
  try {
    await body(harness);
  } finally {
    await harness.dispose();
  }
}

void main() {
  group('AIChannelSync', () {
    test(
      'syncs channel messages, live reasoning, streamed UI, and preserves unchanged snapshots',
      () async {
        // Excludes deleted and shadowed messages, appends incoming messages, and preserves
        // unchanged instances.
        await _withHarness((h) async {
          final channel = await h.channelOf([
            _question('q1'),
            chatMessage('gone', text: 'Deleted', deleted: true),
            chatMessage('muted', text: 'Banned', author: 'banned', shadowed: true),
          ]);
          final watcher = _Watcher(h.session, channel);
          h.track(watcher.sync.disconnect);
          expect([for (final m in watcher.messages) m.id], ['q1']);
          final before = watcher.messages.single;

          h.receive(_reply('m1', text: 'It ships on Friday.'));
          await waitUntil(() => watcher.messages.length == 2);

          expect([for (final m in watcher.messages) m.id], ['q1', 'm1']);
          expect(watcher.messages.first, same(before));
        });

        // Assembles live reasoning windows for this channel while ignoring other channels.
        await _withHarness((h) async {
          final channel = await h.channelOf([
            _reply('m1', generating: true, attachments: [_thinking]),
          ]);
          final watcher = _Watcher(h.session, channel);
          h.track(watcher.sync.disconnect);
          final before = watcher.messages.single;

          h.update(
            _reply('m1', generating: true, reasoning: (0, 'Forged.')),
            cid: 'messaging:elsewhere',
          );
          // Sent after it over the same socket, so read once the forged one was.
          h.receive(_reply('m2', text: 'Still here.'));
          await waitUntil(() => watcher.messages.length == 2);
          expect(watcher.messages.first, same(before));

          for (final (offset, text) in [(0, 'Checking '), (9, 'the refund policy.')]) {
            h.update(
              _reply('m1', generating: true, attachments: [_thinking], reasoning: (offset, text)),
            );
          }

          await waitUntil(() {
            final reply = watcher.messages.first;
            return reply.reasoningText(reply.parts.single.reasoning!) ==
                'Checking the refund policy.';
          });
        });

        // Overlays socket-streamed UI over a reply being written.
        await _withHarness((h) async {
          final channel = await h.channelOf([
            _reply(
              'm1',
              generating: true,
              extraData: {
                'support_runtime': {'turn_id': 't1'},
              },
            ),
          ]);
          final watcher = _Watcher(h.session, channel);
          h.track(watcher.sync.disconnect);
          final socket = await h.router.firstSocket;

          socket
            ..sendRaw('{"type":"responding","turn_id":"t1"}')
            ..sendRaw(
              '{"type":"ui_delta","turn_id":"t1","format":"openui","version":"1",'
              r'"delta":"root = Card()\n"}',
            );

          await waitUntil(
            () => '${watcher.messages.single.parts.lastOrNull?.ui?.content}'.contains('Card()'),
          );
        });
      },
    );

    test(
      'coalesces updates, invalidates cache on reasoning growth, and respects disconnect',
      () async {
        await _withHarness((h) async {
          final channel = await h.channelOf([
            _reply('m1', generating: true, attachments: [_thinking]),
          ]);
          final watcher = _Watcher(h.session, channel);
          h.track(watcher.sync.disconnect);
          await pumpEventQueue();

          final beforeCount = watcher.notifications;
          final before = watcher.messages.single;

          h.update(
            _reply(
              'm1',
              text: 'Checking now.',
              generating: true,
              attachments: [_thinking],
              reasoning: (0, 'First thought.'),
            ),
          );
          // It comes over a real socket, which pumping does not wait for. Pumped once it is here,
          // so a second notification of the same update would be counted too.
          await waitUntil(() => watcher.notifications > beforeCount);
          await pumpEventQueue();

          expect(watcher.notifications - beforeCount, 1);
          final afterFirst = watcher.messages.single;
          expect(afterFirst, isNot(before));
          expect(afterFirst.text, 'Checking now.');
          expect(afterFirst.reasoningText(afterFirst.parts.single.reasoning!), 'First thought.');

          h.update(
            _reply(
              'm1',
              text: 'Checking now.',
              generating: true,
              attachments: [_thinking],
              reasoning: (14, ' Second thought.'),
            ),
          );
          await waitUntil(() => watcher.notifications > beforeCount + 1);

          final afterSecond = watcher.messages.single;
          expect(afterSecond, isNot(afterFirst));
          expect(
            afterSecond.reasoningText(afterSecond.parts.single.reasoning!),
            'First thought. Second thought.',
          );
        });

        // Disconnecting stops updates, and lets the channel go.
        await _withHarness((h) async {
          final channel = await h.channelOf([_question('q1')]);
          final watcher = _Watcher(h.session, channel);

          watcher.sync.disconnect();
          h.receive(_reply('m1', text: 'It ships on Friday.'));
          await Future<void>.delayed(const Duration(milliseconds: 200));

          expect([for (final m in watcher.messages) m.id], ['q1']);
          expect([for (final m in channel.state.messages) m.id], ['q1']);
        });
      },
    );

    test('memoizes incognito turns and opens unwatched sessions cleanly', () async {
      await _withHarness((h) async {
        final watcher = _Watcher(h.session, null);
        h.track(watcher.sync.disconnect);
        final socket = await h.router.firstSocket;

        socket
          ..sendRaw('{"type":"responding","turn_id":"t1"}')
          ..sendRaw(
            '{"pending_work":false,"type":"responded","turn_id":"t1",'
            '"text":"First answer.","time_to_first_token_ms":50}',
          );
        await waitUntil(() => watcher.messages.lastOrNull?.text == 'First answer.');
        final firstTurn = watcher.messages.single;

        await h.session.responses.create('Follow up');
        await waitUntil(() => watcher.messages.length == 2);
        final userTurn = watcher.messages.last;
        expect(watcher.messages.first, same(firstTurn));

        socket
          ..sendRaw('{"type":"responding","turn_id":"t2"}')
          ..sendRaw(
            '{"pending_work":false,"type":"responded","turn_id":"t2",'
            '"text":"Second answer.","time_to_first_token_ms":50}',
          );
        await waitUntil(() => watcher.messages.lastOrNull?.text == 'Second answer.');

        expect(watcher.messages[0], same(firstTurn));
        expect(watcher.messages[1], same(userTurn));
      });

      await _withHarness((h) async {
        final unwatched = await h.agents
            .agent('support')
            .chat(options: const SessionOptions(watch: false));
        final sync = await AIChannelSync.open(unwatched, onMessages: (_, _) {}, onActivity: (_) {});
        h.track(sync.disconnect);
        expect(sync.session, same(unwatched));
      });
    });

    test('tracks activity states including error on llm/sts and unaffected by stt', () async {
      await _withHarness((h) async {
        final watcher = _Watcher(h.session, await h.channelOf());
        h.track(watcher.sync.disconnect);
        final socket = await h.router.firstSocket;

        socket.sendRaw('{"type":"responding","turn_id":"t1"}');
        await waitUntil(
          () => watcher.activity == const AIAgentActivity(state: AIAgentActivityState.thinking),
        );

        socket.sendRaw('{"type":"delegated","skill":"refund_decision"}');
        await waitUntil(
          () =>
              watcher.activity ==
              const AIAgentActivity(
                state: AIAgentActivityState.checkingExternalSources,
                skills: ['refund_decision'],
              ),
        );
      });

      await _withHarness((h) async {
        final watcher = _Watcher(h.session, await h.channelOf());
        h.track(watcher.sync.disconnect);
        final socket = await h.router.firstSocket;

        socket
          ..sendRaw('{"type":"error","context":"llm","error":"provider 500"}')
          ..sendRaw('{"type":"delegated","skill":"refund_decision"}');
        await waitUntil(() => h.session.state is Working);
        await pumpEventQueue();
        expect(watcher.activity?.state, AIAgentActivityState.error);

        socket.sendRaw('{"type":"responding","turn_id":"t2"}');
        await waitUntil(() => watcher.activity?.state == AIAgentActivityState.thinking);
      });

      await _withHarness((h) async {
        final watcher = _Watcher(h.session, await h.channelOf());
        h.track(watcher.sync.disconnect);
        (await h.router.firstSocket).sendRaw(
          '{"type":"error","context":"sts","error":"provider 500"}',
        );
        await waitUntil(() => watcher.activity?.state == AIAgentActivityState.error);
      });

      await _withHarness((h) async {
        final watcher = _Watcher(h.session, await h.channelOf());
        h.track(watcher.sync.disconnect);
        final socket = await h.router.firstSocket;
        var failed = false;
        h.track(h.session.on(AgentEventKind.error, (_) => failed = true).cancel);

        socket
          ..sendRaw('{"type":"responding","turn_id":"t1"}')
          ..sendRaw('{"type":"error","context":"stt","error":"provider 500"}');
        await waitUntil(() => failed);
        await pumpEventQueue();
        expect(watcher.activity?.state, AIAgentActivityState.thinking);
      });
    });

    test('a reply that comes in while the socket is down ends the thinking', () async {
      await _withHarness((h) async {
        final watcher = _Watcher(h.session, await h.channelOf([_question('q1')]));
        h.track(watcher.sync.disconnect);
        final socket = await h.router.firstSocket;
        socket.sendRaw('{"type":"responding","turn_id":"t1"}');
        await waitUntil(() => watcher.activity?.state == AIAgentActivityState.thinking);

        await h.router.goAway();
        await waitUntil(() => !h.session.isConnected.value);
        expect(watcher.activity?.state, AIAgentActivityState.thinking);

        h.receive(_reply('a1', text: 'Hello there, friend!'));
        await waitUntil(() => watcher.activity == null);
      });
    });

    test('paginates older messages with full/short pages and waits on whenIdle', () async {
      final newest = [for (var i = 0; i < 25; i++) _question('q$i')];
      final older = [for (var i = 0; i < 25; i++) 'old$i'];

      for (final (page, more) in [(older, true), (older.sublist(1), false)]) {
        await _withHarness((h) async {
          h.chat.answerQueries(
            (request) => request.query['connection_id'] != null
                ? (201, chatPage(newest), Duration.zero)
                : (201, chatPage([for (final id in page) _question(id)]), Duration.zero),
          );
          final watcher = _Watcher(h.session, await h.channelOf());
          h.track(watcher.sync.disconnect);
          expect(watcher.hasOlderMessages, isTrue);

          await watcher.sync.loadOlderMessages();

          await waitUntil(() => watcher.messages.length == newest.length + page.length);
          final pagination = h.chat.requests.last.body['messages']! as Map<String, Object?>;
          expect((pagination['id_lt'], pagination['limit']), ('q0', 25));
          expect(
            [for (final m in watcher.messages) m.id],
            [...page, for (var i = 0; i < 25; i++) 'q$i'],
          );
          expect(watcher.hasOlderMessages, more);
        });
      }

      // whenIdle waits while channel message is generating and resolves on completion or disconnect.
      await _withHarness((h) async {
        final channel = await h.channelOf([_reply('m1', generating: true)]);
        final watcher = _Watcher(h.session, channel);
        h.track(watcher.sync.disconnect);

        var completed = false;
        final waiting = watcher.sync.whenIdle().then((_) => completed = true);
        await pumpEventQueue();
        expect(completed, isFalse);

        h.update(_reply('m1', text: 'Done.'));
        await waiting;
        expect(completed, isTrue);
      });

      await _withHarness((h) async {
        final channel = await h.channelOf([_reply('m1', generating: true)]);
        final watcher = _Watcher(h.session, channel);

        var completed = false;
        final waiting = watcher.sync.whenIdle().then((_) => completed = true);
        await pumpEventQueue();
        expect(completed, isFalse);

        watcher.sync.disconnect();
        await waiting;
        expect(completed, isTrue);
      });
    });

    test(
      'decideTool answers waiting calls from agent replies and rejects forged/missing calls',
      () async {
        await _withHarness((h) async {
          final watcher = _Watcher(
            h.session,
            await h.channelOf([
              _question('q1'),
              _reply(
                'm1',
                attachments: [_waiting('call-issue')],
                extraData: {
                  'support_runtime': {'command_id': 'cmd-1', 'turn_id': 't1'},
                },
              ),
            ]),
          );
          h.track(watcher.sync.disconnect);

          watcher.sync.decideTool('call-issue', allowed: false);

          expect(await (await h.router.firstSocket).nextCommand(), {
            'type': 'tool_approval',
            'tool_call_id': 'call-issue',
            'allowed': false,
            'request_id': 'cmd-1',
            'turn_id': 't1',
          });
        });

        await _withHarness((h) async {
          final forged = _Watcher(
            h.session,
            await h.channelOf([
              _reply('m1', author: 'mallory', attachments: [_waiting('call-issue')]),
            ]),
          );
          h.track(forged.sync.disconnect);

          expect(
            () => forged.sync.decideTool('call-issue', allowed: true),
            throwsA(isA<ConfigurationException>()),
          );
        });

        await _withHarness((h) async {
          final empty = _Watcher(h.session, await h.channelOf());
          h.track(empty.sync.disconnect);

          expect(
            () => empty.sync.decideTool('call-1', allowed: true),
            throwsA(isA<ConfigurationException>()),
          );
        });
      },
    );
  });

  group('Photos & AgentRequestOptions', () {
    test(
      'encodes ComposerAttachment photos with resizing, concurrency, order, and failures',
      () async {
        for (final (input, expected) in [
          ((2560, 1440), (1280, 720)),
          ((3000, 1), (1280, 1)),
          ((640, 480), (640, 480)),
        ]) {
          final [image] = await Photos.sources([_png(input.$1, input.$2)]);
          final jpeg = img.decodeJpg(_bytesOf(image.url))!;
          expect((jpeg.width, jpeg.height), expected);
        }

        const sizes = [(100, 50), (200, 100), (300, 150), (400, 200), (500, 250)];
        final images = await Photos.sources([for (final (w, h) in sizes) _png(w, h)]);
        expect([
          for (final image in images)
            () {
              final decoded = img.decodeJpg(_bytesOf(image.url))!;
              return (decoded.width, decoded.height);
            }(),
        ], sizes);

        final bad1 = ComposerAttachment.fromBytes(
          bytes: Uint8List.fromList([1, 2, 3]),
          name: 'notes.pdf',
        );
        final bad2 = ComposerAttachment.fromBytes(
          bytes: Uint8List.fromList([4, 5, 6]),
          name: 'broken.bin',
        );
        final result = await Photos.trySources([
          _png(120, 60),
          bad1,
          _png(240, 120),
          bad2,
          _png(360, 180),
        ]);
        expect(result.failed, [same(bad1), same(bad2)]);
        expect(
          [
            for (final image in result.images)
              () {
                final decoded = img.decodeJpg(_bytesOf(image.url))!;
                return (decoded.width, decoded.height);
              }(),
          ],
          [(120, 60), (240, 120), (360, 180)],
        );
        expect(await Photos.trySources(const []), (
          images: const <AgentImage>[],
          failed: const <ComposerAttachment>[],
        ));
      },
    );
  });
}

final _thinking = {
  'type': 'ai_reasoning',
  'custom': {'id': 'r1', 'status': 'streaming', 'preview': 'Checking'},
};

Map<String, Object?> _question(String id) =>
    chatMessage(id, text: 'Where is order A-1042?', author: 'ada');

Map<String, Object?> _reply(
  String id, {
  String text = '',
  bool generating = false,
  String author = 'a1',
  List<Map<String, Object?>> attachments = const [],
  Map<String, Object?> extraData = const {},
  (int, String)? reasoning,
}) => chatMessage(
  id,
  text: text,
  author: author,
  attachments: attachments,
  custom: {
    'ai_generated': true,
    'generating': generating,
    if (reasoning != null) 'reasoning': {'id': 'r1', 'offset': reasoning.$1, 'text': reasoning.$2},
    ...extraData,
  },
);

Map<String, Object?> _waiting(String id) => {
  'type': 'ai_tool_call',
  'custom': {'id': id, 'name': 'issue_refund', 'status': 'awaiting_approval'},
};

ComposerAttachment _png(int width, int height) {
  final image = img.Image(width: width, height: height);
  return ComposerAttachment.fromBytes(
    bytes: Uint8List.fromList(img.encodePng(image)),
    name: '${width}x$height.png',
    mimeType: 'image/png',
  );
}

Uint8List _bytesOf(String dataUrl) {
  final comma = dataUrl.indexOf(',');
  return base64Decode(dataUrl.substring(comma + 1));
}
