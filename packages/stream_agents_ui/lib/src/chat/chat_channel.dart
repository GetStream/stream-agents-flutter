import 'dart:async';

import 'package:meta/meta.dart';
import 'package:stream_core/stream_core.dart';

import 'channel_message.dart';
import 'channel_state.dart';
import 'chat_connection.dart';

/// A Stream Chat channel watched over the user's [ChatConnection]: its newest messages, older
/// ones as they are asked for, and every change after.
///
/// One sequential read: what the connection says while the channel waits on Stream queues behind
/// it, so an update that arrives while a query is answered is applied after what the query says.
/// Each time the connection's socket opens again, the channel is watched with it and its newest
/// messages read again. When Stream fails that, the channel waits to ask again without holding up
/// the read: a socket that opens meanwhile is watched at once. Once the last [ChatChannel]
/// following a Stream channel goes, Stream stops sending its events ([ChatConnection.leave]).
@internal
final class ChatChannel {
  /// Creates a [ChatChannel] for [cid], to be watched over [connection] once [start]ed, waiting
  /// [retries] between asking Stream again to watch it.
  ChatChannel(this.cid, this._connection, {RetryStrategy? retries})
    : _retries = retries ?? RetryStrategy();

  /// How many messages a page holds.
  static const pageSize = 25;

  /// How many times in a row watching the channel again has to fail before [failure] says so.
  static const failuresShown = 3;

  /// The id of the Stream Chat channel this follows.
  final ChannelId cid;

  final ChatConnection _connection;

  /// The channel's messages as far as they are loaded.
  final state = ChannelState();

  /// Why the channel stopped following Stream, until it is watched again: the connection was
  /// refused for good or closed, Stream refused to watch the channel, or watching it again failed
  /// [failuresShown] times in a row, which it keeps trying beyond.
  Object? get failure => _failure;
  Object? _failure;

  /// Told each time [state] or [failure] changes. There is one listener: setting it again
  /// replaces the last.
  void Function() changed = _nothing;

  static void _nothing() {}

  // The waits before asking Stream again to watch the channel, started over once it is.
  final RetryStrategy _retries;
  // The socket the channel is watched over.
  var _watched = '';
  StreamSubscription<ChatSignal>? _subscription;
  // What the connection said, held until the pump reads it.
  final _queue = StreamController<ChatSignal>();
  // Waiting to ask again, which a socket that opens meanwhile cuts short.
  Timer? _reminder;
  var _disposed = false;

  /// Watches the channel and reads its newest messages, then follows it. Throws what Stream
  /// refused it with, what opening the connection failed with, and a [ConfigurationException]
  /// once the connection is disposed.
  Future<void> start() async {
    if (_subscription != null || _disposed) throw StateError('a channel starts once');
    // Subscribed before it asks, so nothing said meanwhile is missed: a single-subscription
    // stream holds it until the pump below reads it, after the answer is applied.
    _subscription = _connection.signals.listen(_queue.add, onDone: _onConnectionClosed);
    _connection.join(cid);
    try {
      await _watch(await _connection.connected());
    } catch (_) {
      dispose();
      rethrow;
    }
    unawaited(_pump(_queue.stream));
  }

  /// Loads the page of messages before the oldest one loaded.
  Future<void> loadOlderMessages() async {
    final oldest = state.messages.firstOrNull?.id;
    if (_disposed || state.hasLoadedAllPrevious || oldest == null) return;
    final page = await _connection.query(cid, {
      'state': true,
      'watch': false,
      'presence': false,
      'messages': {'limit': pageSize, 'id_lt': oldest},
    });
    if (!_disposed && state.loadOlder(page, before: oldest, limit: pageSize)) changed();
  }

  /// Stops following the channel, and, as the last channel following it, Stream watching it.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _reminder?.cancel();
    // Only a ChatChannel that started joined the connection, and so leaves it.
    if (_subscription != null) _connection.leave(cid);
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_queue.close());
  }

  // Stopped following for good, the channel no longer waits to watch again: [watchAgainNow] then
  // says so, and Retry opens a new one.
  void _stopTrying() {
    _reminder?.cancel();
    _reminder = null;
  }

  /// Watches the channel again now rather than after the wait, when watching it again failed and
  /// is still being tried. Returns whether it is, as a channel Stream refused for good is not.
  bool watchAgainNow() {
    final reminder = _reminder;
    if (_disposed || reminder == null) return false;
    // One whose wait is over has already asked.
    if (reminder.isActive) {
      reminder.cancel();
      _queue.add(ChatConnected(_connection.connectionId ?? ''));
    }
    return true;
  }

  // The connection was disposed, as on signing out: nothing more comes, and asking again opens a
  // new one.
  void _onConnectionClosed() {
    if (_disposed) return;
    _stopTrying();
    _failure = ChatConnection.letGo;
    changed();
  }

  Future<void> _pump(Stream<ChatSignal> signals) async {
    await for (final signal in signals) {
      if (_disposed) return;
      await _take(signal);
    }
  }

  // Takes in what the connection says: an event is applied, and the channel is watched again over
  // a socket that opened since, or the same one after the channel was truncated.
  Future<void> _take(ChatSignal signal) async {
    switch (signal) {
      case ChatConnected(:final connectionId):
        if (connectionId == _watched) return;
        await _rewatch(connectionId);
      case ChatEventSignal(:final event):
        if (event.cid != '$cid') return;
        if (event.type == 'channel.truncated') {
          state.clear();
          changed();
          // Not watched as it is now until it is read again, over the socket open now: one
          // truncated again while it waits to be read is read then too.
          _watched = '';
          await _rewatch(_connection.connectionId ?? '');
        } else if (state.apply(event)) {
          changed();
        }
      case ChatFailed(:final failure):
        _stopTrying();
        _failure = failure;
        changed();
    }
  }

  // Watches the channel with the socket [id] and reads its newest messages, unless the socket is
  // gone. Failed, it is asked again after a wait, which a socket that opens meanwhile ends;
  // refused for good, it says why.
  Future<void> _rewatch(String id) async {
    _reminder?.cancel();
    _reminder = null;
    if (_connection.connectionId != id) return;
    try {
      await _watch(id);
      _retries.resetConsecutiveFailures();
    } on Object catch (failed) {
      if (_disposed) return;
      // Over a socket that closed meanwhile, Stream's answer says nothing: the next one is asked.
      if (_connection.connectionId != id) return;
      if (failed is StreamApiException && isRefusal(failed)) {
        _failure = failed;
        changed();
        return;
      }
      final delay = _retries.getDelayAfterTheFailure();
      if (_retries.consecutiveFailuresCount >= failuresShown && _failure == null) {
        // Still trying, but the messages stay as they were, which the person is told.
        _failure =
            StreamException.tryFrom(failed) ??
            StreamNetworkException(message: 'could not watch the channel', cause: failed);
        changed();
      }
      _reminder = Timer(delay, () {
        if (!_disposed && _connection.connectionId == id) _queue.add(ChatConnected(id));
      });
    }
  }

  // Watches the channel with the socket [id], reading its newest messages.
  Future<void> _watch(String id) async {
    final page = await _connection.query(cid, {
      'watch': true,
      'state': true,
      'presence': false,
      'messages': {'limit': pageSize},
    }, connectionId: id);
    if (_disposed) return;
    _watched = id;
    _failure = null;
    state.loadLatest(page, limit: pageSize);
    changed();
  }
}
