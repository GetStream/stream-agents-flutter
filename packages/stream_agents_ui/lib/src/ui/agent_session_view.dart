import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'agent_session_builder.dart';
import 'ai_markdown_body.dart';
import 'ai_markdown_image_loading.dart';
import 'ai_reply_actions_view.dart';
import 'ai_translations.dart';
import 'ai_typing_indicator_view.dart';
import 'code_block_view.dart';
import 'composer_attach_button.dart';
import 'conversation_theme.dart';
import 'error_banner_state.dart';
import 'floating_composer.dart';
import 'generative_ui/ai_ui_host.dart';
import 'message_composer.dart';
import 'message_composer_props.dart';
import 'message_list.dart';
import 'session_empty_state.dart';
import 'session_error_state.dart';
import 'suggestion_card.dart';
import 'suggestion_card_deck.dart';
import 'suggestions_view.dart';
import 'tool_calls_panel.dart';
import 'voice_call_status_view.dart';

/// A complete chat screen for an [AgentSessionController]: the conversation, the composer, and what
/// shows while the session opens, fails or is offline.
///
/// ```dart
/// AgentSessionView(
///   controller: controller,
///   suggestions: const ['Where is my order?'],
/// )
/// ```
///
/// It works in any [MaterialApp], and builders replace its parts. The composer floats over the
/// conversation, as in a [FloatingComposer], with the suggestions and the error banner above it.
///
/// A session that opens at once shows as connecting until it is open, and a failure to open fills
/// the screen. Once the conversation has been on screen it stays there, with what is written in the
/// composer, and failures show in the error banner instead.
///
/// A reply being written doesn't rebuild the banners, the suggestions or the composer.
class AgentSessionView extends StatelessWidget {
  /// Creates an [AgentSessionView] driven by [controller].
  const AgentSessionView({
    super.key,
    required this.controller,
    this.suggestions,
    this.suggestionCards = const [],
    this.suggestionsBuilder,
    this.backgroundColor,
    this.topBarBuilder,
    this.emptyBuilder,
    this.headerBuilder,
    this.footerBuilder,
    this.connectingBuilder,
    this.connectionFailedBuilder,
    this.errorBuilder,
    this.messageListBuilder,
    this.messageComposerBuilder,
    this.reconnectingBuilder,
    this.composerTrailingBuilder,
    this.enableAttachments = true,
    this.onPickAttachments,
    this.enableVoiceDictation = true,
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
    this.showReconnectingBanner = true,
    this.showErrorBanner = true,
    this.showToolCalls = true,
    this.showReplyActions = true,
    this.actions = const {MessageListAction.rate},
    this.padding = const EdgeInsets.all(16),
    this.onAttachmentTap,
    this.onTapLink,
  });

  /// Session controller managing messages, composer, connection status, tool calls, and errors.
  final AgentSessionController controller;

  /// Optional quick-reply suggestion prompts shown above the composer while the conversation is
  /// empty.
  final List<String>? suggestions;

  /// Suggestions shown as a [SuggestionCardDeck] under the empty state, before the first message.
  /// They replace [suggestions].
  ///
  /// Picking a card puts its [SuggestionCard.prompt] in the composer, to send or change first. The
  /// cards hide while the person writes, and come back folded once the composer is empty and the
  /// keyboard is closed.
  ///
  /// A composer from [messageComposerBuilder] is not focused when a card is picked, and the cards
  /// hide only once it holds something.
  final List<SuggestionCard> suggestionCards;

  /// Optional builder replacing the default [SuggestionsView] strip for [suggestions].
  final Widget Function(
    BuildContext context,
    List<String> suggestions,
    ValueChanged<String> onSelect,
  )?
  suggestionsBuilder;

  /// Optional background color wrapping the chat view.
  final Color? backgroundColor;

  /// Optional top bar widget placed at the top of the view above [headerBuilder].
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? topBarBuilder;

  /// Optional builder for the centered empty state when the conversation has no messages.
  ///
  /// Defaults to [DefaultSessionEmptyState].
  final WidgetBuilder? emptyBuilder;

  /// Optional header widget placed above the conversation list.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? headerBuilder;

  /// Optional footer widget placed beneath the latest turn inside [MessageList].
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? footerBuilder;

  /// Builds what shows while the session opens, in place of the conversation or over its messages.
  ///
  /// Not used while an empty conversation already on screen opens, nor while its first question
  /// waits.
  final WidgetBuilder? connectingBuilder;

