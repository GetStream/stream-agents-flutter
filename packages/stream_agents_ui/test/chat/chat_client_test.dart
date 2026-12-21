// Tests exercise the internal chat client directly.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:convert';

import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/channel_state.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/chat/chat_channel.dart';
import 'package:stream_agents_ui/src/chat/chat_connection.dart';
import 'package:stream_agents_ui/src/chat/chat_event.dart';
import 'package:stream_agents_ui/src/chat/chat_ws_codec.dart';
import 'package:stream_agents_ui/src/chat/session_chat.dart';
import 'package:stream_core/stream_core.dart';
import 'package:test/test.dart';

import '../support/chat_fixtures.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

void main() {
  group('ChatEvent', () {
    // Stream's v2 socket nests a message's custom data, and each attachment's, under `custom`:
    // the router's marks and steps are read from there.
    test('a reply reads its custom data and steps from where Stream nests them', () {
      final event = _read(ChatFixtures.messageNew) as ChatEvent;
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
      final soft = _read(ChatFixtures.softDeleted) as ChatEvent;
      final hard = _read(ChatFixtures.hardDeleted) as ChatEvent;
      final thread = _read(ChatFixtures.threadReply) as ChatEvent;
      final fresh = _read(ChatFixtures.messageNew) as ChatEvent;

      expect(soft.message?.isDeleted, isTrue);
      expect(soft.isHardDelete, isFalse);
      expect(hard.isHardDelete, isTrue);
      expect(thread.message?.isThreadReply, isTrue);
      expect(fresh.message?.isDeleted, isFalse);
      expect(fresh.message?.isThreadReply, isFalse);
    });

    test('the connection frames say what they are', () {
      final ok = _read(ChatFixtures.connectionOK) as HealthCheckFrame;
      final check = _read(ChatFixtures.healthCheck) as HealthCheckFrame;
      final refused = _read(ChatFixtures.expiredToken) as ConnectionErrorFrame;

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
        (_read('{"type":"typing.start","cid":"messaging:c1"}') as ChatEvent).type,
        'typing.start',
      );
      for (final frame in ['[1]', '{"cid":"messaging:c1"}', '"text"']) {
        expect(() => _read(frame), throwsFormatException, reason: frame);
      }
      expect(() => _read('not json'), throwsFormatException);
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

  group('ChannelState', () {
    test('a page shorter than asked for is the whole channel', () {
      final state = ChannelState()..loadLatest(_held(['m1', 'm2']), limit: 3);

      expect(_ids(state), ['m1', 'm2']);
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    test('older pages come before the oldest held until one is short', () {
      final state = ChannelState()..loadLatest(_held(['m4', 'm5', 'm6']), limit: 3);
      expect(state.hasLoadedAllPrevious, isFalse);

      expect(state.loadOlder(_held(['m1', 'm2', 'm3']), before: 'm4', limit: 3), isTrue);
      expect(state.hasLoadedAllPrevious, isFalse);
      // One already held, as a page that overlaps, is not shown twice.
      expect(state.loadOlder(_held(['m0', 'm1']), before: 'm1', limit: 3), isTrue);

      expect(_ids(state), ['m0', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6']);
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    // The channel was read again meanwhile, so the page no longer comes before what is held and
    // would leave a hole in it.
    test('an older page that no longer comes before the oldest is not taken', () {
      final state = ChannelState()
        ..loadLatest(_held(['m4', 'm5', 'm6']), limit: 3)
        ..loadLatest(_held(['m10', 'm11', 'm12']), limit: 3);

      expect(state.loadOlder(_held(['m1', 'm2', 'm3']), before: 'm4', limit: 3), isFalse);
      expect(_ids(state), ['m10', 'm11', 'm12']);
    });

    // A socket that opened again reads the newest page: from the first message it holds on, the
    // page is the channel now, so what came meanwhile is added, what changed is replaced, and
    // what was deleted for good meanwhile goes. What was loaded before it stays, as it was.
    test('the newest page read again keeps what came before it and takes what changed', () {
      final state = ChannelState()..loadLatest(_held(['m3', 'm4', 'm5']), limit: 3);
      state.loadOlder(_held(['m1', 'm2']), before: 'm3', limit: 3);
      final kept = state.messages[2];

      state.loadLatest([
        ..._held(['m3']),
        ChannelMessage(id: 'm4', text: 'edited'),
        ..._held(['m6']),
      ], limit: 3);

      expect(_ids(state), ['m1', 'm2', 'm3', 'm4', 'm6']);
      expect(state.messages[3].text, 'edited');
      expect(state.messages[2], same(kept));
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    // More than a page came while the socket was away: there is no telling what lies between, so
    // the channel starts over from the page, with older ones to load.
    test('a newest page that holds nothing known starts over', () {
      final state = ChannelState()
        ..loadLatest(_held(['m1']), limit: 3)
        ..loadLatest(_held(['m7', 'm8', 'm9']), limit: 3);

      expect(_ids(state), ['m7', 'm8', 'm9']);
      expect(state.hasLoadedAllPrevious, isFalse);
    });

    test('events add, replace and remove messages', () {
      final state = ChannelState()..loadLatest(_held(['m1', 'm2']), limit: 30);

      final changes = [
        chatEvent('message.new', chatMessage('m3')),
        chatEvent('message.new', chatMessage('m1', text: 'again')),
        chatEvent('message.updated', chatMessage('m2', text: 'edited')),
        chatEvent('message.deleted', chatMessage('m3', deleted: true), hard: true),
        chatEvent('message.deleted', chatMessage('m1', deleted: true)),
      ].map((frame) => state.apply(_read(frame) as ChatEvent)).toList();

      expect(changes, [true, true, true, true, true]);
      expect(_ids(state), ['m1', 'm2']);
      expect([for (final m in state.messages) m.isDeleted], [true, false]);
      expect(state.messages[1].text, 'edited');
    });

    test('what the channel does not show changes nothing', () {
      final state = ChannelState()..loadLatest(_held(['m1']), limit: 30);

      final changes = [
        chatEvent('message.new', chatMessage('t1', parent: 'm1')),
        chatEvent('message.updated', chatMessage('unknown')),
        chatEvent('message.deleted', chatMessage('unknown'), hard: true),
        chatEvent('reaction.new', chatMessage('m1', text: 'with a reaction')),
        '{"type":"typing.start","cid":"messaging:c1"}',
      ].map((frame) => state.apply(_read(frame) as ChatEvent)).toList();

      expect(changes, [false, false, false, false, false]);
      expect(_ids(state), ['m1']);
      expect(state.messages.single.text, '');
    });

    // A message older than what the watch read of it, as an update that came while the channel
    // was read and is already in what was read, does not undo it, nor bring back one deleted
    // since. A newer one replaces it, and from then on events replace it in the order they come,
    // which is Stream's, whatever their timestamps say.
    test('a message older than what the watch read does not undo it', () {
      Map<String, Object?> at(Map<String, Object?> message, int updated) => {
        ...message,
        'updated_at': updated,
      };
      final state = ChannelState()
        ..loadLatest([
          ChannelMessage.fromJson(
            at(chatMessage('reply', text: 'Order 1042 shipped'), 1796861005000000000),
          )!,
          ChannelMessage.fromJson(at(chatMessage('gone', deleted: true), 1796861004000000000))!,
        ], limit: 30);

      final stale = [
        chatEvent('message.updated', at(chatMessage('reply', text: 'Order'), 1796861004900000000)),
        chatEvent('message.new', at(chatMessage('reply'), 1796861004800000000)),
        chatEvent('message.updated', at(chatMessage('gone', text: 'back'), 1796861005000000000)),
      ].map((frame) => state.apply(_read(frame) as ChatEvent)).toList();

      expect(stale, [false, false, false]);
      expect([for (final m in state.messages) m.text], ['Order 1042 shipped', '']);
      expect([for (final m in state.messages) m.isDeleted], [false, true]);

      final newer = chatEvent(
        'message.updated',
        at(chatMessage('reply', text: 'Order 1042 arrived'), 1796861006000000000),
      );
      expect(state.apply(_read(newer) as ChatEvent), isTrue);
      expect(state.messages.first.text, 'Order 1042 arrived');

      final next = chatEvent(
        'message.updated',
        at(chatMessage('reply', text: 'Order 1042 arrived today'), 1796861005500000000),
      );
      expect(state.apply(_read(next) as ChatEvent), isTrue);
      expect(state.messages.first.text, 'Order 1042 arrived today');
    });

    // Every update carries the next window of a reply's thinking, the reply's own message or not.
    test("an update carries the reply's thinking", () {
      final state = ChannelState();

      expect(state.apply(_read(ChatFixtures.messageUpdated) as ChatEvent), isTrue);
      expect(state.reasoning[(message: 'probe-d4d47371', step: 'r1')], 'Looking up the order');
      expect(state.messages, isEmpty, reason: 'an update for a message not held does not add it');
    });
  });

  group('ChatConnection', () {
    late _Stream stream;
    setUp(() => stream = _Stream());
    tearDown(() => stream.close());

    // The token goes in the socket's first frame, never in its address, and Stream is told who
    // the user is there too.
    test('the token goes in the first frame and never in the address', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      final upgrade = server.upgrades.single;
      expect(upgrade.path, '/api/v2/connect');
      expect(upgrade.query, {
        'api_key': 'key',
        'stream-auth-type': 'jwt',
        'X-Stream-Client': streamClient,
      });
      expect(upgrade.headers.value('authorization'), isNull);
      expect(server.auths.single, {
        'products': ['chat'],
        'token': chatToken('ada', 1),
        'user_details': {'id': 'ada', 'name': 'Ada'},
      });
      expect(connection.connectionId, 'conn-1');
    });

    // A socket Stream answers stays open, and says it is there with a health check every
    // interval, which Stream reads as the client being alive.
    test('an answered socket stays open and says it is alive', () async {
      ChatConnection.pingInterval = const Duration(milliseconds: 3500);
      final server = await stream.start();
      final connection = await stream.connect();

      await waitUntil(() => server.clientFrames.length >= 2, timeout: const Duration(seconds: 15));

      expect(server.clientFrames.toSet(), {'{"type":"health.check","client_id":"conn-1"}'});
      expect(server.upgrades, hasLength(1));
      expect(connection.connectionId, 'conn-1');
    });

    // A socket Stream stopped answering is let go, rather than read on forever, and opened again.
    test('a socket Stream stops answering is let go and opened again', () async {
      ChatConnection.pingInterval = const Duration(milliseconds: 300);
      ChatConnection.pongTimeout = const Duration(milliseconds: 150);
      final server = await stream.start(answersHealthChecks: false);
      final connection = await stream.connect();

      await waitUntil(
        () => (connection.connectionId ?? 'conn-1') != 'conn-1',
        timeout: _reconnecting,
      );

      expect(server.hungUp, greaterThanOrEqualTo(1));
      expect({for (final auth in server.auths) auth['token']}, {chatToken('ada', 1)});
    });

    test('an expired token is renewed once and the socket opens', () async {
      final server = await stream.start(answers: [const ChatAnswer.refuse(code: 40, status: 401)]);
      final connection = await stream.connect();

      expect(
        [for (final auth in server.auths) auth['token']],
        [chatToken('ada', 1), chatToken('ada', 2)],
      );
      expect(connection.connectionId, 'conn-1');
    });

    // A token that expired while the socket was open is renewed once the socket opens again.
    test('a token that expired meanwhile is renewed when the socket opens again', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      server
        ..expire(chatToken('ada', 1))
        ..drop();

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: _reconnecting);
      expect(
        [for (final auth in server.auths) auth['token']],
        [chatToken('ada', 1), chatToken('ada', 1), chatToken('ada', 2)],
      );
    });

    // The app could not give a fresh token, as with no network: the expired one is not taken for
    // a token refused for good, and a fresh one is asked for on the next attempt.
    test('a token the app could not renew is asked for again on the next attempt', () async {
      final server = await stream.start(failing: {2});
      final connection = await stream.connect();

      server
        ..expire(chatToken('ada', 1))
        ..drop();

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: _reconnecting);
      expect(
        [for (final auth in server.auths) auth['token']],
        [chatToken('ada', 1), chatToken('ada', 1), chatToken('ada', 3)],
      );
    });

    // The network going closes the socket, rather than reading on a connection nothing comes
    // over, and a channel asking for it meanwhile is told it is offline rather than kept waiting:
    // the socket opens again once the network is back.
    test('the network going lets the socket go until it comes back', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      stream.device.say(const NetworkLost('wifi'));
      await waitUntil(() => server.hungUp == 1 && connection.connectionId == null);
      await expectLater(connection.connected(), throwsA(isA<StreamNetworkException>()));
      expect(server.upgrades, hasLength(1));

      stream.device.say(const NetworkAvailable('wifi'));
      await waitUntil(() => connection.connectionId == 'conn-2');
      expect(await connection.connected(), 'conn-2');
    });

    // A socket that fails to open once the network is back, for a reason another attempt can get
    // past, is tried again rather than left closed.
    test('a socket that fails to open when the network is back is tried again', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      stream.device.say(const NetworkLost('wifi'));
      await waitUntil(() => server.hungUp == 1 && connection.connectionId == null);
      server.refusesUpgrades = 503;
      stream.device.say(const NetworkAvailable('wifi'));
      await waitUntil(() => server.upgrades.length > 1);
      server.refusesUpgrades = null;

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: _reconnecting);
    });

    // In the background the socket is kept a while, then closed, and not opened again until the
    // app is back.
    test('the app going to the background closes the socket until it is back', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      stream.device.say(const Background());
      await waitUntil(() => server.hungUp == 1 && connection.connectionId == null);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(server.upgrades, hasLength(1));

      stream.device.say(const Foreground());
      await waitUntil(() => connection.connectionId == 'conn-2');
    });

    // A socket the OS closes while the app is in the background is not refused: it says nothing
    // of a failure, and opens again once the app is back.
    test('a socket dropped in the background is no failure and opens again on return', () async {
      chatBackgroundKeepAlive = const Duration(seconds: 10);
      final server = await stream.start(page: [chatMessage('m1')]);
      final connection = await stream.connect();
      final channel = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await channel.start();
      addTearDown(channel.dispose);

      stream.device.say(const Background());
      server.drop();
      await waitUntil(() => server.hungUp == 1);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect((connection.failure, channel.failure), (null, null));

      stream.device.say(const Foreground());
      await waitUntil(() => connection.connectionId == 'conn-2');
      expect(channel.failure, isNull);
    });

    // While the network is gone nothing tries to open the socket, even one that dropped before
    // the device said so, and it opens at once once the network is back.
    test('the network going calls off opening the socket again until it is back', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      server
        ..refusesUpgrades = 503
        ..drop();
      await waitUntil(() => server.upgrades.length >= 3, timeout: _reconnecting);
      stream.device.say(const NetworkLost('wifi'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final asked = server.upgrades.length;
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(server.upgrades, hasLength(asked));

      server.refusesUpgrades = null;
      stream.device.say(const NetworkAvailable('wifi'));
      await waitUntil(
        () => connection.connectionId == 'conn-2',
        timeout: const Duration(seconds: 1),
      );
    });

    // A socket opened again that Stream refuses for good leaves the connection failed, saying
    // why, until a channel next asks for it, which opens it again.
    test('a connection refused for good opens again when a channel next asks', () async {
      final server = await stream.start(
        answers: [ChatAnswer.connect, const ChatAnswer.refuse(code: 43, status: 401)],
      );
      final connection = await stream.connect();
      expect(connection.failure, isNull);

      server.drop();
      await waitUntil(() => connection.failure != null);
      expect(
        connection.failure,
        isA<StreamApiException>().having(
          (e) => e.code,
          'code',
          StreamErrorCode.tokenSignatureInvalid,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(server.auths, hasLength(2));

      expect(await connection.connected(), 'conn-2');
      expect(connection.failure, isNull);
    });

    // A token Stream refuses for good, such as one signed with another secret, is not tried
    // again: a token from the same provider would be refused the same way.
    test('a token refused for good is not tried again', () async {
      final server = await stream.start(answers: [const ChatAnswer.refuse(code: 43, status: 401)]);

      await expectLater(
        stream.connect(),
        throwsA(
          isA<StreamApiException>().having(
            (e) => e.code,
            'code',
            StreamErrorCode.tokenSignatureInvalid,
          ),
        ),
      );
      expect([for (final auth in server.auths) auth['token']], [chatToken('ada', 1)]);
    });

    test('an upgrade Stream refuses fails the connection', () async {
      final server = await stream.start(refusesUpgrades: 401);

      await expectLater(stream.connect(), throwsA(isA<StreamException>()));
      expect(server.auths, isEmpty);
    });

    test('disposing closes the socket and ends what follows it', () async {
      final server = await stream.start();
      final connection = await stream.connect();
      final ended = connection.signals.toList();

      await connection.dispose();

      await ended.timeout(const Duration(seconds: 5));
      await waitUntil(() => server.hungUp == 1);
      await expectLater(connection.connected(), throwsA(isA<ConfigurationException>()));
      expect(connection.connectionId, isNull);
    });
  });

  group('SteadyRetryStrategy', () {
    // Stream closing a socket right after it opens is one more failure, so the waits grow; a
    // socket that stayed open starts them over.
    test('the waits start over only once a socket stayed open for 10 s', () {
      var now = Duration.zero;
      final retries = SteadyRetryStrategy(elapsed: () => now);

      retries.incrementConsecutiveFailures();
      retries.resetConsecutiveFailures();
      now += const Duration(seconds: 2);
      retries.getNextRetryDelay();
      expect(retries.consecutiveFailuresCount, 1);

      retries.resetConsecutiveFailures();
      now += const Duration(seconds: 12);
      retries.getNextRetryDelay();
      expect(retries.consecutiveFailuresCount, 0);
    });
  });

  group('ChatChannel', () {
    late _Stream stream;
    setUp(() => stream = _Stream());
    tearDown(() => stream.close());

    // The channel is watched over the connection's socket, with the user's token, and shows its
    // newest messages and every change to them after, not another channel's.
    test('a channel is watched over the socket and follows its own changes', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..send(chatEvent('message.new', chatMessage('other'), cid: 'messaging:c2'))
        ..send(chatEvent('message.new', chatMessage('m3')));

      await waitUntil(() => _ids(channel.state).join(',') == 'm1,m2,m3');
      final query = server.requests.single;
      expect(query.method, 'POST');
      expect(query.path, '/api/v2/chat/channels/messaging/c1/query');
      expect(query.query, {'api_key': 'key', 'connection_id': 'conn-1', 'user_id': 'ada'});
      expect(query.headers['authorization'], chatToken('ada', 1));
      expect(query.headers['stream-auth-type'], 'jwt');
      expect(query.headers['x-stream-client'], streamClient);
      expect(query.body['watch'], isTrue);
      expect(query.body['messages'], {'limit': 25});
      expect(channel.state.hasLoadedAllPrevious, isTrue);
    });

    // An update Stream sends while it answers the watch, after reading what it answers with, is
    // not undone by that answer.
    test('an update that arrives while the watch is answered is not undone by it', () async {
      final server = await stream.start();
      server.answerQueries((_) {
        server.send(chatEvent('message.updated', chatMessage('m1', text: 'edited')));
        return (
          201,
          chatPage([chatMessage('m1', text: 'first')]),
          const Duration(milliseconds: 300),
        );
      });
      final channel = await stream.channel();

      await waitUntil(() => channel.state.messages.firstOrNull?.text == 'edited');
      expect(_ids(channel.state), ['m1']);
    });

    // A watch is its socket's: once the socket opened again, the channel is watched with it and
    // read again, so what came and went while it was away shows.
    test('a channel is watched again when its socket opens again', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..page = [chatMessage('m1'), chatMessage('m3')]
        ..drop();

      await waitUntil(() => _ids(channel.state).join(',') == 'm1,m3');
      expect([for (final r in server.requests) r.query['connection_id']], ['conn-1', 'conn-2']);
    });

    test('a query refused for an expired token is asked again with a fresh one', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      server.answerQueries(
        (request) => request.headers['authorization'] == chatToken('ada', 1)
            ? (401, chatExpiredTokenBody, Duration.zero)
            : (201, chatPage(server.page), Duration.zero),
      );
      final channel = await stream.channel();

      expect(
        [for (final r in server.requests) r.headers['authorization']],
        [chatToken('ada', 1), chatToken('ada', 2)],
      );
      expect(_ids(channel.state), ['m1']);
    });

    test('a truncated channel starts over from what it holds now', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..page = [chatMessage('m3')]
        ..send('{"type":"channel.truncated","cid":"messaging:c1"}');

      await waitUntil(() => _ids(channel.state).join(',') == 'm3');
      expect([for (final r in server.requests) r.query['connection_id']], ['conn-1', 'conn-1']);
    });

    // Watching again after the socket opened again is asked again when Stream fails it, until it
    // is watched.
    test('a watch Stream fails after the socket opens again is asked again', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final channel = await stream.channel();
      var failures = 1;
      server.answerQueries(
        (_) => failures-- > 0
            ? (500, '{"StatusCode":500,"code":-1,"message":"something went wrong"}', Duration.zero)
            : (201, chatPage([chatMessage('m1'), chatMessage('m2')]), Duration.zero),
      );

      server.drop();

      await waitUntil(() => _ids(channel.state).join(',') == 'm1,m2', timeout: _reconnecting);
      expect(
        [for (final r in server.requests) r.query['connection_id']],
        ['conn-1', 'conn-2', 'conn-2'],
      );
    });

    // A token renewed and refused as expired again, as with a clock far off, is not renewed for
    // ever: the channel says it was refused.
    test('a token refused as expired twice shows as the channel failing', () async {
      final server = await stream.start();
      final channel = await stream.channel();
      server
        ..expire(chatToken('ada', 1))
        ..expire(chatToken('ada', 2));

      stream.device.say(const NetworkLost('wifi'));
      await waitUntil(() => server.hungUp == 1);
      stream.device.say(const NetworkAvailable('wifi'));

      await waitUntil(() => channel.failure != null, timeout: _reconnecting);
      expect(
        channel.failure,
        isA<StreamApiException>().having((e) => e.isTokenExpired, 'expired', true),
      );
    });

    // The same when the socket drops while open and the recovery renews the token itself.
    test('a token refused as expired twice after a drop shows as the channel failing', () async {
      final server = await stream.start();
      final channel = await stream.channel();
      server
        ..expire(chatToken('ada', 1))
        ..expire(chatToken('ada', 2))
        ..drop();

      await waitUntil(() => channel.failure != null, timeout: _reconnecting);
      expect(
        channel.failure,
        isA<StreamApiException>().having((e) => e.isTokenExpired, 'expired', true),
      );
    });

    // Signing out disposes the connection the channel follows through.
    test('a channel says so when its connection is disposed', () async {
      await stream.start();
      final channel = await stream.channel();

      await stream.connections.single.dispose();

      expect(channel.failure, isA<ConfigurationException>());
    });

    // A channel let go stops asking Stream to watch it, even while Stream fails it, rather than
    // asking for as long as the socket stays open.
    test('a disposed channel stops asking while Stream fails it', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final channel = await stream.channel();
      server.answerQueries(
        (_) =>
            (500, '{"StatusCode":500,"code":-1,"message":"something went wrong"}', Duration.zero),
      );
      server.drop();
      await waitUntil(() => server.requests.length >= 3);

      channel.dispose();
      final asked = server.requests.length;
      await Future<void>.delayed(const Duration(seconds: 3));

      expect(server.requests, hasLength(lessThanOrEqualTo(asked + 1)));
    });

    // A channel waiting to ask Stream again, after Stream failed to watch it, is watched at once
    // over a socket that opens meanwhile, rather than once the wait is over.
    test('a socket that opens while the channel waits to ask again is watched at once', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final waits = _Waits(const [Duration.zero, Duration(seconds: 60)]);
      final channel = await stream.channel(retries: waits);
      server.answerQueries((_) => (500, _failing, Duration.zero));

      server.drop();
      await waitUntil(() => waits.given.length == 2, timeout: _reconnecting);
      server
        ..page = [chatMessage('m1'), chatMessage('m2')]
        ..answerQueries((_) => (201, chatPage(server.page), Duration.zero))
        ..drop();

      await waitUntil(() => _ids(channel.state).join(',') == 'm1,m2', timeout: _reconnecting);
      expect(server.requests.last.query['connection_id'], 'conn-3');
    });

    // A channel truncated again while it waits to be read again, after Stream failed that, is
    // read again then, rather than once the wait is over.
    test('a channel truncated again while it waits to be read is read then', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final waits = _Waits(const [Duration(seconds: 60)]);
      final channel = await stream.channel(retries: waits);
      server.answerQueries((_) => (500, _failing, Duration.zero));

      server.send('{"type":"channel.truncated","cid":"messaging:c1"}');
      await waitUntil(() => waits.given.length == 1);
      server
        ..page = [chatMessage('m2')]
        ..answerQueries((_) => (201, chatPage(server.page), Duration.zero))
        ..send('{"type":"channel.truncated","cid":"messaging:c1"}');

      await waitUntil(() => _ids(channel.state).join(',') == 'm2');
    });

    // The last channel following a channel to go stops watching it, so Stream stops sending its
    // events over the socket. One another channel still follows stays watched.
    test('the last channel following a channel to go stops watching it', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final connection = await stream.connect();
      final first = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      final second = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      final other = ChatChannel(ChannelId.parse('messaging:c2'), connection);
      for (final channel in [first, second, other]) {
        await channel.start();
      }
      expect(server.watching('conn-1'), {'messaging:c1', 'messaging:c2'});

      first.dispose();
      other.dispose();
      await waitUntil(() => server.watching('conn-1').join(',') == 'messaging:c1');
      second.dispose();
      await waitUntil(() => server.watching('conn-1').isEmpty);

      final stops = [
        for (final r in server.requests)
          if (r.path.endsWith('/stop-watching')) r,
      ];
      expect([for (final r in stops) r.path]..sort(), [
        '/api/v2/chat/channels/messaging/c1/stop-watching',
        '/api/v2/chat/channels/messaging/c2/stop-watching',
      ]);
      expect(stops.every((r) => r.query['connection_id'] == 'conn-1'), isTrue);
      expect(stops.every((r) => r.headers['authorization'] == chatToken('ada', 1)), isTrue);
    });

    // A channel opened again while the stop of one that went is on its way is watched only once
    // Stream took the stop, which taken after the watch would leave it unwatched.
    test('a channel opened again is watched once the stop before it was taken', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      server.answerQueries(
        (request) => (
          201,
          chatPage(server.page),
          request.path.endsWith('/stop-watching')
              ? const Duration(milliseconds: 500)
              : Duration.zero,
        ),
      );
      final connection = await stream.connect();
      final left = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await left.start();
      left.dispose();
      await waitUntil(() => server.requests.any((r) => r.path.endsWith('/stop-watching')));

      final reopened = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await reopened.start();
      addTearDown(reopened.dispose);

      expect(server.answered.any((r) => r.path.endsWith('/stop-watching')), isTrue);
      expect(server.watching('conn-1'), {'messaging:c1'});
      expect(_ids(reopened.state), ['m1']);
    });

    // A channel opened again over a socket that opened since does not wait for the stop sent
    // over the socket before, which cannot touch its watch.
    test("a channel opened again over a new socket does not wait for the old one's stop", () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      server.answerQueries(
        (request) => (
          201,
          chatPage(server.page),
          request.path.endsWith('/stop-watching') ? const Duration(seconds: 3) : Duration.zero,
        ),
      );
      final connection = await stream.connect();
      final left = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await left.start();
      left.dispose();
      await waitUntil(() => server.requests.any((r) => r.path.endsWith('/stop-watching')));
      server.drop();
      await waitUntil(() => connection.connectionId == 'conn-2', timeout: _reconnecting);

      final reopened = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await reopened.start();
      addTearDown(reopened.dispose);

      expect(server.answered.any((r) => r.path.endsWith('/stop-watching')), isFalse);
      expect(server.watching('conn-2'), {'messaging:c1'});
    });

    // A channel says why it stopped following Stream: its connection was refused for good, or
    // Stream refused to watch it again. It follows again, and says nothing, once the connection
    // opens again for another channel.
    test('a channel says why it stopped following and follows again once it can', () async {
      final server = await stream.start(
        page: [chatMessage('m1')],
        answers: [ChatAnswer.connect, const ChatAnswer.refuse(code: 43, status: 401)],
      );
      final connection = await stream.connect();
      final channel = ChatChannel(ChannelId.parse('messaging:c1'), connection);
      await channel.start();
      addTearDown(channel.dispose);

      server.drop();
      await waitUntil(() => channel.failure != null, timeout: _reconnecting);
      expect(
        channel.failure,
        isA<StreamApiException>().having(
          (e) => e.code,
          'code',
          StreamErrorCode.tokenSignatureInvalid,
        ),
      );

      server.page = [chatMessage('m1'), chatMessage('m2')];
      final other = ChatChannel(ChannelId.parse('messaging:c2'), connection);
      await other.start();
      addTearDown(other.dispose);
      await waitUntil(() => channel.failure == null && _ids(channel.state).join(',') == 'm1,m2');

      server.answerQueries(
        (_) => (
          403,
          '{"StatusCode":403,"code":17,"message":"ReadChannel is not allowed"}',
          Duration.zero,
        ),
      );
      server.drop();
      await waitUntil(() => channel.failure != null, timeout: _reconnecting);
      expect(channel.failure, isA<StreamApiException>().having((e) => e.statusCode, 'status', 403));
    });

    test('older messages are asked for before the oldest held', () async {
      final newest = [for (var i = 26; i <= 50; i++) chatMessage('m$i')];
      final server = await stream.start(page: newest);
      server.answerQueries(
        (request) => request.query['connection_id'] != null
            ? (201, chatPage(newest), Duration.zero)
            : (201, chatPage([chatMessage('m24'), chatMessage('m25')]), Duration.zero),
      );
      final channel = await stream.channel();
      expect(channel.state.hasLoadedAllPrevious, isFalse);

      await channel.loadOlderMessages();

      final older = server.requests.last;
      expect(older.body['watch'], isFalse);
      expect(older.body['messages'], {'limit': 25, 'id_lt': 'm26'});
      expect(_ids(channel.state), ['m24', 'm25', for (var i = 26; i <= 50; i++) 'm$i']);
      expect(channel.state.hasLoadedAllPrevious, isTrue);
    });
  });
}

