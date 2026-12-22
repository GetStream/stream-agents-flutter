import 'dart:async';
import 'dart:ui' show FlutterView, ImageFilter;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_core_flutter/core.dart';

import 'agent_chat.dart';
import 'brand_theme.dart';
import 'smooth_size.dart';
import 'voice_screen.dart';

/// One conversation: the messages, the composer floating over them, and the way into voice mode.
///
/// Backed by [AgentSessionController] (via [AgentChat]), which deletes a new conversation's session
/// if it is left unsent, attaches progressively to existing sessions so history renders while the
/// socket connects, and hands off seamlessly into [VoiceScreen] via `controller.voice`. A new
/// conversation's session opens as its first message is written.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.sessionId,
    required this.onStarted,
    required this.starters,
    required this.writing,
  });

  /// The conversation to carry on, or null for a new one.
  final String? sessionId;

  /// Called with the session a new conversation became, once it is first written or talked to.
  final ValueChanged<String> onStarted;

  /// Whether a new conversation's starters are open as a list, so the app bar can close them.
  final ExpansibleController starters;

  /// Whether the person is writing with no starter picked, which hides the starters, and so the
  /// app bar's button that closes them.
  final ValueNotifier<bool> writing;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _starters = [
    SuggestionCard(
      id: 'calendar',
      icon: Icons.calendar_today_outlined,
      title: "What's on my calendar today?",
      body: "List today's meetings with their times and who's in each, and flag any that overlap.",
      highlight: "today's meetings",
      actionTitle: 'Check my calendar',
      prompt: "What's on my calendar today?",
    ),
    SuggestionCard(
      id: 'reminder',
      icon: Icons.notifications_none,
      title: 'Remind me to call mum at 6pm',
      body: "Set a reminder for six this evening, so the call home doesn't slip through the day.",
      highlight: 'six this evening',
      actionTitle: 'Set the reminder',
      prompt: 'Remind me to call mum at 6pm',
    ),
    SuggestionCard(
      id: 'weekend',
      icon: Icons.map_outlined,
      title: 'Plan a weekend in Ohrid',
      body:
          'Two days by the lake: where to stay, what to see in the old town and where to eat, '
          'with a plan for each day.',
      highlight: 'a plan for each day',
      actionTitle: 'Plan my weekend',
      prompt: 'Plan a weekend in Ohrid',
    ),
    SuggestionCard(
      id: 'dinner',
      icon: Icons.restaurant,
      title: 'What should I cook tonight?',
      body:
          "A quick dinner from what's usually in the kitchen, with the steps to make it in under "
          'half an hour.',
      highlight: 'under half an hour',
      actionTitle: 'Find a recipe',
      prompt: 'What should I cook tonight?',
    ),
  ];

  static final _thinkHarder = ChatOption(
    id: AgentChat.thinkHarder,
    text: 'Think harder',
    description: 'More time to reason before answering',
    // Core has no thinking glyph; its bolt reads as "more effort".
    icon: StreamIcons().bolt,
  );

  final _composer = MessageComposerController(chatOptions: [_thinkHarder], maxAttachments: 10);
  final _composerFocus = FocusNode();
  final _keyboardUp = ValueNotifier(false);
  // The window's own insets: the Scaffold takes the keyboard out of its body's MediaQuery.
  late FlutterView _view;
  String? _pickedPrompt;

  late final _chat = AgentChat(
    widget.sessionId,
    composer: _composer,
    onSessionStarted: widget.sessionId == null ? widget.onStarted : null,
  );

  @override
  void initState() {
    super.initState();
    _chat.controller.addListener(_foldStartersOnceStarted);
    widget.starters.addListener(_unpickOnClose);
    WidgetsBinding.instance.addObserver(this);
    for (final listenable in [_composerFocus, _keyboardUp, _composer]) {
      listenable.addListener(_syncWriting);
    }
    _composer.addListener(_openWhileWriting);
  }

  // Opening a session takes seconds, so a new conversation's opens as its first message is written
  // rather than once it is sent. One that failed to open waits for Retry or the question.
  void _openWhileWriting() {
    final controller = _chat.controller;
    if (widget.sessionId != null || !_composer.hasContent) return;
    if (controller.connection.value is! SessionConnectionIdle) return;
    unawaited(controller.open().then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.of(context);
    didChangeMetrics();
  }

  // A hardware keyboard still leaves a strip at the bottom, such as Gboard's toolbar or the
  // navigation bar grown to switch keyboards, far shorter than a keyboard.
  @override
  void didChangeMetrics() => _keyboardUp.value =
      (_view.viewInsets.bottom - _view.viewPadding.bottom) / _view.devicePixelRatio > 100;

  // Android's back button and a hardware keyboard leave the composer focused with no keyboard on
  // screen, and the starters in reach.
  bool get _isComposing => (_composerFocus.hasFocus && _keyboardUp.value) || _composer.hasContent;

  void _syncWriting() => widget.writing.value = _pickedPrompt == null && _isComposing;

  void _pick(SuggestionCard card) {
    _pickedPrompt = card.prompt;
    _composer.textEditingController.value = TextEditingValue(
      text: card.prompt,
      selection: TextSelection.collapsed(offset: card.prompt.length),
    );
    _composerFocus.requestFocus();
  }

  // Closing the starters takes the picked prompt back out, with the focus it gave the composer,
  // unless it was changed.
  void _unpickOnClose() {
    if (widget.starters.isExpanded) return;
    if (_pickedPrompt case final prompt? when _composer.text == prompt) {
      _composerFocus.unfocus();
      _composer.text = '';
    }
    _pickedPrompt = null;
    _syncWriting();
  }

  // The starters give way to the conversation, which the app bar's ✕ has no business closing.
  void _foldStartersOnceStarted() {
    final session = _chat.controller;
    if (session.messages.value.isNotEmpty || session.pendingMessage.value != null) {
      widget.starters.collapse();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final listenable in [_composerFocus, _keyboardUp, _composer]) {
      listenable.removeListener(_syncWriting);
    }
    _composer.removeListener(_openWhileWriting);
    _chat.controller.removeListener(_foldStartersOnceStarted);
    widget.starters.removeListener(_unpickOnClose);
    _chat.dispose();
    _composer.dispose();
    _composerFocus.dispose();
    _keyboardUp.dispose();
    super.dispose();
  }

  /// Switches to voice mode on this conversation, using the session's attached [VoiceController].
  Future<void> _talk() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => VoiceScreen(chat: _chat),
      ),
    );
  }

  // What failed: a question, the answer or older messages; opening the session; or its socket,
  // stopped for good.
  AgentsException? _failure(AgentSessionSnapshot snapshot) => switch (snapshot) {
    AgentSessionSnapshot(status: ThinkingStatusError(:final cause?)) => cause,
    AgentSessionSnapshot(connection: SessionConnectionFailed(:final cause?)) => cause,
    _ => _chat.controller.session?.failure.value,
  };

  String? _failureText(AgentSessionSnapshot snapshot, String? toolFailure) =>
      switch (_failure(snapshot)) {
        final error? => userFacingErrorMessage(error, translations: AITranslations.of(context)),
        null => toolFailure,
      };

  // A conversation from the list whose session is not open yet, or could not be opened.
  bool get _isOpeningExisting =>
      widget.sessionId != null && _chat.controller.connection.value is! SessionConnectionReady;

  VoidCallback? _retryAction(AgentSessionSnapshot snapshot) {
    if (snapshot.status case ThinkingStatusError(:final canRetry)) {
      return canRetry ? () => unawaited(_chat.controller.retry()) : null;
    }
    if (_failure(snapshot) != null) return () => unawaited(_chat.controller.retry());
    return null;
  }

  // A conversation from the list that could not open keeps its failure and Retry. A question
  // asked in it that failed can be taken back, and the conversation is then opened again.
  VoidCallback? _dismissAction(AgentSessionSnapshot snapshot) {
    final controller = _chat.controller;
    if (snapshot.status is ThinkingStatusError) {
      if (!_isOpeningExisting) return controller.clearError;
      return () {
        controller.clearError();
        // A failure to open shows through `connection`.
        unawaited(controller.open().then<void>((_) {}, onError: (Object _) {}));
      };
    }
    if (snapshot.connection is SessionConnectionFailed && !_isOpeningExisting) {
      return controller.clearError;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AgentSessionBuilder(
      controller: _chat.controller,
      builder: (context, snapshot, _) {
        final workingStatus = switch (snapshot.status) {
          final ThinkingStatusThinking thinking
              when thinking.label != null || thinking.skills.isNotEmpty =>
            thinking,
          _ => null,
        };
        final showInitialLoader =
            snapshot.connection is SessionConnectionConnecting &&
            snapshot.messages.isEmpty &&
            snapshot.pendingMessage == null &&
            _isOpeningExisting;
        final isWelcoming =
            snapshot.messages.isEmpty && snapshot.pendingMessage == null && !showInitialLoader;

        return FloatingComposer(
          composer: ValueListenableBuilder<String?>(
            valueListenable: _chat.toolFailure,
            builder: (context, toolFailure, _) =>
                _composerBar(snapshot: snapshot, toolFailure: toolFailure),
          ),
          child: showInitialLoader
              ? const SafeArea(
                  top: false,
                  child: Center(child: CircularProgressIndicator.adaptive()),
                )
              : isWelcoming
              ? ListenableBuilder(
                  listenable: Listenable.merge([_composerFocus, _keyboardUp, _composer]),
                  builder: (context, _) => SuggestionCardDeck(
                    cards: _starters,
                    controller: widget.starters,
                    isComposing: _isComposing,
                    header: const DefaultSessionEmptyState(),
                    onSelect: _pick,
                  ),
                )
              : NotificationListener<ScrollUpdateNotification>(
                  onNotification: (notification) {
                    if (notification.dragDetails != null) {
                      FocusManager.instance.primaryFocus?.unfocus();
                    }
                    return false;
                  },
                  child: AgentChatScope(
                    chat: _chat,
                    child: BrandThemeScope(
                      child: MessageList(
                        controller: _chat.controller,
                        uiBuilder: _chat.buildUI,
                        // A reply's text gives way to its UI as the UI arrives, rather than
                        // jumping. Only then: a text-only reply streams smoothly without
                        // animation lag, and reopened history renders immediately.
                        assistantMessageBuilder: (_, message, defaultView) => SmoothSize(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOut,
                          animates: message.uiDocument != null && message.isGenerating,
                          child: defaultView,
                        ),
                        footer: workingStatus != null
                            ? AITypingIndicatorView(
                                text:
                                    workingStatus.label ??
                                    AITranslations.of(context).workingOn(workingStatus.skills),
                              )
                            : null,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  /// The status/error pills and composer over the bottom of the conversation.
  Widget _composerBar({required AgentSessionSnapshot snapshot, required String? toolFailure}) {
    final colors = context.streamColorScheme;
    final failure = _failureText(snapshot, toolFailure);
    final retry = _retryAction(snapshot);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (snapshot.isReconnecting && failure == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _Frosted(
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    const SizedBox.square(
                      dimension: 12,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    ),
                    Text(
                      'Reconnecting…',
                      style: context.streamTextTheme.captionDefault.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (failure != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _FailureBanner(
              message: failure,
              onRetry: retry,
              onDismiss: _dismissAction(snapshot),
            ),
          ),
        MessageComposer(
          session: _chat.controller,
          focusNode: _composerFocus,
          trailingBuilder: (context, _) => _VoiceButton(onPressed: _talk),
        ),
      ],
    );
  }
}

/// The button into voice, in the send button's place while there is nothing to send, and in its
/// size and colors so the two swap without a jump.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 6, 6),
      child: Tooltip(
        message: 'Talk to Juno',
        child: Material(
          color: colors.accentPrimary,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox.square(
              dimension: 36,
              child: Icon(Icons.graphic_eq, size: 20, color: colors.textOnAccent),
            ),
          ),
        ),
      ),
    );
  }
}

/// A frosted glass that lets the conversation show through, blurred and tinted with the page,
/// where something floats over it.
class _Frosted extends StatelessWidget {
  const _Frosted({required this.shape, required this.child});

  final ShapeBorder shape;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(shape: shape),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      // The tint keeps small text readable over a busy conversation.
      child: ColoredBox(
        color: context.streamColorScheme.backgroundApp.withValues(alpha: 0.8),
        child: child,
      ),
    ),
  );
}

/// A failure above the composer: a tint of the error color with a hairline of it, the message, and
/// what can be done about it.
class _FailureBanner extends StatelessWidget {
  const _FailureBanner({required this.message, this.onRetry, this.onDismiss});

  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    const text = TextStyle(fontSize: 13, height: 18 / 13);
    ButtonStyle action(Color color) => TextButton.styleFrom(
      foregroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(colors.accentError.withValues(alpha: 0.08), colors.backgroundApp),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.accentError.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Icon(Icons.error_rounded, size: 16, color: colors.accentError),
            Expanded(
              child: Text(message, style: text.copyWith(color: colors.textPrimary)),
            ),
            if (onRetry case final retry?)
              TextButton(
                onPressed: retry,
                style: action(colors.accentPrimary),
                child: Text('Retry', style: text.copyWith(fontWeight: FontWeight.w600)),
              ),
            if (onDismiss case final dismiss?)
              TextButton(
                onPressed: dismiss,
                style: action(colors.textSecondary),
                child: const Text('Dismiss', style: text),
              ),
          ],
        ),
      ),
    );
  }
}