  /// Builds what fills the screen when the session fails to open and the conversation was not on
  /// screen yet.
  ///
  /// It replaces the composer too, below the top bar and header. `retry` opens the session again.
  final Widget Function(BuildContext context, SessionConnectionFailed failed, VoidCallback retry)?
  connectionFailedBuilder;

  /// Builds the error banner above the composer.
  ///
  /// `retry` is [AgentSessionController.retry]. Don't offer it when [ThinkingStatusError.canRetry]
  /// is `false`: it would only dismiss the error.
  ///
  /// Without a [connectionFailedBuilder], it also shows the failures that would fill the screen.
  /// Being offline with nothing failed shows an [OfflineBanner] instead.
  final Widget Function(BuildContext context, AgentsException error, VoidCallback retry)?
  errorBuilder;

  /// Builds the message list, in place of the default [MessageList].
  ///
  /// The composer floats over it, so add `MediaQuery.paddingOf(context).bottom` to its bottom
  /// padding. With [ui], also pass the messages to [AIUIHost.receive] each time they change.
  /// [MessageList] does both by itself.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? messageListBuilder;

  /// Builds the composer, in place of the default [MessageComposer].
  ///
  /// It floats over the conversation. Give it a background of its own: only a [MessageComposer]
  /// fades out the messages behind it.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)?
  messageComposerBuilder;

  /// Optional custom reconnecting banner builder.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? reconnectingBuilder;

  /// Builds a button in the composer's field, such as one that starts voice. It shows in the send
  /// button's place while there is nothing to send or stop.
  ///
  /// Passed to [MessageComposer.trailingBuilder], so it is ignored with a [messageComposerBuilder].
  final MessageComposerSlotBuilder<MessageComposerTrailingProps>? composerTrailingBuilder;

  /// Whether the composer shows its `+` button and attach menu, forwarded to [MessageComposer].
  final bool enableAttachments;

  /// Picks the photos for the composer's Photos item in place of the system photo picker,
  /// forwarded to [MessageComposer].
  final AIAttachmentPicker? onPickAttachments;

  /// Whether the composer's field shows its dictation button, forwarded to
  /// [MessageComposer.enableVoiceDictation]. Defaults to `true`.
  final bool enableVoiceDictation;

  /// Optional host that draws replies' interactive UI with its renderers, forwarded to
  /// [MessageList].
  final AIUIHost? ui;

  /// Optional custom code-fence builder (e.g. charts) forwarded to [MessageList].
  final CodeFenceBuilder? fenceBuilder;

  /// Optional custom LaTeX renderer forwarded to [MessageList].
  final MathBuilder? mathBuilder;

  /// Optional syntax highlighter forwarded to [MessageList].
  final CodeHighlighter? codeHighlighter;

  /// Which images in replies load, forwarded to [MessageList]. Defaults to
  /// [AIMarkdownImageLoading.never].
  final AIMarkdownImageLoading imageLoading;

  /// Whether `$…$` and `$$…$$` are recognized as math delimiters.
  final bool useDollarDelimitersForMath;

  /// Optional custom user message builder forwarded to [MessageList].
  final Widget Function(BuildContext context, AIMessage message)? userMessageBuilder;

  /// Optional custom assistant message builder forwarded to [MessageList].
  final Widget Function(BuildContext context, AIMessage message, Widget defaultView)?
  assistantMessageBuilder;

  /// Optional custom reply actions builder forwarded to [MessageList].
  final Widget Function(BuildContext context, ReplyActionsOptions options)? replyActionsBuilder;

  /// Builds the line a voice call leaves in the conversation once it is over, in place of the
  /// default [VoiceCallStatusView]. Forwarded to [MessageList].
  final VoiceCallStatusBuilder? voiceCallStatusBuilder;

  /// Optional share callback forwarded to [MessageList].
  final ValueChanged<AIMessage>? onShare;

  /// Whether a banner shows while a dropped socket reconnects. Defaults to `true`.
  ///
  /// It gives way to the banner that says that the device is offline.
  final bool showReconnectingBanner;

  /// Whether errors and being offline show, in the banner and over the full screen. Defaults to
  /// `true`.
  final bool showErrorBanner;

  /// Whether to show the tools the agent calls, while it works and in its replies. Defaults to
  /// `true`.
  ///
  /// Approvals and sign-ins show even when this is `false`, since only the person can answer them.
  final bool showToolCalls;

  /// Whether to display reply action bars under finished assistant replies. Defaults to `true`.
  final bool showReplyActions;

