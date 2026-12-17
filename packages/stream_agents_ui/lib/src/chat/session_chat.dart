// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:convert';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'ai_message.dart';
import 'channel_message.dart';
import 'chat_channel.dart';
import 'chat_connection.dart';

/// The furthest offset a window of thinking is read at: past any round a model writes.
const _furthest = 0x7fffffff;

/// The Stream Chat channel a conversation is kept in.
extension SessionChat on AgentSession {
  /// The Stream Chat channel this conversation is kept in, watched and read.
  ///
  /// It is watched over the user's one connection to Stream Chat, built here with the agents'
  /// key, user and token, which every session then shares. A text or voice session keeps one
  /// unless it is incognito. Asking an incognito one throws a [ConfigurationException]. So does
  /// building the connection with no key or no user set, and one closed while it opens, by
  /// signing out, another user or [StreamAgents.disconnect].
  @internal
  Future<ChatChannel> chat() async {
    final conversation = session.conversationId;
    if (conversation.isEmpty) {
      throw const ConfigurationException(
        'this session keeps no transcript, so there is no channel to read: an incognito '
        'session never has one',
      );
    }
    final cid = ChannelId.parse(conversation);
    final connection = await backend.shared<ChatConnection>(
      'chat',
      open: (credentials) => ChatConnection.open(backend, credentials),
      disconnect: (connection) => connection.dispose(),
    );
    final channel = ChatChannel(cid, connection);
    await channel.start();
    return channel;
  }

  /// Tool call [toolCallId] as the newest reply the agent wrote among [messages] shows it
  /// waiting for this person, ready for [AgentSession.decideShown], or null when none does.
  ///
  /// Only a message whose author is the session's agent, [Session.agentId], counts, and only an
  /// `ai_tool_call` step still `awaiting_approval` that asks the user [Backend.user] is, or
  /// nobody in particular. Anybody in the channel can post a message carrying a tool call step,
  /// so the name and arguments an allowed call runs with are read from the agent's own reply,
  /// never from whichever card was tapped. Null too for a step that names no tool, and when
  /// the session names no agent or the backend no user.
  ///
  /// [messages] are the channel's, oldest first, as Stream Chat keeps them.
  @internal
  ShownToolCall? shownToolCall(List<ChannelMessage> messages, String toolCallId) {
    final agentId = session.agentId;
    final userId = backend.user?.id;
    if (agentId.isEmpty || userId == null) {
      return null;
    }
    for (final message in messages.reversed) {
      if (message.authorId != agentId) {
        continue;
      }
      for (final attachment in message.attachments) {
        final step = attachment.payload;
        if (attachment.type != 'ai_tool_call' ||
            step['id'] != toolCallId ||
            step['status'] != 'awaiting_approval') {
          continue;
        }
        if (step['target_user_id'] case final String target
            when target.isNotEmpty && target != userId) {
          continue;
        }
        // A step that names no tool is no call to answer.
        final name = step['name'];
        if (name is! String || name.isEmpty) {
          continue;
        }
        final runtime = message.custom['support_runtime'];
        return ShownToolCall(
          id: toolCallId,
          name: name,
          writtenBy: agentId,
          targetUserId: switch (step['target_user_id']) {
            final String target => target,
            _ => '',
          },
          // Kept as JSON on the step, and left off one too long to show.
          arguments: switch (step['arguments']) {
            final Map<String, Object?> value => jsonEncode(value),
            final List<Object?> value => jsonEncode(value),
            _ => null,
          },
          requestId: switch (runtime) {
            {'command_id': final String id} => id,
            _ => '',
          },
          turnId: switch (runtime) {
            {'turn_id': final String id} => id,
            _ => '',
          },
        );
      }
    }
    return null;
  }
}

