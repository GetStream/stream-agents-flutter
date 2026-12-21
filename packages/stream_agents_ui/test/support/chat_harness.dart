// The harness drives the internal chat client directly.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/channel_state.dart';
import 'package:stream_agents_ui/src/chat/chat_channel.dart';
import 'package:stream_agents_ui/src/chat/chat_connection.dart';
import 'package:stream_agents_ui/src/chat/chat_ws_codec.dart';
import 'package:stream_core/stream_core.dart';

import 'fake_stream_chat.dart';

/// A Stream Chat for one test, and the user's agents client pointed at it.
final class ChatHarness {
  ChatHarness() {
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

  final device = FakeDeviceSignals();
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
final class FakeDeviceSignals implements DeviceSignals {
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
final class ScriptedWaits implements RetryStrategy {
  ScriptedWaits(this._waits);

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

const failingAnswer = '{"StatusCode":500,"code":-1,"message":"something went wrong"}';

/// Long enough for stream_core's backoff, which waits up to 4 s before a third attempt.
const reconnecting = Duration(seconds: 15);

WsEvent readFrame(String frame) => const ChatWsCodec().decode(frame);

List<ChannelMessage> heldMessages(List<String> ids) => [
  for (final id in ids) ChannelMessage(id: id),
];

List<String> idsOf(ChannelState state) => [for (final m in state.messages) m.id];