/// A Stream Chat for one test, and the user's agents client pointed at it.
final class _Stream {
  _Stream() {
    _ping = (ChatConnection.pingInterval, ChatConnection.pongTimeout);
    _timing = (chatBackgroundKeepAlive, chatNetworkDebounce);
    _signals = deviceSignals;
    chatBackgroundKeepAlive = const Duration(milliseconds: 50);
    chatNetworkDebounce = const Duration(milliseconds: 50);
    deviceSignals = () => device;
  }

  late final (Duration, Duration) _ping;
  late final (Duration, Duration) _timing;
  late final DeviceSignals Function() _signals;

  final device = _Device();
  late FakeStreamChat server;
  late StreamAgents agents;
  final connections = <ChatConnection>[];
  final _channels = <ChatChannel>[];

  Future<FakeStreamChat> start({
    List<ChatAnswer> answers = const [],
    bool answersHealthChecks = true,
    int? refusesUpgrades,
    List<Map<String, Object?>> page = const [],
    Set<int> failing = const {},
  }) async {
    server = await FakeStreamChat.start(
      answers: answers,
      answersHealthChecks: answersHealthChecks,
      refusesUpgrades: refusesUpgrades,
      page: page,
    );
    var asked = 0;
    agents = StreamAgents(url: Uri.parse('http://127.0.0.1:9'), apiKey: 'key')
      ..backend.chatUrl = server.url
      ..setUser(
        const StreamUser(id: 'ada', name: 'Ada'),
        token: () async {
          final n = ++asked;
          if (failing.contains(n)) throw TimeoutException('no network');
          return chatToken('ada', n);
        },
      );
    return server;
  }