/// A reply's thinking, put back together from its live updates.
///
/// The router stores only the opening of each round of reasoning, as its step's `preview`.
/// The whole of it reaches people watching the reply live: each update carries the next
/// window of the round being streamed, in the message's `reasoning` field. `ChannelState` reads
/// every `message.updated` into one of these, and a step is shown by its reply and its id, as
/// `reasoning[(message: message.id, step: step.id)]`: every reply numbers its steps from `r1`.
@internal
final class LiveReasoning {
  final _steps = <({String message, String step}), ({StringBuffer buffer, int end})>{};
  final _revisions = <String, int>{};

  /// The thinking of reasoning step `step` of reply `message` so far, or null before any of it
  /// arrived.
  String? operator [](({String message, String step}) key) => _steps[key]?.buffer.toString();

  /// How many times new thinking has been appended to any step of [messageId].
  ///
  /// Starts at 0 and increases whenever [read] appends fresh text to [messageId], so caches and
  /// equality checks can tell when a reply's live reasoning grew even if its channel message did
  /// not change.
  int revisionOf(String messageId) => _revisions[messageId] ?? 0;

  /// Reads the window in the custom data of message [messageId], if it carries one, saying
  /// whether it added thinking.
  ///
  /// Any member of the channel can write their own message's custom data, so a window at an
  /// offset no thinking could reach, one that is not a whole number from 0 up, is ignored.
  bool read(Map<String, Object?> custom, String messageId) {
    if (custom['reasoning'] case {
      'id': final String id,
      'offset': final num offset,
      'text': final String text,
    } when offset.isFinite && offset == offset.truncate() && offset >= 0 && offset <= _furthest) {
      return _add(text, offset.toInt(), (message: messageId, step: id));
    }
    return false;
  }

  /// Adds what [text], which starts [offset] code points into the thinking of the step [key]
  /// names, has that is not held yet. A window that repeats recent thinking, for somebody who
  /// joined midway, overlaps what is held; one that starts past it means updates were missed,
  /// and is kept after a paragraph break rather than run on. Says whether it added any.
  bool _add(String text, int offset, ({String message, String step}) key) {
    final held = _steps[key];
    final heldEnd = held?.end ?? 0;
    final length = text.length;
    // Every rune is at least one UTF-16 code unit, so an empty window or one that cannot reach
    // past [heldEnd] carries nothing new.
    if (length == 0 || offset + length <= heldEnd) {
      return false;
    }
    final heldRunes = max(0, heldEnd - offset);
    var runes = 0;
    var fresh = length;
    for (var i = 0; i < length; runes++) {
      if (runes == heldRunes) {
        fresh = i;
      }
      final cu = text.codeUnitAt(i);
      if ((cu & 0xFC00) == 0xD800 &&
          i + 1 < length &&
          (text.codeUnitAt(i + 1) & 0xFC00) == 0xDC00) {
        i += 2;
      } else {
        i += 1;
      }
    }
    final end = offset + runes;
    if (fresh >= length || end <= heldEnd) {
      return false;
    }
    final buffer = held?.buffer ?? StringBuffer();
    if (offset > heldEnd && buffer.isNotEmpty) {
      buffer.write('\n\n');
    }
    buffer.write(fresh == 0 ? text : text.substring(fresh));
    _steps[key] = (buffer: buffer, end: end);
    _revisions[key.message] = (_revisions[key.message] ?? 0) + 1;
    return true;
  }
}

/// What [LiveUI.overlay] reads of a message: its id and its custom data.
typedef LiveUIMessage = ({String id, Map<String, Object?> custom});

/// A reply's interactive UI, shown as the session's socket streams it rather than as its message
/// in Stream Chat catches up.
///
/// The router sends a turn's UI on the session's socket the moment the model writes it
/// (`ui_delta`, then `ui_completed`), and writes it on the reply's message, as `ai_ui`, on a
/// slower tick of its own. Fold the session's conversation in with [observe] as it changes, and
/// read each reply's custom data through [overlay]: a reply Chat is still writing, whose own
/// `ai_ui` is not complete yet, shows the socket's, until the message settles and takes over.
final class LiveUI {
  final _byTurn = <String, TurnUI>{};
  TurnUI? _latest;
  // By the custom data of the message it was built for, which a message read again keeps.
  final _cache = Expando<({TurnUI ui, Map<String, Object?> custom})>();

