import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show
        StreamButton,
        StreamButtonStyle,
        StreamButtonThemeStyle,
        StreamButtonType,
        StreamThemeExtension;

import 'ai_markdown_body.dart';
import 'ai_markdown_image_loading.dart';
import 'ai_reply_actions_view.dart';
import 'ai_translations.dart';
import 'ai_typing_indicator_view.dart';
import 'assistant_message_item.dart';
import 'code_block_view.dart';
import 'conversation_theme.dart';
import 'generative_ui/ai_ui_host.dart';
import 'session_empty_state.dart';
import 'tool_calls_panel.dart';
import 'user_message_item.dart';
import 'voice_call_rows.dart';
import 'voice_call_status_view.dart';

/// What a [MessageList] offers the person to do with its replies, besides copying and sharing
/// them.
///
/// ```dart
/// MessageList(controller: controller, actions: {MessageListAction.rate})
/// ```
enum MessageListAction {
  /// Asking the latest reply's question again, which the agent answers after the latest reply.
  /// Offered while the session can send and the agent is not answering, and not for a question with
  /// attachments, which asking again would leave out.
  regenerate,

  /// Rating replies, on this device: the router keeps no ratings.
  rate;

  /// Every action.
  static const all = {regenerate, rate};
}

/// Top-down AI conversation transcript bound directly to an [AgentSessionController].
///
/// Groups messages into turns (each user message + the assistant replies following it), pins the
/// newest turn to the viewport height so newly sent prompts scroll cleanly to the top and replies
/// stream below without layout jitter, anchors older turns above a center sliver key so upward
/// pagination (`loadOlderMessages`) never shifts what is on screen, isolates completed turns and
/// messages from streaming rebuilds, and shows a centred button that scrolls back to the end
/// whenever the user scrolls away from the latest turn.
class MessageList extends StatefulWidget {
  /// Creates an [MessageList] observing [controller].
  const MessageList({
    super.key,
    required this.controller,
    this.ui,
    this.fenceBuilder,
    this.mathBuilder,
    this.codeHighlighter,
    this.imageLoading = AIMarkdownImageLoading.never,
    this.useDollarDelimitersForMath = false,
    this.userMessageBuilder,
    this.assistantMessageBuilder,
    this.replyActionsBuilder,
    this.voiceCallStatusBuilder,
    this.onShare,
    this.onAttachmentTap,
    this.onTapLink,
    this.showToolCalls = true,
    this.showReplyActions = true,
    this.actions = const {MessageListAction.rate},
    this.footer,
    this.emptyContent,
    this.padding = const EdgeInsets.all(16),
    this.scrollController,
  });

  /// Session controller providing messages, pending message, activity, ratings, approvals, and
  /// upward pagination.
  final AgentSessionController controller;

  /// Optional host that draws replies' interactive UI ([MessagePart.ui]). The list passes it the
  /// conversation's messages ([AIUIHost.receive]) each time they change.
  final AIUIHost? ui;

  /// Optional custom code-fence builder (for example charts) forwarded to `AIMarkdownBody`.
  final CodeFenceBuilder? fenceBuilder;

  /// Optional custom LaTeX math builder forwarded to `AIMarkdownBody`.
  final MathBuilder? mathBuilder;

  /// Optional syntax highlighter forwarded to `CodeBlockView`.
  final CodeHighlighter? codeHighlighter;

  /// Which images in replies load, forwarded to `AIMarkdownBody`. Defaults to
  /// [AIMarkdownImageLoading.never].
  final AIMarkdownImageLoading imageLoading;

  /// Whether `$…$` and `$$…$$` are recognized as math delimiters.
  final bool useDollarDelimitersForMath;

  /// Optional custom builder replacing the default [UserMessageItem].
  final Widget Function(BuildContext context, AIMessage message)? userMessageBuilder;

  /// Optional custom builder replacing the default [AssistantMessageItem].
  final Widget Function(BuildContext context, AIMessage message, Widget defaultView)?
  assistantMessageBuilder;

  /// Optional custom builder replacing the default `AIReplyActionsView`.
  final Widget Function(BuildContext context, ReplyActionsOptions options)? replyActionsBuilder;