  /// What the replies offer besides copying and sharing them, forwarded to [MessageList].
  final Set<MessageListAction> actions;

  /// Content padding forwarded to [MessageList].
  final EdgeInsets padding;

  /// Optional attachment tap handler forwarded to [MessageList].
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  /// Optional markdown link tap handler forwarded to [MessageList].
  final MarkdownTapLinkCallback? onTapLink;

  void _sendSuggestion(String text) => unawaited(controller.createResponse(text));

  void _retry() => unawaited(controller.retry());

  // What fills the view. A conversation that was on screen stays, with its composer, while its
  // session opens again or could not.
  _SessionContent _contentFor(AgentSessionController ctrl, {required bool hasShownConversation}) =>
      switch (ctrl.connection.value) {
        _ when hasShownConversation => _SessionContent.conversation,
        SessionConnectionConnecting() => _SessionContent.connecting,
        SessionConnectionFailed()
            when showErrorBanner && (connectionFailedBuilder != null || errorBuilder == null) =>
          _SessionContent.connectionFailed,
        _ => _SessionContent.conversation,
      };

  @override
  Widget build(BuildContext context) => _SessionViewState(controller: controller, builder: _build);

  Widget _build(BuildContext context, _SessionViewStateBuilderProps props) {
    final _SessionViewStateBuilderProps(:composerFocus, :keyboardUp, :hasShownConversation, :pick) =
        props;
    final colors = context.streamColorScheme;
    final effectiveSuggestions = suggestionCards.isEmpty ? suggestions : null;
    final emptyContent = emptyBuilder?.call(context);

    final conversationFooter = footerBuilder != null
        ? AgentSessionBuilder(
            controller: controller,
            builder: (context, snapshot, _) => footerBuilder!(context, snapshot),
          )
        : _DefaultConversationFooter(controller: controller, showToolCalls: showToolCalls, ui: ui);

    final Widget messageList = messageListBuilder != null
        ? AgentSessionBuilder(
            controller: controller,
            builder: (context, snapshot, _) => messageListBuilder!(context, snapshot),
          )
        : MessageList(
            controller: controller,
            ui: ui,
            fenceBuilder: fenceBuilder,
            mathBuilder: mathBuilder,
            codeHighlighter: codeHighlighter,
            imageLoading: imageLoading,
            useDollarDelimitersForMath: useDollarDelimitersForMath,
            userMessageBuilder: userMessageBuilder,
            assistantMessageBuilder: assistantMessageBuilder,
            replyActionsBuilder: replyActionsBuilder,
            voiceCallStatusBuilder: voiceCallStatusBuilder,
            onShare: onShare,
            showToolCalls: showToolCalls,
            showReplyActions: showReplyActions,
            actions: actions,
            footer: conversationFooter,
            emptyContent: emptyContent,
            padding: padding,
            onAttachmentTap: onAttachmentTap,
            onTapLink: onTapLink,
          );

    final suggestionDeck = suggestionCards.isEmpty
        ? const SizedBox.shrink()
        : ListenableBuilder(
            listenable: Listenable.merge([composerFocus, keyboardUp, controller.composer]),
            builder: (context, _) => SuggestionCardDeck(
              cards: suggestionCards,
              // A focused composer is only written in once a keyboard comes up: Android's back
              // button and a hardware keyboard leave the focus with nothing on screen.
              isComposing:
                  (composerFocus.hasFocus && keyboardUp.value) || controller.composer.hasContent,
              onSelect: (card) => pick(card.prompt),
              header: _SessionSelector<bool>(
                controller: controller,
                select: (ctrl) => ctrl.status.value is! ThinkingStatusIdle,
                child: emptyContent ?? const DefaultSessionEmptyState(),
                builder: (context, busy, empty) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: context.streamSpacing.md,
                  children: [
                    empty!,
                    // As in the message list: why a first message isn't there, such as an error
                    // to retry.
                    if (busy) conversationFooter,
                  ],
                ),
              ),
            ),
          );

