import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_chat/stream_chat.dart' as stream;

/// A Stream Chat client on [url], connected as `ada` and handed to [agents], whose channel `cid`
/// takes messages from [FakeChat.receive] in place of a socket.
final class FakeChat {
  FakeChat._(this._client, this._cid);

  static Future<FakeChat> use(StreamAgents agents, Uri url, {required String cid}) async {
    final client = stream.StreamChatClient('stream-key', baseURL: url.toString());
    await client.connectUser(
      stream.User(id: 'ada'),
      'eyJhbGciOiJIUzI1NiJ9.eyJ1c2VyX2lkIjoiYWRhIn0.c2ln',
      connectWebSocket: false,
    );
    agents.useChat(client);
    return FakeChat._(client, cid);
  }

  final stream.StreamChatClient _client;
  final String _cid;

  /// Delivers a message of [userId]'s, written by the agent when [fromAgent] is true, carrying
  /// [attachments].
  void receive(
    String id,
    String text, {
    required String userId,
    bool fromAgent = false,
    List<({String type, String id, Map<String, Object?> data})> attachments = const [],
  }) => _client.handleEvent(
    stream.Event(
      type: stream.EventType.messageNew,
      cid: _cid,
      message: stream.Message(
        id: id,
        text: text,
        user: stream.User(id: userId),
        attachments: [
          for (final attachment in attachments)
            stream.Attachment(type: attachment.type, id: attachment.id, extraData: attachment.data),
        ],
        extraData: {if (fromAgent) 'ai_generated': true},
      ),
    ),
  );

  /// Removes message [id] for good.
  void remove(String id) => _client.handleEvent(
    stream.Event(
      type: stream.EventType.messageDeleted,
      cid: _cid,
      hardDelete: true,
      message: stream.Message(id: id),
    ),
  );

  Future<void> dispose() => _client.dispose();
}
