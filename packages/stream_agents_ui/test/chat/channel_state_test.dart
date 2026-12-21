import 'package:stream_agents_ui/src/chat/channel_message.dart';
import 'package:stream_agents_ui/src/chat/channel_state.dart';
import 'package:stream_agents_ui/src/chat/chat_event.dart';
import 'package:test/test.dart';

import '../support/chat_fixtures.dart';
import '../support/chat_harness.dart';
import '../support/fake_stream_chat.dart';

void main() {
  group('ChannelState', () {
    test('a page shorter than asked for is the whole channel', () {
      final state = ChannelState()..loadLatest(heldMessages(['m1', 'm2']), limit: 3);

      expect(idsOf(state), ['m1', 'm2']);
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    test('older pages come before the oldest held until one is short', () {
      final state = ChannelState()..loadLatest(heldMessages(['m4', 'm5', 'm6']), limit: 3);
      expect(state.hasLoadedAllPrevious, isFalse);

      expect(state.loadOlder(heldMessages(['m1', 'm2', 'm3']), before: 'm4', limit: 3), isTrue);
      expect(state.hasLoadedAllPrevious, isFalse);
      // One already held, as a page that overlaps, is not shown twice.
      expect(state.loadOlder(heldMessages(['m0', 'm1']), before: 'm1', limit: 3), isTrue);

      expect(idsOf(state), ['m0', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6']);
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    // The channel was read again meanwhile, so the page no longer comes before what is held and
    // would leave a hole in it.
    test('an older page that no longer comes before the oldest is not taken', () {
      final state = ChannelState()
        ..loadLatest(heldMessages(['m4', 'm5', 'm6']), limit: 3)
        ..loadLatest(heldMessages(['m10', 'm11', 'm12']), limit: 3);

      expect(state.loadOlder(heldMessages(['m1', 'm2', 'm3']), before: 'm4', limit: 3), isFalse);
      expect(idsOf(state), ['m10', 'm11', 'm12']);
    });

    // A socket that opened again reads the newest page: from the first message it holds on, the
    // page is the channel now, so what came meanwhile is added, what changed is replaced, and
    // what was deleted for good meanwhile goes. What was loaded before it stays, as it was.
    test('the newest page read again keeps what came before it and takes what changed', () {
      final state = ChannelState()..loadLatest(heldMessages(['m3', 'm4', 'm5']), limit: 3);
      state.loadOlder(heldMessages(['m1', 'm2']), before: 'm3', limit: 3);
      final kept = state.messages[2];

      state.loadLatest([
        ...heldMessages(['m3']),
        ChannelMessage(id: 'm4', text: 'edited'),
        ...heldMessages(['m6']),
      ], limit: 3);

      expect(idsOf(state), ['m1', 'm2', 'm3', 'm4', 'm6']);
      expect(state.messages[3].text, 'edited');
      expect(state.messages[2], same(kept));
      expect(state.hasLoadedAllPrevious, isTrue);
    });

    // More than a page came while the socket was away: there is no telling what lies between, so
    // the channel starts over from the page, with older ones to load.
    test('a newest page that holds nothing known starts over', () {
      final state = ChannelState()
        ..loadLatest(heldMessages(['m1']), limit: 3)
        ..loadLatest(heldMessages(['m7', 'm8', 'm9']), limit: 3);

      expect(idsOf(state), ['m7', 'm8', 'm9']);
      expect(state.hasLoadedAllPrevious, isFalse);
    });

    test('events add, replace and remove messages', () {
      final state = ChannelState()..loadLatest(heldMessages(['m1', 'm2']), limit: 30);

      final changes = [
        chatEvent('message.new', chatMessage('m3')),
        chatEvent('message.new', chatMessage('m1', text: 'again')),
        chatEvent('message.updated', chatMessage('m2', text: 'edited')),
        chatEvent('message.deleted', chatMessage('m3', deleted: true), hard: true),
        chatEvent('message.deleted', chatMessage('m1', deleted: true)),
      ].map((frame) => state.apply(readFrame(frame) as ChatEvent)).toList();

      expect(changes, [true, true, true, true, true]);
      expect(idsOf(state), ['m1', 'm2']);
      expect([for (final m in state.messages) m.isDeleted], [true, false]);
      expect(state.messages[1].text, 'edited');
    });

    test('what the channel does not show changes nothing', () {
      final state = ChannelState()..loadLatest(heldMessages(['m1']), limit: 30);

      final changes = [
        chatEvent('message.new', chatMessage('t1', parent: 'm1')),
        chatEvent('message.updated', chatMessage('unknown')),
        chatEvent('message.deleted', chatMessage('unknown'), hard: true),
        chatEvent('reaction.new', chatMessage('m1', text: 'with a reaction')),
        '{"type":"typing.start","cid":"messaging:c1"}',
      ].map((frame) => state.apply(readFrame(frame) as ChatEvent)).toList();

      expect(changes, [false, false, false, false, false]);
      expect(idsOf(state), ['m1']);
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
      ].map((frame) => state.apply(readFrame(frame) as ChatEvent)).toList();

      expect(stale, [false, false, false]);
      expect([for (final m in state.messages) m.text], ['Order 1042 shipped', '']);
      expect([for (final m in state.messages) m.isDeleted], [false, true]);

      final newer = chatEvent(
        'message.updated',
        at(chatMessage('reply', text: 'Order 1042 arrived'), 1796861006000000000),
      );
      expect(state.apply(readFrame(newer) as ChatEvent), isTrue);
      expect(state.messages.first.text, 'Order 1042 arrived');

      final next = chatEvent(
        'message.updated',
        at(chatMessage('reply', text: 'Order 1042 arrived today'), 1796861005500000000),
      );
      expect(state.apply(readFrame(next) as ChatEvent), isTrue);
      expect(state.messages.first.text, 'Order 1042 arrived today');
    });

    // Every update carries the next window of a reply's thinking, the reply's own message or not.
    test("an update carries the reply's thinking", () {
      final state = ChannelState();

      expect(state.apply(readFrame(ChatFixtures.messageUpdated) as ChatEvent), isTrue);
      expect(state.reasoning[(message: 'probe-d4d47371', step: 'r1')], 'Looking up the order');
      expect(state.messages, isEmpty, reason: 'an update for a message not held does not add it');
    });
  });
}