    Widget connectingView(BuildContext context) =>
        connectingBuilder?.call(context) ??
        IgnorePointer(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: context.streamSpacing.sm,
              children: [
                CircularProgressIndicator.adaptive(
                  valueColor: AlwaysStoppedAnimation(
                    ConversationTheme.of(context).loadingIndicatorColor ??
                        context.streamColorScheme.textSecondary,
                  ),
                ),
                Text(
                  AITranslations.of(context).connecting,
                  style: context.streamTextTheme.bodyDefault.copyWith(
                    color: context.streamColorScheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );

    final body =
        _SessionSelector<
          ({bool loading, SessionConnectionFailed? failed, bool offline, bool deck, bool reopening})
        >(
          controller: controller,
          select: (ctrl) {
            final content = _contentFor(ctrl, hasShownConversation: hasShownConversation());
            final failed = content == _SessionContent.connectionFailed
                ? ctrl.connection.value as SessionConnectionFailed
                : null;
            final hasMessages = ctrl.hasMessages.value;
            return (
              loading: content == _SessionContent.connecting,
              failed: failed,
              offline: failed != null && (failed.isOffline || isOfflineError(failed.cause)),
              deck: suggestionCards.isNotEmpty && !hasMessages,
              reopening:
                  ctrl.messages.value.isNotEmpty &&
                  ctrl.connection.value is SessionConnectionConnecting,
            );
          },
          child: messageList,
          builder: (context, state, conversationChild) {
            // Clear of the floating composer, or of the safe area once the failure replaces it.
            Widget clearOfBottomInset(Widget child) =>
                SafeArea(top: false, left: false, right: false, child: child);
            if (state.loading) return clearOfBottomInset(connectingView(context));
            if (state.failed case final failed?) {
              final shown = state.offline && !failed.isOffline
                  ? SessionConnectionFailed(
                      message: failed.message,
                      cause: failed.cause,
                      isOffline: true,
                    )
                  : failed;
              return clearOfBottomInset(
                connectionFailedBuilder?.call(context, shown, _retry) ??
                    // Centred in the room left, and scrollable once it outgrows it, as when the
                    // keyboard is up.
                    LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: SessionErrorState(
                            error: shown.cause ?? ReportedException(message: shown.message),
                            isOffline: shown.isOffline ? true : null,
                            onRetry: _retry,
                          ),
                        ),
                      ),
                    ),
              );
            }
            final conversation = state.deck
                ? ValueListenableBuilder(
                    valueListenable: controller.voiceCalls,
                    builder: (context, calls, deck) => UnderEmptyVoiceCalls(
                      calls: calls,
                      builder: voiceCallStatusBuilder,
                      padding: padding,
                      child: deck!,
                    ),
                    child: suggestionDeck,
                  )
                : conversationChild!;
            // Always a stack, as the conversation would start over at its end in another place.
            return Stack(
              fit: StackFit.expand,
              children: [
                conversation,
                if (state.reopening)
                  // Centred in the room above the floating composer.
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                      child: Center(child: connectingView(context)),
                    ),
                  ),
              ],
            );
          },
        );

    final composerBar = _SessionSelector<bool>(
      controller: controller,
      select: (ctrl) =>
          _contentFor(ctrl, hasShownConversation: hasShownConversation()) ==
          _SessionContent.connectionFailed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (effectiveSuggestions != null && effectiveSuggestions.isNotEmpty)
            _SessionSelector<bool>(
              controller: controller,
              select: (ctrl) => !ctrl.hasMessages.value,
              builder: (context, show, _) {
                if (!show) return const SizedBox.shrink();
                if (suggestionsBuilder case final buildSuggestions?) {
                  return buildSuggestions(context, effectiveSuggestions, _sendSuggestion);
                }
                return SuggestionsView(
                  suggestions: effectiveSuggestions,
                  onSuggestionSelected: _sendSuggestion,
                );
              },
            ),
          if (showErrorBanner)
            _SessionSelector<ErrorBannerState>(
              controller: controller,
              select: errorBannerOf,
              builder: (context, state, _) {
                final activeError = state.error;
                final hasFailed = activeError != null || state.message != null;
                if (errorBuilder case final buildError? when hasFailed) {
                  return buildError(
                    context,
                    activeError ?? ReportedException(message: state.message!),
                    _retry,
                  );
                }
                if (state.offline && !state.dismissable) {
                  return OfflineBanner(onRetry: state.retryable ? _retry : null);
                }
                if (hasFailed) {
                  return AIStatusBanner(
                    icon: context.streamIcons.exclamationCircleFill,
                    message: activeError == null && !state.offline
                        ? state.message!
                        : userFacingErrorMessage(
                            activeError,
                            isOffline: state.offline,
                            translations: AITranslations.of(context),
                          ),
                    onAction: state.retryable ? _retry : null,
                    onDismiss: state.dismissable ? controller.clearError : null,
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          if (messageComposerBuilder case final buildComposer?)
            AgentSessionBuilder(
              controller: controller,
              builder: (context, snapshot, _) => buildComposer(context, snapshot),
            )
          else
            MessageComposer(
              session: controller,
              trailingBuilder: composerTrailingBuilder,
              enableAttachments: enableAttachments,
              onPickAttachments: onPickAttachments,
              enableVoiceDictation: enableVoiceDictation,
              focusNode: composerFocus,
            ),
        ],
      ),
      builder: (context, screen, bar) => screen ? const SizedBox.shrink() : bar!,
    );

    final layout = Column(
      children: [
        if (topBarBuilder case final buildTopBar?)
          AgentSessionBuilder(
            controller: controller,
            builder: (context, snapshot, _) => buildTopBar(context, snapshot),
          ),
        if (headerBuilder case final buildHeader?)
          AgentSessionBuilder(
            controller: controller,
            builder: (context, snapshot, _) => buildHeader(context, snapshot),
          ),
        if (showReconnectingBanner)
          _SessionSelector<bool>(
            controller: controller,
            // Not beside the banner that says only that the device is offline.
            select: (ctrl) {
              final banner = errorBannerOf(ctrl);
              final saysOffline = showErrorBanner && banner.offline && banner.error == null;
              return ctrl.isReconnecting.value && !saysOffline;
            },
            builder: (context, reconnecting, _) {
              if (!reconnecting) return const SizedBox.shrink();
              if (reconnectingBuilder case final buildReconnecting?) {
                return AgentSessionBuilder(
                  controller: controller,
                  builder: (context, snapshot, _) => buildReconnecting(context, snapshot),
                );
              }
              return const _DefaultReconnectingBanner();
            },
          ),
        Expanded(
          child: FloatingComposer(composer: composerBar, child: body),
        ),
      ],
    );

    final effectiveBg = backgroundColor ?? colors.backgroundApp;
    return ColoredBox(
      color: effectiveBg,
      child: ComposerFadeColor(color: effectiveBg, child: layout),
    );
  }
}

