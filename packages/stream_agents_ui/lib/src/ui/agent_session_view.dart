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

/// Drop-in full chat screen powered by [AgentSessionController], [MessageList], and
/// [MessageComposer].
///
/// Handles initial connection loading, full-screen connection failure and offline banners,
/// reconnecting status banners, quick-reply suggestion chips or a [SuggestionCardDeck], live
/// [ToolCallsPanel] and [AITypingIndicatorView] footers, optional generative UI via [ui],
/// custom code fences via [fenceBuilder], the composer's attach menu and dictation, and a slot for
/// the app's own widget in the composer's field — working out of the box inside any plain
/// [MaterialApp].
///
/// The composer, with the suggestions and the error banner above it, floats over the end of the
/// conversation, which scrolls on beneath it, as in a [FloatingComposer].
///
/// A conversation whose session opens at once shows the connecting view until it is open, above
/// the composer, which can already be written in and sent from. If it fails to open, the failure
/// and its Retry fill the screen with [showErrorBanner] on, unless there is an [errorBuilder] and
/// no [connectionFailedBuilder].
///
/// Once on screen, the conversation and what is written in the composer stay there, also while an
/// empty one opens or fails to, such as when the app calls [AgentSessionController.open] as the
/// first message is written. Failures then show in the error banner above the composer, and the
/// connecting view shows over the messages, if there are any.
///
/// Each region subscribes narrowly to the slice of [controller] state it renders, so streaming
/// tokens never rebuild banners, suggestions, or [MessageComposer].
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

  /// Suggestions shown as a [SuggestionCardDeck] in the conversation's place before its first
  /// message, once the session is not opening. While there are any, [suggestions] don't show.
  ///
  /// The deck's header is the empty state, from [emptyBuilder]. Picking a card puts its
  /// [SuggestionCard.prompt] in [AgentSessionController.composer], to send as it is or change
  /// first, and focuses the default [MessageComposer]: one from [messageComposerBuilder] gets the
  /// prompt without the focus.
  ///
  /// The cards blur away, leaving the empty state, while the composer holds text or photos, and
  /// while the default [MessageComposer] has focus with a keyboard on screen: one from
  /// [messageComposerBuilder] hides them only once it holds something. They come back as the folded
  /// stack.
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

  /// Optional builder displayed while the session opens.
  ///
  /// It shows above the composer, over the messages or in place of a conversation that was not on
  /// screen yet. It doesn't show over an empty conversation, nor while the first question of a new
  /// one waits.
  final WidgetBuilder? connectingBuilder;

  /// Optional builder displayed when a conversation that was not on screen yet fails to open.
  ///
  /// It fills the screen below the top bar and header, in place of the composer. `retry` opens the
  /// session again.
  final Widget Function(BuildContext context, SessionConnectionFailed failed, VoidCallback retry)?
  connectionFailedBuilder;

  /// Optional error banner builder, shown above the composer.
  ///
  /// `retry` is [AgentSessionController.retry]. Leave Retry out when
  /// [ThinkingStatusError.canRetry] is `false`, as it then only dismisses the error.
  ///
  /// While the device is offline and nothing failed, an [OfflineBanner] shows instead.
  final Widget Function(BuildContext context, AgentsException error, VoidCallback retry)?
  errorBuilder;

  /// Optional custom message list replacing the default [MessageList].
  ///
  /// It fills the conversation's area, under the floating composer, and keeps clear of it with
  /// `MediaQuery.paddingOf(context).bottom`, as [MessageList] does by itself. With [ui], it passes
  /// the conversation's messages to [AIUIHost.receive] each time they change, as [MessageList]
  /// does.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? messageListBuilder;

  /// Optional custom composer replacing the default [MessageComposer].
  ///
  /// It floats over the conversation, which scrolls on beneath it. Only a [MessageComposer] fades
  /// the conversation out behind it: a composer of your own paints its own background.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)?
  messageComposerBuilder;

  /// Optional custom reconnecting banner builder.
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot)? reconnectingBuilder;

  /// Builds a widget in the default [MessageComposer]'s field, in the send button's place
  /// whenever neither the send nor the stop button shows, such as the app's own button into
  /// voice. Forwarded to [MessageComposer.trailingBuilder].
  ///
  /// Built again as the composer's text, photos and state change. Ignored when
  /// [messageComposerBuilder] is set.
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

  /// Optional share callback forwarded to [MessageList].
  final ValueChanged<AIMessage>? onShare;

  /// Whether to show a reconnecting status banner when the socket drops, unless the error banner
  /// says that the device is offline. Defaults to `true`.
  final bool showReconnectingBanner;

  /// Whether to display error and offline feedback. Defaults to `true`.
  final bool showErrorBanner;

  /// Whether to display tool-call panels and inline non-approval tool calls. Defaults to `true`.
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
              offline: failed != null && ctrl.isOffline.value,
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
            final conversation = state.deck ? suggestionDeck : conversationChild!;
            if (!state.reopening) return conversation;
            return Stack(
              children: [
                conversation,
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
            // The error banner says that the device is offline.
            select: (ctrl) =>
                ctrl.isReconnecting.value && !(showErrorBanner && ctrl.isOffline.value),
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
