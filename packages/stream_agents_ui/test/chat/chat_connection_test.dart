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
  group('ChatConnection', () {
    late ChatHarness stream;
    setUp(() => stream = ChatHarness());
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
      final server = await stream.start();
      final connection = await stream.connect(pingInterval: const Duration(milliseconds: 3500));

      await waitUntil(() => server.clientFrames.length >= 2, timeout: const Duration(seconds: 15));

      expect(server.clientFrames.toSet(), {'{"type":"health.check","client_id":"conn-1"}'});
      expect(server.upgrades, hasLength(1));
      expect(connection.connectionId, 'conn-1');
    });

    // A socket Stream stopped answering is let go, rather than read on forever, and opened again.
    test('a socket Stream stops answering is let go and opened again', () async {
      final server = await stream.start(answersHealthChecks: false);
      final connection = await stream.connect(
        pingInterval: const Duration(milliseconds: 300),
        pongTimeout: const Duration(milliseconds: 150),
      );

      await waitUntil(
        () => (connection.connectionId ?? 'conn-1') != 'conn-1',
        timeout: reconnecting,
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

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: reconnecting);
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

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: reconnecting);
      expect(
        [for (final auth in server.auths) auth['token']],
        [chatToken('ada', 1), chatToken('ada', 1), chatToken('ada', 3)],
      );
    });

    // The network going closes the socket, rather than reading on a connection nothing comes
    // over, and nothing opens it while it is gone: the socket opens again once it is back.
    test('the network going lets the socket go until it comes back', () async {
      final server = await stream.start();
      final connection = await stream.connect();

      stream.device.say(const NetworkLost('wifi'));
      await waitUntil(() => server.hungUp == 1 && connection.connectionId == null);
      final waiting = connection.connected();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(server.upgrades, hasLength(1));

      stream.device.say(const NetworkAvailable('wifi'));
      expect(await waiting, 'conn-2');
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

      await waitUntil(() => connection.connectionId == 'conn-2', timeout: reconnecting);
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
      final server = await stream.start(page: [chatMessage('m1')]);
      final connection = await stream.connect(backgroundKeepAlive: const Duration(seconds: 10));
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
      await waitUntil(() => server.upgrades.length >= 3, timeout: reconnecting);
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

    test('warns once when Stream refuses the connection for good', () async {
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
      await stream.start(answers: [const ChatAnswer.refuse(code: 43, status: 401)]);

      await expectLater(stream.connect(), throwsA(isA<StreamApiException>()));

      expect(records.single.priority, StreamLogPriority.warning);
      expect(records.single.message, 'Stream Chat refused the connection');
      expect(records.single.error, isA<StreamApiException>());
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

      await ended;
      await waitUntil(() => server.hungUp == 1);
      await expectLater(connection.connected(), throwsA(isA<ConfigurationException>()));
      expect(connection.connectionId, isNull);
    });
  });
}