  /// Builds the line of a finished voice call ([AgentSessionController.voiceCalls]), in place of
  /// the default [VoiceCallStatusView].
  final VoiceCallStatusBuilder? voiceCallStatusBuilder;

  /// Optional share callback invoked when the user taps Share on an assistant reply.
  final ValueChanged<AIMessage>? onShare;

  /// Optional attachment tap handler.
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  /// Optional markdown link tap handler.
  final MarkdownTapLinkCallback? onTapLink;

  /// Whether to show a row for each tool call in the replies. Defaults to `true`.
  ///
  /// Approvals and sign-ins show even when this is `false`, since only the person can answer them.
  final bool showToolCalls;

  /// Whether to display reply action bars under finished assistant messages. Defaults to `true`.
  final bool showReplyActions;

  /// What the replies offer besides copying and sharing them, such as
  /// [MessageListAction.regenerate]. Rating by default. A [replyActionsBuilder] receives them as
  /// [ReplyActionsOptions.actions].
  final Set<MessageListAction> actions;

  /// Optional footer widget displayed beneath the latest turn (or empty state).
  final Widget? footer;

  /// Widget shown centered when the conversation has no messages or pending message.
  ///
  /// Defaults to [DefaultSessionEmptyState]. It scrolls once it is taller than the room it has, so
  /// it is laid out with unbounded height: it cannot use [Expanded], [Spacer] or a [ListView] that
  /// is not shrink-wrapped.
  final Widget? emptyContent;

  /// Space around the message turns.
  ///
  /// The bottom of [MediaQueryData.padding] is added on top of its bottom, so the last turn keeps
  /// clear of a composer floating over it in a [FloatingComposer]. Unlike a [ListView], which uses
  /// that padding only in place of a null `padding`, it is added to this one too: above a composer
  /// in a [Column], remove it with `MediaQuery.removePadding(removeBottom: true)`.
  ///
  /// A bottom beyond the default 16 also raises the button that scrolls to the end, so it keeps
  /// clear of what that padding clears.
  final EdgeInsets padding;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  late ScrollController _scrollController;
  late bool _ownsScrollController;
  late Listenable _transcriptListenable;
  final _centerKey = UniqueKey();
  final _turnKeys = <String, GlobalKey>{};
  final _endInView = ValueNotifier<bool>(true);
  // Kept, so it doesn't rebuild with every chunk of a reply.
  late final _scrollToEndButton = Center(child: _ScrollToEndButton(onPressed: _scrollToEnd));

  /// Cached built widgets for completed turns and unchanged messages so streaming tokens only
  /// rebuild the actively generating message.
  final _turnCache =
      <
        String,
        ({
          AIMessage? user,
          List<AIMessage> replies,
          List<VoiceCallRecord> calls,
          double gapBelow,
          Widget widget,
        })
      >{};
  final _messageCache =
      <
        String,
        ({AIMessage message, bool isPending, bool isLatest, bool regenerates, Widget widget})
      >{};

  String? _anchorTurnId;
  String? _lastTurnId;
  var _scrollGeneration = 0;
  // A count, since a sent question's scroll and its echo's can overlap.
  var _turnScrolls = 0;
  var _callCount = 0;
  ({double bottom, double height})? _lastRoom;

  Listenable _buildTranscriptListenable(AgentSessionController ctrl) => Listenable.merge([
    ctrl.messages,
    ctrl.pendingMessage,
    ctrl.status,
    ctrl.connection,
    ctrl.isLoadingOlderMessages,
    ctrl.voiceCalls,
  ]);

  @override
  void initState() {
    super.initState();
    _ownsScrollController = widget.scrollController == null;
    _scrollController = widget.scrollController ?? ScrollController();
    _scrollController.addListener(_onScroll);
    _transcriptListenable = _buildTranscriptListenable(widget.controller);
    _transcriptListenable.addListener(_onTranscriptChanged);
    widget.controller.messages.addListener(_passMessagesToUI);
    _passMessagesToUI();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clearCaches();
  }

