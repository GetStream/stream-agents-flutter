import 'package:meta/meta.dart';

import 'channel_message.dart';
import 'chat_event.dart';
import 'session_chat.dart';

/// The messages of a Stream Chat channel as far as they are loaded, and what its live updates
/// carry, so what a channel's answers and events mean is tested without a network.
@internal
final class ChannelState {
  /// Oldest first, as the channel shows them: a thread's replies are not among them, and a
  /// message marked deleted is, as Stream lists it, for the feed to leave out.
  List<ChannelMessage> get messages => _messages;
  var _messages = const <ChannelMessage>[];

  /// Whether the oldest message loaded is the channel's first.
  bool get hasLoadedAllPrevious => _hasLoadedAllPrevious;
  var _hasLoadedAllPrevious = false;

  /// Each reply's thinking in full, from its live updates. A stored step keeps only its opening.
  final reasoning = LiveReasoning();

  // When Stream last changed each message the last watch read, by its id, until an event replaces
  // it: an event older than that came while the channel was read, and is already in what was read.
  var _read = <String, num>{};

  /// Takes in the channel's newest messages, [page], asked for [limit] at a time, as a channel
  /// reads them each time it is watched.
  ///
  /// What was loaded before them is kept when the page starts at a message already held, so a
  /// socket that opened again misses nothing: from that message on, the page is what the channel
  /// holds now, which leaves out what was deleted for good meanwhile. A page with no message held,
  /// after more than a page came meanwhile, starts over from it. A page shorter than [limit] is
  /// the whole channel. A message held that came back unchanged is kept as it was, so what was
  /// built from it can be too.
  void loadLatest(List<ChannelMessage> page, {required int limit}) {
    final shown = _kept([
      for (final message in page)
        if (!message.isThreadReply) message,
    ]);
    _read = {for (final message in shown) message.id: ?message.changedAt};
    if (page.length < limit) {
      _messages = shown;
      _hasLoadedAllPrevious = true;
      return;
    }
    final held = shown.isEmpty ? -1 : _messages.indexWhere((it) => it.id == shown.first.id);
    if (held >= 0) {
      _messages = List.unmodifiable([..._messages.take(held), ...shown]);
    } else {
      _messages = shown;
      _hasLoadedAllPrevious = false;
    }
  }

  /// Takes in the page before [oldest], asked for [limit] at a time, saying whether it was
  /// taken.
  ///
  /// A page that no longer comes before the oldest message, as when the channel was read again
  /// meanwhile, is not.
  bool loadOlder(List<ChannelMessage> page, {required String before, required int limit}) {
    if (_messages.firstOrNull?.id != before) return false;
    final held = {for (final message in _messages) message.id};
    _messages = List.unmodifiable([
      for (final message in page)
        if (!message.isThreadReply && !held.contains(message.id)) message,
      ..._messages,
    ]);
    _hasLoadedAllPrevious = page.length < limit;
    return true;
  }

  /// Starts over, as after the channel was truncated.
  void clear() {
    _messages = const [];
    _hasLoadedAllPrevious = false;
    _read = {};
  }

  /// Takes in one of the channel's events, saying whether what it shows changed.
  ///
  /// A new message joins the end; an update replaces the message, and carries the next window of
  /// a reply's thinking; a message deleted for good goes, and one marked deleted is replaced. A
  /// message older than what the last watch read of it, as an update that came while the channel
  /// was read and is already in what was read, does not replace it. After the first that does,
  /// events replace it in the order they come, which is Stream's, whatever their timestamps say.
  bool apply(ChatEvent event) {
    final message = event.message;
    if (message == null) return false;
    final held = _messages.indexWhere((it) => it.id == message.id);
    switch (event.type) {
      case 'message.new':
        if (message.isThreadReply) return false;
        if (held >= 0 && _isOlderThanRead(message)) return false;
        _messages = List.unmodifiable(
          held >= 0 ? _replaced(held, message) : [..._messages, message],
        );
        return true;
      case 'message.updated':
        // Every update is read, as a page read again can fold several into one, and each carries
        // its own window of the reply's thinking.
        final grew = reasoning.read(message.custom, message.id);
        if (held < 0 || _isOlderThanRead(message)) return grew;
        _messages = List.unmodifiable(_replaced(held, message));
        return true;
      case 'message.deleted':
        if (held < 0) return false;
        _read.remove(message.id);
        _messages = List.unmodifiable(
          event.isHardDelete
              ? [..._messages.take(held), ..._messages.skip(held + 1)]
              : _replaced(held, message),
        );
        return true;
      default:
        return false;
    }
  }

  // Whether Stream changed [message] before the last watch read it. One that is not replaces what
  // was read, so the next event is taken as it comes. One that does not say when is not.
  bool _isOlderThanRead(ChannelMessage message) {
    final since = _read[message.id];
    if (since == null) return false;
    if (message.changedAt case final changed? when changed < since) return true;
    _read.remove(message.id);
    return false;
  }

  List<ChannelMessage> _replaced(int at, ChannelMessage message) => [
    ..._messages.take(at),
    message,
    ..._messages.skip(at + 1),
  ];

  // [page], with each message held that came back the same replaced by the one held.
  List<ChannelMessage> _kept(List<ChannelMessage> page) {
    final held = {for (final message in _messages) message.id: message};
    return List.unmodifiable([
      for (final message in page)
        if (held[message.id] case final kept? when kept == message) kept else message,
    ]);
  }
}
