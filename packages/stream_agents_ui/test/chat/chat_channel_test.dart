import 'dart:async';

import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/chat_channel.dart';
import 'package:stream_core/stream_core.dart';
import 'package:test/test.dart';

import '../support/chat_harness.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

void main() {
  group('ChatChannel', () {
    late ChatHarness stream;
    setUp(() => stream = ChatHarness());
    tearDown(() => stream.close());

    // The channel is watched over the connection's socket, with the user's token, and shows its
    // newest messages and every change to them after, not another channel's.
    test('a channel is watched over the socket and follows its own changes', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..send(chatEvent('message.new', chatMessage('other'), cid: 'messaging:c2'))
        ..send(chatEvent('message.new', chatMessage('m3')));

      await waitUntil(() => idsOf(channel.state).join(',') == 'm1,m2,m3');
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
      expect(idsOf(channel.state), ['m1']);
    });

    // A watch is its socket's: once the socket opened again, the channel is watched with it and
    // read again, so what came and went while it was away shows.
    test('a channel is watched again when its socket opens again', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..page = [chatMessage('m1'), chatMessage('m3')]
        ..drop();

      await waitUntil(() => idsOf(channel.state).join(',') == 'm1,m3');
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
      expect(idsOf(channel.state), ['m1']);
    });

    test('a truncated channel starts over from what it holds now', () async {
      final server = await stream.start(page: [chatMessage('m1'), chatMessage('m2')]);
      final channel = await stream.channel();

      server
        ..page = [chatMessage('m3')]
        ..send('{"type":"channel.truncated","cid":"messaging:c1"}');

      await waitUntil(() => idsOf(channel.state).join(',') == 'm3');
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

      await waitUntil(() => idsOf(channel.state).join(',') == 'm1,m2', timeout: reconnecting);
      expect(
        [for (final r in server.requests) r.query['connection_id']],
        ['conn-1', 'conn-2', 'conn-2'],
      );
    });

    test('logs a watch that failed and will be asked again', () async {
      final records = <StreamLogRecord>[];
      StreamLogger.configure(
        StreamLogConfig(
          priority: StreamLogPriority.verbose,
          handler: StreamLogHandler.from((record) {
            if (record.tag == 'SA:Chat') records.add(record);
          }),
        ),
      );
      addTearDown(StreamLogger.reset);
      final server = await stream.start(page: [chatMessage('m1')]);
      final channel = await stream.channel();
      var failures = 1;
      server.answerQueries(
        (_) => failures-- > 0
            ? (500, '{"StatusCode":500,"code":-1,"message":"something went wrong"}', Duration.zero)
            : (201, chatPage([chatMessage('m1'), chatMessage('m2')]), Duration.zero),
      );

      server.drop();
      await waitUntil(() => idsOf(channel.state).join(',') == 'm1,m2', timeout: reconnecting);

      expect(records.single.priority, StreamLogPriority.info);
      expect(records.single.message, matches(r'^\S+: not watched, again in \d+ ms$'));
      expect(records.single.error, isA<StreamApiException>());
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

      await waitUntil(() => channel.failure != null, timeout: reconnecting);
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

      await waitUntil(() => channel.failure != null, timeout: reconnecting);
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
      final channel = await stream.channel(
        retries: ScriptedWaits(const [Duration(milliseconds: 20)]),
      );
      server.answerQueries((_) => (500, failingAnswer, Duration.zero));
      Iterable<ChatRequest> watches() => server.requests.where((r) => r.path.endsWith('/query'));
      server.drop();
      await waitUntil(() => watches().length >= 3);

      channel.dispose();
      final asked = watches().length;
      await Future<void>.delayed(const Duration(seconds: 1));

      // One may have been on its way when the channel was disposed.
      expect(watches(), hasLength(lessThanOrEqualTo(asked + 1)));
    });

    // A channel waiting to ask Stream again, after Stream failed to watch it, is watched at once
    // over a socket that opens meanwhile, rather than once the wait is over.
    test('a socket that opens while the channel waits to ask again is watched at once', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final waits = ScriptedWaits(const [Duration.zero, Duration(seconds: 60)]);
      final channel = await stream.channel(retries: waits);
      server.answerQueries((_) => (500, failingAnswer, Duration.zero));

      server.drop();
      await waitUntil(() => waits.given.length == 2, timeout: reconnecting);
      server
        ..page = [chatMessage('m1'), chatMessage('m2')]
        ..answerQueries((_) => (201, chatPage(server.page), Duration.zero))
        ..drop();

      await waitUntil(() => idsOf(channel.state).join(',') == 'm1,m2', timeout: reconnecting);
      expect(server.requests.last.query['connection_id'], 'conn-3');
    });

    // A channel truncated again while it waits to be read again, after Stream failed that, is
    // read again then, rather than once the wait is over.
    test('a channel truncated again while it waits to be read is read then', () async {
      final server = await stream.start(page: [chatMessage('m1')]);
      final waits = ScriptedWaits(const [Duration(seconds: 60)]);
      final channel = await stream.channel(retries: waits);
      server.answerQueries((_) => (500, failingAnswer, Duration.zero));

      server.send('{"type":"channel.truncated","cid":"messaging:c1"}');
      await waitUntil(() => waits.given.length == 1);
      server
        ..page = [chatMessage('m2')]
        ..answerQueries((_) => (201, chatPage(server.page), Duration.zero))
        ..send('{"type":"channel.truncated","cid":"messaging:c1"}');

      await waitUntil(() => idsOf(channel.state).join(',') == 'm2');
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
      expect(idsOf(reopened.state), ['m1']);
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
      await waitUntil(() => connection.connectionId == 'conn-2', timeout: reconnecting);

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
      await waitUntil(() => channel.failure != null, timeout: reconnecting);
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
      await waitUntil(() => channel.failure == null && idsOf(channel.state).join(',') == 'm1,m2');

      server.answerQueries(
        (_) => (
          403,
          '{"StatusCode":403,"code":17,"message":"ReadChannel is not allowed"}',
          Duration.zero,
        ),
      );
      server.drop();
      await waitUntil(() => channel.failure != null, timeout: reconnecting);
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
      expect(idsOf(channel.state), ['m24', 'm25', for (var i = 26; i <= 50; i++) 'm$i']);
      expect(channel.state.hasLoadedAllPrevious, isTrue);
    });
  });
}
