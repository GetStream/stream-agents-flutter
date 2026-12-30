// Points the agents' chat at the fake.
// ignore_for_file: invalid_use_of_internal_member
import 'dart:async';

import 'package:stream_agents_core/stream_agents_core.dart';

import 'fake_router.dart';
import 'fake_stream_chat.dart';

/// The Stream Chat channel `cid` a conversation of a [FakeTestRouter]'s is kept in, for one test.
///
/// Its history is [FakeTestRouter.page], and [receive] and [remove] change it from then on.
final class FakeChat {
  FakeChat._(this.server, this._agents, this._cid);

  /// Has [agents], made with an API key, read the channel [cid] from a fake of its own, which
  /// answers the sockets opened to it with [answers].
  static Future<FakeChat> use(
    StreamAgents agents,
    FakeTestRouter router, {
    required String cid,
    List<ChatAnswer> answers = const [],
  }) async {
    final server = await FakeStreamChat.start(answers: answers);
    server.answerQueries((request) async {
      if (router.failQuery) return (500, '{"message":"query failed"}', Duration.zero);
      router.queried.add(request.body);
      if (router.queryGate case final gate?) await gate.future;
      if (router.failQuery) return (500, '{"message":"query failed"}', Duration.zero);
      final custom = {if (router.pageFromAgent) 'ai_generated': true};
      return (
        201,
        chatPage([for (final id in router.page) chatMessage(id, text: id, custom: custom)]),
        Duration.zero,
      );
    });
    agents
      ..backend.chatUrl = server.url
      // The chat reads the user off the token.
      ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
    return FakeChat._(server, agents, cid);
  }

  /// The Stream Chat behind the channel.
  final FakeStreamChat server;
  final StreamAgents _agents;
  final String _cid;

  /// Delivers a message of [userId]'s, written by the agent when [fromAgent] is true, carrying
  /// [attachments].
  void receive(
    String id,
    String text, {
    required String userId,
    bool fromAgent = false,
    List<({String type, String id, Map<String, Object?> data})> attachments = const [],
  }) => server.send(
    chatEvent(
      'message.new',
      chatMessage(
        id,
        text: text,
        author: userId,
        custom: {if (fromAgent) 'ai_generated': true},
        attachments: [
          for (final attachment in attachments)
            {
              'type': attachment.type,
              'custom': {'id': attachment.id, ...attachment.data},
            },
        ],
      ),
      cid: _cid,
    ),
  );

  /// Removes message [id] for good.
  void remove(String id) => server.send(
    chatEvent('message.deleted', chatMessage(id, deleted: true), cid: _cid, hard: true),
  );

  Future<void> dispose() async {
    await _agents.disconnect();
    await server.close();
  }
}