enum _SessionContent { connecting, connectionFailed, conversation }

// What the view keeps between builds: the composer's focus and whether a keyboard is up, which
// together hide the suggestion cards, and whether the conversation was on screen.
class _SessionViewState extends StatefulWidget {
  const _SessionViewState({required this.controller, required this.builder});

  final AgentSessionController controller;
  final Widget Function(BuildContext context, _SessionViewStateBuilderProps props) builder;

  @override
  State<_SessionViewState> createState() => _SessionViewStateState();
}

class _SessionViewStateBuilderProps {
  const _SessionViewStateBuilderProps({
    required this.composerFocus,
    required this.keyboardUp,
    required this.hasShownConversation,
    required this.pick,
  });

  final FocusNode composerFocus;
  final ValueListenable<bool> keyboardUp;
  final ValueGetter<bool> hasShownConversation;
  final ValueChanged<String> pick;
}

class _SessionViewStateState extends State<_SessionViewState> with WidgetsBindingObserver {
  final _composerFocus = FocusNode();
  final _keyboardUp = ValueNotifier(false);
  // The window's own insets: a Scaffold takes the keyboard out of its body's MediaQuery.
  late FlutterView _view;
  var _hasShownConversation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_rememberShownConversation);
    _rememberShownConversation();
  }

  @override
  void didUpdateWidget(_SessionViewState oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_rememberShownConversation);
    widget.controller.addListener(_rememberShownConversation);
    _hasShownConversation = false;
    _rememberShownConversation();
  }

  void _rememberShownConversation() => _hasShownConversation |=
      widget.controller.hasMessages.value ||
      switch (widget.controller.connection.value) {
        SessionConnectionIdle() || SessionConnectionReady() => true,
        SessionConnectionConnecting() || SessionConnectionFailed() => false,
      };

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

  void _pick(String prompt) {
    widget.controller.composer.textEditingController.value = TextEditingValue(
      text: prompt,
      selection: TextSelection.collapsed(offset: prompt.length),
    );
    _composerFocus.requestFocus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_rememberShownConversation);
    _composerFocus.dispose();
    _keyboardUp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _SessionViewStateBuilderProps(
      composerFocus: _composerFocus,
      keyboardUp: _keyboardUp,
      hasShownConversation: () => _hasShownConversation,
      pick: _pick,
    ),
  );
}

class _DefaultConversationFooter extends StatelessWidget {
  const _DefaultConversationFooter({
    required this.controller,
    required this.showToolCalls,
    required this.ui,
  });

  final AgentSessionController controller;
  final bool showToolCalls;
  final AIUIHost? ui;