  @override
  void didUpdateWidget(MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.messages.removeListener(_passMessagesToUI);
      widget.controller.messages.addListener(_passMessagesToUI);
      _transcriptListenable.removeListener(_onTranscriptChanged);
      _transcriptListenable = _buildTranscriptListenable(widget.controller);
      _transcriptListenable.addListener(_onTranscriptChanged);
      _callCount = 0;
      _anchorTurnId = null;
      _lastTurnId = null;
      _turnKeys.clear();
      _clearCaches();
    } else if (_configChanged(oldWidget)) {
      _clearCaches();
    }
    if (!identical(oldWidget.controller, widget.controller) || oldWidget.ui != widget.ui) {
      _passMessagesToUI();
    }
    if (!identical(oldWidget.scrollController, widget.scrollController)) {
      _scrollController.removeListener(_onScroll);
      if (_ownsScrollController) _scrollController.dispose();
      _ownsScrollController = widget.scrollController == null;
      _scrollController = widget.scrollController ?? ScrollController();
      _scrollController.addListener(_onScroll);
    }
  }

  // The padding with the bottom inset added. Read from the context of a builder below the state,
  // so an inset that changes, as a floating composer grows, doesn't clear the state's caches.
  EdgeInsets _effectivePadding(BuildContext context) =>
      widget.padding.copyWith(bottom: widget.padding.bottom + MediaQuery.paddingOf(context).bottom);

  // A list at its end stays there as its room changes: the composer over it grows or shrinks, or
  // the keyboard comes up under it. The position read here is still the last frame's.
  void _stayAtEnd({required double bottom, required double height}) {
    final room = (bottom: bottom, height: height);
    if (room == _lastRoom) return;
    // Not while a new question scrolls to the top, whose animation the jump would cut short.
    if (_lastRoom != null && _isAtEnd && _turnScrolls == 0) _jumpToEnd(1);
    _lastRoom = room;
  }

  bool get _isAtEnd =>
      _scrollController.hasClients &&
      _scrollController.position.maxScrollExtent - _scrollController.position.pixels <= 1;

  bool _configChanged(MessageList oldWidget) =>
      oldWidget.ui != widget.ui ||
      oldWidget.fenceBuilder != widget.fenceBuilder ||
      oldWidget.mathBuilder != widget.mathBuilder ||
      oldWidget.codeHighlighter != widget.codeHighlighter ||
      oldWidget.imageLoading != widget.imageLoading ||
      oldWidget.useDollarDelimitersForMath != widget.useDollarDelimitersForMath ||
      oldWidget.userMessageBuilder != widget.userMessageBuilder ||
      oldWidget.assistantMessageBuilder != widget.assistantMessageBuilder ||
      oldWidget.replyActionsBuilder != widget.replyActionsBuilder ||
      oldWidget.voiceCallStatusBuilder != widget.voiceCallStatusBuilder ||
      oldWidget.onShare != widget.onShare ||
      oldWidget.onAttachmentTap != widget.onAttachmentTap ||
      oldWidget.onTapLink != widget.onTapLink ||
      oldWidget.showToolCalls != widget.showToolCalls ||
      oldWidget.showReplyActions != widget.showReplyActions ||
      !setEquals(oldWidget.actions, widget.actions);

  void _clearCaches() {
    _turnCache.clear();
    _messageCache.clear();
  }

  void _passMessagesToUI() => widget.ui?.receive(widget.controller.messages.value);

  @override
  void dispose() {
    widget.controller.messages.removeListener(_passMessagesToUI);
    _transcriptListenable.removeListener(_onTranscriptChanged);
    _scrollController.removeListener(_onScroll);
    if (_ownsScrollController) _scrollController.dispose();
    _endInView.dispose();
    super.dispose();
  }

  void _onTranscriptChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    _updateEndInView();
    final position = _scrollController.position;
    // Trigger upward pagination when the user scrolls near the top edge.
    if (position.pixels <= position.minScrollExtent + 120 &&
        widget.controller.hasOlderMessages.value &&
        !widget.controller.isLoadingOlderMessages.value) {
      unawaited(widget.controller.loadOlderMessages());
    }
  }

  void _updateEndInView() {
    // The end is briefly out of view while a new question scrolls to the top.
    if (!_scrollController.hasClients || _turnScrolls > 0) return;
    final position = _scrollController.position;
    _endInView.value = position.maxScrollExtent - position.pixels <= 28;
  }

  void _afterFrame(VoidCallback callback) {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) callback();
      })
      ..ensureVisualUpdate();
  }

  // The list estimates where it ends from the turns it has built, until the last one is among them.
  bool get _isEndKnown => _turnKeys[_lastTurnId]?.currentContext != null;

  void _jumpToEnd([int attempts = 3]) {
    final generation = _scrollGeneration;
    _afterFrame(() {
      if (!_scrollController.hasClients || generation != _scrollGeneration) return;
      final position = _scrollController.position;
      final atEnd = position.pixels == position.maxScrollExtent;
      if (!atEnd) position.jumpTo(position.maxScrollExtent);
      // A jump to an estimated end can miss the real one, so it isn't counted.
      final left = atEnd || _isEndKnown ? attempts - 1 : attempts;
      if (left > 0) _jumpToEnd(left);
    });
  }

  void _scrollToEnd() {
    if (!_scrollController.hasClients) return;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion || !_isEndKnown) {
      _jumpToEnd(1);
    } else {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollTurnToTop(String turnId, {required bool animate, int attempts = 3}) {
    final generation = _scrollGeneration;
    _turnScrolls++;
    _afterFrame(() {
      if (!_scrollController.hasClients || generation != _scrollGeneration) {
        _onTurnScrollEnd();
        return;
      }
      final turnContext = _turnKeys[turnId]?.currentContext;
      if (turnContext == null) {
        _jumpToEnd(1);
        if (attempts > 1) {
          _scrollTurnToTop(turnId, animate: animate, attempts: attempts - 1);
        }
        _onTurnScrollEnd();
        return;
      }

      final turn = turnContext.findRenderObject()!;
      final position = _scrollController.position;
      final top = RenderAbstractViewport.of(turn).getOffsetToReveal(turn, 0).offset;
      final target = (top - widget.padding.top).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (!animate) {
        position.jumpTo(target);
        _onTurnScrollEnd();
        return;
      }
      unawaited(
        position
            .animateTo(
              target,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            )
            .whenComplete(_onTurnScrollEnd),
      );
    });
  }

  void _onTurnScrollEnd() {
    _turnScrolls--;
    if (mounted) _updateEndInView();
  }

  List<_TurnGroup> _groupTurns(List<AIMessage> messages, AIPendingMessage? pending) {
    final turns = <_TurnGroup>[];
    for (final message in messages) {
      if (message.role == MessageRole.user) {
        turns.add(_TurnGroup(id: message.id, user: message, replies: []));
      } else {
        if (!replyShows(message, widget.ui) && !message.isGenerating) continue;
        if (turns.isEmpty) {
          turns.add(_TurnGroup(id: message.id, user: null, replies: [message]));
        } else {
          turns.last.replies.add(message);
        }
      }
    }
    if (pending != null) {
      turns.add(
        _TurnGroup(
          id: pending.id,
          user: AIMessage(
            id: pending.id,
            role: MessageRole.user,
            text: pending.text,
            attachments: pending.attachments,
          ),
          replies: const [],
          isPending: true,
        ),
      );
    }
    return turns;
  }

  Widget _cachedUserMessage(BuildContext context, AIMessage userMsg, {required bool isPending}) {
    final cached = _messageCache[userMsg.id];
    if (cached != null && cached.message == userMsg && cached.isPending == isPending) {
      return cached.widget;
    }

    final built = KeyedSubtree(
      key: ValueKey<String>(userMsg.id),
      child:
          widget.userMessageBuilder?.call(context, userMsg) ??
          UserMessageItem(
            text: userMsg.text,
            attachments: userMsg.attachments,
            isPending: isPending,
            onAttachmentTap: widget.onAttachmentTap,
          ),
    );
    _messageCache[userMsg.id] = (
      message: userMsg,
      isPending: isPending,
      isLatest: false,
      regenerates: false,
      widget: built,
    );
    return built;
  }

  Widget _cachedAssistantMessage(
    BuildContext context,
    AIMessage reply,
    AgentSessionController ctrl, {
    bool isLatest = false,
    bool regenerates = false,
  }) {
    final cached = _messageCache[reply.id];
    if (cached != null &&
        cached.message == reply &&
        cached.isLatest == isLatest &&
        cached.regenerates == regenerates) {
      return cached.widget;
    }

    final defaultView = AssistantMessageItem(
      message: reply,
      controller: ctrl,
      ui: widget.ui,
      mathBuilder: widget.mathBuilder,
      fenceBuilder: widget.fenceBuilder,
      codeHighlighter: widget.codeHighlighter,
      imageLoading: widget.imageLoading,
      useDollarDelimitersForMath: widget.useDollarDelimitersForMath,
      showToolCalls: widget.showToolCalls,
      showReplyActions: widget.showReplyActions,
      replyActionsBuilder: (context, options) => _replyActions(
        context,
        reply,
        ctrl,
        rating: options.actions?.rating,
        isLatest: isLatest,
        regenerates: regenerates,
      ),
      onShare: widget.onShare == null ? null : () => widget.onShare!(reply),
      onAttachmentTap: widget.onAttachmentTap,
      onTapLink: widget.onTapLink,
    );
    final inner = widget.assistantMessageBuilder?.call(context, reply, defaultView) ?? defaultView;
    final built = KeyedSubtree(key: ValueKey<String>(reply.id), child: inner);
    _messageCache[reply.id] = (
      message: reply,
      isPending: false,
      isLatest: isLatest,
      regenerates: regenerates,
      widget: built,
    );
    return built;
  }

  Widget _replyActions(
    BuildContext context,
    AIMessage reply,
    AgentSessionController ctrl, {
    required AIMessageRating? rating,
    required bool isLatest,
    required bool regenerates,
  }) {
    final rates = widget.actions.contains(MessageListAction.rate);
    final replyActions = rates || regenerates
        ? AIReplyActions(
            rating: rates ? rating : null,
            onRegenerate: regenerates ? () => unawaited(ctrl.regenerate(reply)) : null,
            onRate: rates ? (rating) => unawaited(ctrl.rate(reply, rating)) : null,
          )
        : null;
    if (widget.replyActionsBuilder case final custom?) {
      return custom(
        context,
        ReplyActionsOptions(message: reply, isLatestReply: isLatest, actions: replyActions),
      );
    }
    return AIReplyActionsView(
      text: reply.text,
      rating: replyActions?.rating,
      onRate: replyActions?.onRate,
      onShare: widget.onShare == null ? null : () => widget.onShare!(reply),
      onRegenerate: replyActions?.onRegenerate,
    );
  }

  /// Whether [question] can be asked again: it has text, and nothing attached, which asking again
  /// would not send.
  static bool _asksAgain(AIMessage? question) =>
      question != null && question.text.trim().isNotEmpty && question.attachments.isEmpty;

  Widget _buildTurnWidget(
    BuildContext context,
    _TurnGroup turn, {
    required bool isLatest,
    required double minLatestHeight,
    required bool showThinkingIndicator,
    required Widget? footer,
    double gapBelow = _turnGap,
    bool isAnswering = false,
    Map<String?, List<VoiceCallRecord>> calls = const {},
    List<VoiceCallRecord>? callsBefore,
  }) {
    final ctrl = widget.controller;
    final key = _turnKeys.putIfAbsent(turn.id, GlobalKey.new);
    final turnCalls = [...?callsBefore, for (final id in turn.messageIds) ...?calls[id]];
    List<Widget> callLines(List<VoiceCallRecord>? calls) => [
      for (final call in calls ?? const <VoiceCallRecord>[])
        KeyedSubtree(
          key: ValueKey(call.id),
          child:
              widget.voiceCallStatusBuilder?.call(context, call) ?? VoiceCallStatusView(call: call),
        ),
    ];

    // The turn keeps one shape whether it is the latest or not, so its element, and the state of
    // what it shows (a reply's UI, say), moves with its key when a newer turn arrives.
    Widget turnView({
      required double bottom,
      Widget Function(AIMessage reply)? replyView,
      Widget? thinking,
      Widget? footer,
    }) => KeyedSubtree(
      key: key,
      child: RepaintBoundary(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: _partGap,
                children: [
                  ...callLines(callsBefore),
                  if (turn.user case final userMsg?) ...[
                    _cachedUserMessage(context, userMsg, isPending: turn.isPending),
                    ...callLines(calls[userMsg.id]),
                  ],
                  for (final reply in turn.replies) ...[
                    if (replyShows(reply, widget.ui))
                      replyView?.call(reply) ?? _cachedAssistantMessage(context, reply, ctrl),
                    ...callLines(calls[reply.id]),
                  ],
                  ?thinking,
                ],
              ),
              if (footer != null) _GapAbove(gap: _partGap, child: footer),
            ],
          ),
        ),
      ),
    );

    if (!isLatest) {
      final cached = _turnCache[turn.id];
      if (cached != null &&
          cached.user == turn.user &&
          cached.gapBelow == gapBelow &&
          listEquals(cached.replies, turn.replies) &&
          listEquals(cached.calls, turnCalls)) {
        return cached.widget;
      }

      final built = turnView(bottom: gapBelow);
      _turnCache[turn.id] = (
        user: turn.user,
        replies: List<AIMessage>.of(turn.replies),
        calls: turnCalls,
        gapBelow: gapBelow,
        widget: built,
      );
      return built;
    }

    final lastReply = turn.replies.where((reply) => replyShows(reply, widget.ui)).lastOrNull;
    var column = turnView(
      bottom: 0,
      replyView: (reply) => _cachedAssistantMessage(
        context,
        reply,
        ctrl,
        isLatest: widget.replyActionsBuilder != null && reply == lastReply,
        regenerates:
            widget.actions.contains(MessageListAction.regenerate) &&
            !isAnswering &&
            _asksAgain(turn.user) &&
            reply == lastReply,
      ),
      thinking: showThinkingIndicator ? const AITypingIndicatorView() : null,
      footer: footer,
    );

    if (minLatestHeight > 0) {
      column = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minLatestHeight),
        child: column,
      );
    }
    return column;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final messages = ctrl.messages.value;
    final pending = ctrl.pendingMessage.value;
    final status = ctrl.status.value;
    final isLoadingOlder = ctrl.isLoadingOlderMessages.value;
    final turns = _groupTurns(messages, pending);

    // Maintain anchor & scroll behavior across updates.
    if (turns.isEmpty) {
      _anchorTurnId = null;
      _lastTurnId = null;
    } else {
      final newestId = turns.last.id;
      final wasEmpty = _lastTurnId == null;
      _anchorTurnId ??= turns.first.id;
      if (!turns.any((t) => t.id == _anchorTurnId)) {
        _anchorTurnId = turns.first.id;
      }
      if (newestId != _lastTurnId) {
        final isNewUserPrompt = !wasEmpty && (turns.last.user != null || turns.last.isPending);
        _lastTurnId = newestId;
        if (wasEmpty) {
          _jumpToEnd();
        } else if (isNewUserPrompt) {
          final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
          _scrollTurnToTop(newestId, animate: !reduceMotion);
        }
      }
    }

    // Prune stale keys and caches.
    final activeTurnIds = {for (final t in turns) t.id};
    _turnKeys.removeWhere((id, _) => !activeTurnIds.contains(id));
    _turnCache.removeWhere((id, _) => !activeTurnIds.contains(id));
    final activeMessageIds = <String>{
      for (final m in messages) m.id,
      if (pending != null) pending.id,
    };
    _messageCache.removeWhere((id, _) => !activeMessageIds.contains(id));

    if (turns.isEmpty) {
      return ShowToolCalls(
        showToolCalls: widget.showToolCalls,
        child: UnderEmptyVoiceCalls(
          calls: ctrl.voiceCalls.value,
          builder: widget.voiceCallStatusBuilder,
          padding: widget.padding,
          child: Builder(
            builder: (context) => Padding(
              padding: _effectivePadding(context),
              // The inset is taken as padding, so what's inside doesn't take it again.
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: Column(
                  children: [
                    // Centered in the room left, and scrollable once it outgrows it, as when the
                    // composer grows taller than the room the empty state was laid out for.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: constraints.maxHeight),
                            child: Center(
                              child: widget.emptyContent ?? const DefaultSessionEmptyState(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ?widget.footer,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final shownIds = {for (final turn in turns) ...turn.messageIds};
    final calls = voiceCallsByMessage(
      [...messages, if (turns.last.isPending) turns.last.user!],
      ctrl.voiceCalls.value,
      isShown: (message) => shownIds.contains(message.id),
    );
    // A line that comes in at the end of a list that is there stays in view.
    if (ctrl.voiceCalls.value.length > _callCount && _isAtEnd && _turnScrolls == 0) {
      _jumpToEnd(1);
    }
    _callCount = ctrl.voiceCalls.value.length;
    // A call's line has less room under it than a turn.
    double gapBelow(_TurnGroup turn) =>
        calls.containsKey(turn.messageIds.last) ? _partGap : _turnGap;

    final latestTurn = turns.last;
    final latestHasVisibleAssistant = latestTurn.replies.any((r) => replyShows(r, widget.ui));
    final showThinking = status.isBusy && !latestHasVisibleAssistant && widget.footer == null;

    final anchorIndex = turns.indexWhere((t) => t.id == _anchorTurnId);
    final split = anchorIndex < 0 ? 0 : anchorIndex;
    final olderTurns = turns.sublist(0, split);
    final newerTurns = turns.sublist(split);

    return ShowToolCalls(
      showToolCalls: widget.showToolCalls,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = _effectivePadding(context);
          final viewportHeight = constraints.maxHeight.isFinite ? constraints.maxHeight : 0.0;
          _stayAtEnd(bottom: padding.bottom, height: viewportHeight);
          final minLatestHeight = turns.length > 1
              ? math.max<double>(0, viewportHeight - padding.top - padding.bottom)
              : 0.0;

          final colors = context.streamColorScheme;
          final scrollView = NotificationListener<ScrollStartNotification>(
            onNotification: (notification) {
              if (notification.dragDetails != null) _scrollGeneration++;
              return false;
            },
            child: CustomScrollView(
              controller: _scrollController,
              center: _centerKey,
              slivers: [
                if (olderTurns.isNotEmpty)
                  SliverPadding(
                    padding: padding.copyWith(bottom: 0),
                    sliver: SliverList.builder(
                      itemCount: olderTurns.length,
                      itemBuilder: (context, reverseIndex) {
                        final turn = olderTurns[olderTurns.length - 1 - reverseIndex];
                        return _buildTurnWidget(
                          context,
                          turn,
                          isLatest: false,
                          minLatestHeight: 0,
                          showThinkingIndicator: false,
                          footer: null,
                          // The turn below keeps the top padding it had before older ones loaded.
                          gapBelow: reverseIndex == 0
                              ? math.max(0, gapBelow(turn) - padding.top)
                              : gapBelow(turn),
                          calls: calls,
                          callsBefore: identical(turn, turns.first) ? calls[null] : null,
                        );
                      },
                    ),
                  ),
                if (isLoadingOlder)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 18,
                          child: Semantics(
                            label: AITranslations.of(context).loadingOlderMessages,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(
                                ConversationTheme.of(context).loadingIndicatorColor ??
                                    colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  key: _centerKey,
                  padding: padding,
                  sliver: SliverList.builder(
                    itemCount: newerTurns.length,
                    itemBuilder: (context, index) {
                      final turn = newerTurns[index];
                      final isLatest = index == newerTurns.length - 1;
                      return _buildTurnWidget(
                        context,
                        turn,
                        isLatest: isLatest,
                        minLatestHeight: minLatestHeight,
                        showThinkingIndicator: showThinking,
                        isAnswering: status.isBusy,
                        footer: isLatest ? widget.footer : null,
                        gapBelow: gapBelow(turn),
                        calls: calls,
                        callsBefore: identical(turn, turns.first) ? calls[null] : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          );

          return Stack(
            children: [
              // The inset is taken as padding, so the turns don't take it again.
              MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: (_) {
                    _updateEndInView();
                    return false;
                  },
                  child: scrollView,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: _endInView,
                builder: (context, endInView, _) {
                  if (endInView) return const SizedBox.shrink();
                  // Padding beyond the default 16 clears something laid over the list, which the
                  // button keeps clear of too.
                  final extraPadding = math.max<double>(0, widget.padding.bottom - 16);
                  final gap =
                      math.max<double>(16, MediaQuery.paddingOf(context).bottom) + extraPadding;
                  const tapOverhang = 4.0; // (48 tap target - 40 circle) / 2
                  return Positioned(
                    left: 0,
                    right: 0,
                    bottom: gap - tapOverhang,
                    child: _scrollToEndButton,
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

// The space between turns, and between the parts of one.
const _turnGap = 24.0;
const _partGap = 16.0;

final class _TurnGroup {
  _TurnGroup({required this.id, required this.user, required this.replies, this.isPending = false});

  final String id;
  final AIMessage? user;
  final List<AIMessage> replies;
  final bool isPending;

  Iterable<String> get messageIds => [?user?.id, for (final reply in replies) reply.id];
}

// Leaves [gap] above its child while the child has a height.
class _GapAbove extends SingleChildRenderObjectWidget {
  const _GapAbove({required this.gap, required Widget super.child});

  final double gap;

  @override
  _RenderGapAbove createRenderObject(BuildContext context) => _RenderGapAbove(gap);

  @override
  void updateRenderObject(BuildContext context, _RenderGapAbove renderObject) =>
      renderObject.gap = gap;
}

class _RenderGapAbove extends RenderShiftedBox {
  _RenderGapAbove(this._gap) : super(null);

  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _heightWith(double childHeight) => childHeight > 0 ? childHeight + _gap : 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightWith(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightWith(super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final size = child?.getDryLayout(constraints) ?? Size.zero;
    return constraints.constrain(Size(size.width, _heightWith(size.height)));
  }

  @override
  void performLayout() {
    final child = this.child!..layout(constraints, parentUsesSize: true);
    size = constraints.constrain(Size(child.size.width, _heightWith(child.size.height)));
    (child.parentData! as BoxParentData).offset = Offset(0, size.height - child.size.height);
  }
}

class _ScrollToEndButton extends StatelessWidget {
  const _ScrollToEndButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = ConversationTheme.of(context);
    return StreamButton.icon(
      icon: Icon(context.streamIcons.arrowDown),
      tooltip: AITranslations.of(context).scrollToLatest,
      style: StreamButtonStyle.secondary,
      type: StreamButtonType.outline,
      isFloating: true,
      themeStyle: StreamButtonThemeStyle.from(
        backgroundColor: theme.scrollButtonBackgroundColor,
        foregroundColor: theme.scrollButtonIconColor,
        borderColor: theme.scrollButtonBorderColor,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      onPressed: onPressed,
    );
  }
}

/// Whether [reply] shows anything: content of its own, its text, steps, attachments or sources,
/// or else the interactive UI it wrote: once [ui] draws it while it is being written, and when
/// one of [ui]'s renderers reads it after.
///
/// [MessageList] leaves out a reply that shows nothing. A list of your own can do the same.
bool replyShows(AIMessage reply, AIUIHost? ui) {
  if (reply.role == MessageRole.user) return true;
  if (reply.text.trim().isNotEmpty ||
      reply.parts.any((part) => part.ui == null) ||
      reply.attachments.isNotEmpty ||
      reply.sources.isNotEmpty) {
    return true;
  }
  final document = reply.parts.reversed.map((part) => part.ui).nonNulls.firstOrNull;
  if (ui == null || document == null) return false;
  // The thinking indicator stays until the reply's UI draws, while a finished reply's UI isn't
  // built before its row is.
  if (reply.isGenerating || document.isStreaming) {
    return AIUIView(host: ui, document: document, messageId: reply.id).canShow;
  }
  return ui.canShow(document);
}
