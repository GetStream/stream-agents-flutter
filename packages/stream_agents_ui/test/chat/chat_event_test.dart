import 'dart:convert';

import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/chat/chat_connection.dart';
import 'package:stream_agents_ui/src/chat/chat_event.dart';
import 'package:stream_agents_ui/src/chat/chat_ws_codec.dart';
import 'package:stream_agents_ui/src/chat/session_chat.dart';
import 'package:stream_core/stream_core.dart';
import 'package:test/test.dart';

import '../support/chat_fixtures.dart';
import '../support/chat_harness.dart';

void main() {
  group('ChatEvent', () {
    // Stream's v2 socket nests a message's custom data, and each attachment's, under `custom`:
    // the router's marks and steps are read from there.
    test('a reply reads its custom data and steps from where Stream nests them', () {
      final event = readFrame(ChatFixtures.messageNew) as ChatEvent;
      final reply = AIMessage.fromMessage(
        event.message!,
        LiveReasoning(),
        agentId: 'chat-probe-agent',
      );

      expect(event.type, 'message.new');
      expect(event.cid, 'messaging:chat-probe-8bae6591');
      expect(reply.role, MessageRole.assistant);
      expect(reply.isGenerating, isTrue);
      expect(reply.canAsk, isTrue);
      expect(reply.turnId, 't1');
      expect(reply.parts.single.reasoning?.id, 'r1');
      expect(reply.parts.single.reasoning?.preview, 'Thinking');
      expect(
        [for (final a in reply.attachments) (a.kind, '${a.url}', a.name, a.size, a.mimeType)],
        [
          (MessageAttachmentKind.image, 'https://example.com/a.png', 'A picture', null, null),
          (
            MessageAttachmentKind.file,
            'https://example.com/a.pdf',
            'A file',
            1234,
            'application/pdf',
          ),
        ],
      );
    });

    test('a deleted message and a thread reply are told apart', () {
      final soft = readFrame(ChatFixtures.softDeleted) as ChatEvent;
      final hard = readFrame(ChatFixtures.hardDeleted) as ChatEvent;
      final thread = readFrame(ChatFixtures.threadReply) as ChatEvent;
      final fresh = readFrame(ChatFixtures.messageNew) as ChatEvent;

      expect(soft.message?.isDeleted, isTrue);
      expect(soft.isHardDelete, isFalse);
      expect(hard.isHardDelete, isTrue);
      expect(thread.message?.isThreadReply, isTrue);
      expect(fresh.message?.isDeleted, isFalse);
      expect(fresh.message?.isThreadReply, isFalse);
    });

    test('the connection frames say what they are', () {
      final ok = readFrame(ChatFixtures.connectionOK) as HealthCheckFrame;
      final check = readFrame(ChatFixtures.healthCheck) as HealthCheckFrame;
      final refused = readFrame(ChatFixtures.expiredToken) as ConnectionErrorFrame;

      expect(ok.healthCheckInfo.connectionId, '6b12d024-0a92-4402-0300-000000a223f4');
      expect(check.healthCheckInfo.connectionId, '6b12d024-0a92-4402-0300-000000a223f4');
      final failure = StreamApiException.fromApiError(refused.error);
      expect(failure.statusCode, 401);
      expect(failure.isTokenExpired, isTrue);
      expect(failure.message, 'JWTAuth error: token is expired (exp)');
    });

    // A type this SDK does not read still decodes, to be skipped; a frame that is no event is not
    // read at all.
    test('only an object with a type is an event', () {
      expect(
        (readFrame('{"type":"typing.start","cid":"messaging:c1"}') as ChatEvent).type,
        'typing.start',
      );
      for (final frame in ['[1]', '{"cid":"messaging:c1"}', '"text"']) {
        expect(() => readFrame(frame), throwsFormatException, reason: frame);
      }
      expect(() => readFrame('not json'), throwsFormatException);
    });

    test('a request refused for an expired token says so', () {
      final failure = StreamApiException.fromApiError(
        StreamApiError.fromJson(jsonDecode(ChatFixtures.expiredTokenBody) as Map<String, Object?>),
      );

      expect(failure.isTokenExpired, isTrue);
      expect(isRefusal(failure), isTrue);
      expect(failure.moreInfo, 'https://getstream.io/chat/docs/api_errors_response');
    });

    // A file's size is whatever its author wrote: one no integer holds reads as unknown rather
    // than throwing for everybody in the channel.
    test('a file size no integer holds reads as unknown', () {
      for (final size in ['1e400', '-1e400']) {
        final message = ChannelMessage.fromJson(
          jsonDecode(
                '{"id":"m1","attachments":[{"type":"file","asset_url":"https://example.com/a.pdf",'
                '"custom":{"file_size":$size}}]}',
              )
              as Map<String, Object?>,
        )!;

        expect(
          AIMessage.fromMessage(message, LiveReasoning()).attachments.single.size,
          isNull,
          reason: size,
        );
      }
    });

    test('a channel query answer is its messages oldest first', () {
      final page = ChannelMessage.page(jsonDecode(ChatFixtures.query));

      expect([for (final m in page) m.text], ['older 1', 'older 2']);
      expect([for (final m in page) m.authorId], ['chat-probe', 'chat-probe']);
      expect(page.every((m) => !m.isDeleted && !m.isThreadReply), isTrue);
    });

    // An answer that is no channel, such as a proxy's error page, says so rather than reading as
    // an empty channel.
    test('an answer that is not JSON is unreadable', () {
      expect(() => ChannelMessage.page('<html>'), throwsA(isA<UnreadableException>()));
    });

    test('a channel is its type and its id', () {
      final cid = ChannelId.parse('agent:conversation-1');

      expect((cid.type, cid.id, '$cid'), ('agent', 'conversation-1', 'agent:conversation-1'));
      for (final wrong in [
        '',
        'agent',
        ':conversation-1',
        'agent:',
        'agent:..',
        '..:conversation-1',
      ]) {
        expect(() => ChannelId.parse(wrong), throwsA(isA<ConfigurationException>()), reason: wrong);
      }
    });
  });
}