  /// The UI the socket streamed for agent turn [turnId], or null.
  TurnUI? operator [](String turnId) => _byTurn[turnId];

  /// The UI of the turn the agent is on: the conversation's newest turn's, when it is the
  /// agent's.
  ///
  /// Null once the person asks again, and while the agent's new turn has no UI yet, so a new
  /// reply never shows the card of the one before it.
  TurnUI? get latest => _latest;

  /// Folds [conversation]'s turns in and reports whether what it overlays changed.
  ///
  /// The person's question and the agent's new turn clear [latest], so a new reply never shows
  /// the card of the one before it. A turn whose UI went, as a refused reply's does or a patch's
  /// with no card to merge onto, shows none any more.
  bool observe(Conversation conversation) {
    var changed = false;
    for (final turn in conversation.turns) {
      if (!turn.speaker.isAgent) continue;
      final next = turn.ui;
      if (next == null) {
        if (_byTurn.remove(turn.id) != null) changed = true;
        continue;
      }
      if (_byTurn[turn.id] != next) {
        _byTurn[turn.id] = next;
        changed = true;
      }
    }
    final newest = conversation.turns.lastOrNull;
    final latest = newest != null && newest.speaker.isAgent ? newest.ui : null;
    if (latest != _latest) {
      _latest = latest;
      changed = true;
    }
    return changed;
  }

  /// The custom data of each agent reply in [messages] (each message's id and custom data, oldest
  /// first, as a Stream Chat channel lists them) that shows the socket's UI, by message id: its
  /// own, with `ai_ui` replaced.
  ///
  /// A message missing from it shows its own custom data. A reply Chat is still writing
  /// (`generating`), whose own `ai_ui` is not complete, shows its turn's UI, matched by the
  /// `turn_id` the router writes on it. Before its turn id is in Chat, the newest reply being
  /// written shows [latest]. Once Chat says a reply is written, what Chat stored shows. A UI with
  /// no statement finished yet, or with no content at all, leaves the reply its text.
  ///
  /// While neither a message nor its turn's UI changes, its custom data is the same unmodifiable
  /// map as the last time, so a caller can keep what it built from it. That is known by the
  /// identity of each message's `custom` map: one changed in place shows the old overlay, and a
  /// new map each call never hits it.
  Map<String, Map<String, Object?>> overlay(List<LiveUIMessage> messages) {
    if (_byTurn.isEmpty) return {};
    final latestGenerating = _findLatestGenerating(messages);
    final overlaid = <String, Map<String, Object?>>{};
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      if (!isAssistantStreamMessage(message.custom) || !_showsLiveUI(message.custom)) continue;
      final turnId = extractStreamTurnId(message.custom);
      final ui = turnId != null ? _byTurn[turnId] : (i == latestGenerating ? latest : null);
      if (ui == null || ui.content.isEmpty) continue;
      overlaid[message.id] = _customWith(message.custom, ui);
    }
    return overlaid;
  }

  Map<String, Object?> _customWith(Map<String, Object?> own, TurnUI ui) {
    final cached = _cache[own];
    if (cached != null && cached.ui == ui) return cached.custom;
    final custom = Map<String, Object?>.unmodifiable({...own, 'ai_ui': ui.customData});
    _cache[own] = (ui: ui, custom: custom);
    return custom;
  }

  static int _findLatestGenerating(List<LiveUIMessage> messages) {
    for (var i = messages.length - 1; i >= 0; i--) {
      final custom = messages[i].custom;
      if (isAssistantStreamMessage(custom) && custom['generating'] == true) return i;
    }
    return -1;
  }

  /// Whether a reply shows the socket's UI rather than what Chat stored: while Chat says it is
  /// being written and its UI isn't complete there.
  static bool _showsLiveUI(Map<String, Object?> custom) {
    final stored = custom['ai_ui'];
    return custom['generating'] == true &&
        !(stored is Map<Object?, Object?> && stored['status'] == 'complete');
  }
}