  @override
  Widget build(BuildContext context) {
    return _SessionSelector<
      ({List<AIToolCallPart> calls, ThinkingStatusThinking? workingStatus, bool thinking})
    >(
      controller: controller,
      equals: (a, b) =>
          a.workingStatus == b.workingStatus &&
          a.thinking == b.thinking &&
          listEquals(a.calls, b.calls),
      select: (ctrl) {
        final calls = _pendingFooterToolCalls(ctrl);
        final status = ctrl.status.value;
        final workingStatus = switch (status) {
          ThinkingStatusThinking(:final label, :final skills, :final isWorking)
              when label != null || skills.isNotEmpty || isWorking =>
            status,
          _ => null,
        };
        final thinking =
            status.isBusy &&
            workingStatus == null &&
            calls.isEmpty &&
            !_latestTurnHasVisibleAssistant(ctrl);
        return (calls: calls, workingStatus: workingStatus, thinking: thinking);
      },
      builder: (context, state, _) {
        final hasCalls = state.calls.isNotEmpty;
        final typingText = _typingText(
          state.workingStatus,
          thinking: state.thinking,
          translations: AITranslations.of(context),
        );
        if (hasCalls && typingText != null) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ToolCallsPanel(toolCalls: state.calls, padding: const EdgeInsets.only(bottom: 8)),
              AITypingIndicatorView(text: typingText),
            ],
          );
        }
        if (hasCalls) {
          return ToolCallsPanel(toolCalls: state.calls, padding: EdgeInsets.zero);
        }
        if (typingText != null) {
          return AITypingIndicatorView(text: typingText);
        }
        return const SizedBox.shrink();
      },
    );
  }

  // What the typing indicator says: the agent's own words, the skills it uses, that it checks
  // sources, or that it thinks; null when it shows nothing.
  String? _typingText(
    ThinkingStatusThinking? workingStatus, {
    required bool thinking,
    required AITranslations translations,
  }) => switch (workingStatus) {
    ThinkingStatusThinking(:final label?) => label,
    ThinkingStatusThinking(:final skills) when skills.isNotEmpty => translations.workingOn(skills),
    ThinkingStatusThinking() => translations.checkingSources,
    null => thinking ? translations.thinking : null,
  };

  List<AIToolCallPart> _pendingFooterToolCalls(AgentSessionController ctrl) {
    final activeToolCalls = ctrl.activeToolCalls.value;
    if (!showToolCalls || activeToolCalls.isEmpty) return const [];
    final latestMessage = ctrl.messages.value.lastOrNull;
    if (latestMessage == null || latestMessage.parts.isEmpty) return activeToolCalls;
    final renderedIds = <String>{
      for (final part in latestMessage.parts)
        if (part.toolCall case final call?) call.id,
    };
    if (renderedIds.isEmpty) return activeToolCalls;
    return [
      for (final call in activeToolCalls)
        if (!renderedIds.contains(call.id)) call,
    ];
  }

  bool _latestTurnHasVisibleAssistant(AgentSessionController ctrl) {
    if (ctrl.pendingMessage.value != null) return false;
    final messages = ctrl.messages.value;
    for (var i = messages.length - 1; i >= 0; i--) {
      final msg = messages[i];
      if (msg.role == MessageRole.user) return false;
      if (replyShows(msg, ui)) return true;
    }
    return false;
  }
}

class _SessionSelector<T> extends StatefulWidget {
  const _SessionSelector({
    required this.controller,
    required this.select,
    required this.builder,
    this.equals,
    this.child,
  });

  final AgentSessionController controller;
  final T Function(AgentSessionController controller) select;
  final bool Function(T a, T b)? equals;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;

  @override
  State<_SessionSelector<T>> createState() => _SessionSelectorState<T>();
}

class _SessionSelectorState<T> extends State<_SessionSelector<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    _value = widget.select(widget.controller);
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(_SessionSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
    _value = widget.select(widget.controller);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final next = widget.select(widget.controller);
    final same = widget.equals?.call(_value, next) ?? (_value == next);
    if (!same && mounted) {
      setState(() => _value = next);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value, widget.child);
}

class _DefaultReconnectingBanner extends StatelessWidget {
  const _DefaultReconnectingBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: colors.backgroundSurfaceSubtle,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator.adaptive(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(
                  ConversationTheme.of(context).loadingIndicatorColor ?? colors.textSecondary,
                ),
              ),
            ),
            Text(
              AITranslations.of(context).reconnecting,
              style: context.streamTextTheme.metadataDefault.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