  Future<ChatConnection> connect() async {
    final connection = await ChatConnection.open(
      agents.backend,
      await agents.backend.streamCredentials(),
    );
    connections.add(connection);
    return connection;
  }

  Future<ChatChannel> channel({RetryStrategy? retries}) async {
    final channel = ChatChannel(ChannelId.parse('messaging:c1'), await connect(), retries: retries);
    _channels.add(channel);
    await channel.start();
    return channel;
  }

  Future<void> close() async {
    for (final channel in _channels) {
      channel.dispose();
    }
    for (final connection in connections) {
      await connection.dispose();
    }
    agents.close();
    await server.close();
    ChatConnection.pingInterval = _ping.$1;
    ChatConnection.pongTimeout = _ping.$2;
    chatBackgroundKeepAlive = _timing.$1;
    chatNetworkDebounce = _timing.$2;
    deviceSignals = _signals;
  }
}

/// The device as a test tells it: what [say] says reaches every connection listening.
final class _Device implements DeviceSignals {
  final _listeners = <void Function(DeviceSignal signal)>[];

  void say(DeviceSignal signal) {
    for (final listener in [..._listeners]) {
      listener(signal);
    }
  }

  @override
  void listen(void Function(DeviceSignal signal) signal, {required bool Function() onCall}) =>
      _listeners.add(signal);

  @override
  void cancel() => _listeners.clear();
}

/// The waits a channel is given before asking Stream again, as [given].
final class _Waits implements RetryStrategy {
  _Waits(this._waits);

  final List<Duration> _waits;

  /// Each wait handed out, in order.
  final given = <Duration>[];
  var _failures = 0;

  @override
  int get consecutiveFailuresCount => _failures;

  @override
  void incrementConsecutiveFailures() => _failures++;

  @override
  void resetConsecutiveFailures() => _failures = 0;

  @override
  Duration getNextRetryDelay() {
    final wait = _waits[given.length < _waits.length ? given.length : _waits.length - 1];
    given.add(wait);
    return wait;
  }
}

const _failing = '{"StatusCode":500,"code":-1,"message":"something went wrong"}';

/// Long enough for stream_core's backoff, which waits up to 4 s before a third attempt.
const _reconnecting = Duration(seconds: 15);

WsEvent _read(String frame) => const ChatWsCodec().decode(frame);

List<ChannelMessage> _held(List<String> ids) => [for (final id in ids) ChannelMessage(id: id)];

List<String> _ids(ChannelState state) => [for (final m in state.messages) m.id];
