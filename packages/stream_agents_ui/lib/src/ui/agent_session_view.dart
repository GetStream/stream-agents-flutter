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
/// While a session with nothing in it and nothing sent yet opens, the connecting view shows in the
/// conversation's place, above the composer and the [suggestions]: a question asked meanwhile is
/// sent once the session is open. If it fails to open, only the failure with its retry shows,
/// without the composer, when [showErrorBanner] is on with the default error banner or a
/// [connectionFailedBuilder]; an [errorBuilder] shows above the composer instead. While a session
/// with messages on screen connects, as after Retry, the connecting view shows over the
/// conversation. A failure after the session opened shows in the error banner above the composer,
/// except that a chat lost with nothing on screen and nothing sent yet shows as a failure to open.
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
    this.suggestionCardsController,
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
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
  /// prompt without the focus. The card moves to the top and the others fade until the deck
  /// closes, which takes the prompt and the focus back unless the prompt was changed.
  ///
  /// The cards blur away while the composer holds text or photos, and while the default
  /// [MessageComposer] has focus with a keyboard on screen: one from [messageComposerBuilder]
  /// hides them only once it holds something.
  final List<SuggestionCard> suggestionCards;

  /// Whether the [suggestionCards] deck is open as a list, such as for a close button in
  /// [topBarBuilder]'s bar, which stays open while a picked card's prompt is in the composer. See
  /// [SuggestionCardDeck.controller].
  ///
  /// Without one, the view keeps its own. Either way, the deck is folded once the conversation
  /// starts.
  final ExpansibleController? suggestionCardsController;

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
  /// It shows in the room above the composer: in the conversation's place with no messages and
  /// nothing sent yet, and over the conversation with messages on screen, as after Retry. It does
  /// not show over a question waiting in a new conversation.
  final WidgetBuilder? connectingBuilder;

  /// Optional builder displayed when the session fails to open with nothing in it and nothing sent
  /// yet.
  ///
  /// It is given the [SessionConnectionFailed], with its `message`, its `cause` if there is one,
  /// and whether it failed for want of a network (`isOffline`), and a callback that retries. It
  /// fills the screen below the top bar and header in place of the composer, clear of the bottom
  /// safe area.
  final Widget Function(BuildContext context, SessionConnectionFailed failed, VoidCallback retry)?
  connectionFailedBuilder;

  /// Optional inline error banner builder, for a question, the answer or older messages that
  /// failed ([AgentSessionController.status]), a failure to open shown inline, and a session whose
  /// socket stopped for good.
  ///
  /// `retry` is [AgentSessionController.retry], which only dismisses an error trying again cannot
  /// help with: read `canRetry` on a [ThinkingStatusError] to leave Retry out for one.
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

  /// Whether to show a reconnecting status banner when the socket drops. Defaults to `true`.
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

  // Whether the session is opening with nothing in it and nothing sent yet, so the connecting view
  // shows in the conversation's place.
  bool _isConnecting(AgentSessionController ctrl) =>
      ctrl.connection.value is SessionConnectionConnecting &&
      !ctrl.hasMessages.value &&
      !ctrl.hasSent;

  // Whether the failure to open fills the screen, in the conversation's and the composer's place,
  // rather than showing in the error banner.
  bool _isConnectionFailed(AgentSessionController ctrl) =>
      showErrorBanner &&
      ctrl.connection.value is SessionConnectionFailed &&
      !ctrl.hasMessages.value &&
      !ctrl.hasSent &&
      (connectionFailedBuilder != null || errorBuilder == null);

  @override
  Widget build(BuildContext context) =>
      _SessionViewState(controller: controller, deck: suggestionCardsController, builder: _build);

  Widget _build(BuildContext context, _SessionViewStateBuilderProps props) {
    final _SessionViewStateBuilderProps(:composerFocus, :keyboardUp, :deck, :pick) = props;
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
              controller: deck,
              // A focused composer is only written in once a keyboard comes up: Android's back
              // button and a hardware keyboard leave the focus with nothing on screen.
              isComposing:
                  (composerFocus.hasFocus && keyboardUp.value) || controller.composer.hasContent,
              onSelect: (card) => pick(card.prompt),
              header: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: context.streamSpacing.md,
                children: [
                  emptyContent ?? const DefaultSessionEmptyState(),
                  // As in the message list: why a first message isn't there, such as an error
                  // to retry.
                  _SessionSelector<bool>(
                    controller: controller,
                    select: (ctrl) => ctrl.status.value is! ThinkingStatusIdle,
                    builder: (context, busy, _) =>
                        busy ? conversationFooter : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );

    Widget connectingView(BuildContext context) =>
        connectingBuilder?.call(context) ??
        Center(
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
        );

    final body =
        _SessionSelector<
          ({bool loading, SessionConnectionFailed? failed, bool offline, bool deck, bool reopening})
        >(
          controller: controller,
          select: (ctrl) {
            final loading = _isConnecting(ctrl);
            final failed = !loading && _isConnectionFailed(ctrl)
                ? ctrl.connection.value as SessionConnectionFailed
                : null;
            final hasMessages = ctrl.hasMessages.value;
            return (
              loading: loading,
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
            // Clear of the composer floating over the connecting view, and of the bottom safe area
            // under the failure, which takes the composer's place.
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
                // Centred in the room above the composer floating over the conversation.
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

    // The suggestions, the error banner and the composer, over the end of the conversation. None
    // shows while the failure to open fills the screen, with its retry.
    final composerBar = _SessionSelector<bool>(
      controller: controller,
      select: _isConnectionFailed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (effectiveSuggestions != null && effectiveSuggestions.isNotEmpty)
            _SessionSelector<bool>(
              controller: controller,
              select: (ctrl) =>
                  !ctrl.hasMessages.value && ctrl.connection.value is! SessionConnectionFailed,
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
            _SessionSelector<_Banner>(
              controller: controller,
              // The connecting view says that the session which stopped is being replaced.
              select: (ctrl) => _isConnecting(ctrl) && ctrl.session?.failure.value != null
                  ? _noBanner
                  : _bannerOf(ctrl),
              builder: (context, state, _) {
                final activeError = state.error;
                if (errorBuilder case final buildError?
                    when activeError != null || state.message != null) {
                  return buildError(
                    context,
                    activeError ?? ReportedException(message: state.message!),
                    _retry,
                  );
                }
                if (errorBuilder == null && state.offline && !state.dismissable) {
                  return OfflineBanner(onRetry: _retry);
                }
                if (activeError != null || state.message != null) {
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
            select: (ctrl) => ctrl.isReconnecting.value,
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

// What the view keeps between builds: the composer's focus and whether a keyboard is up, which
// together hide the suggestion cards, whether the deck is open, and the prompt of the card picked
// from it.
class _SessionViewState extends StatefulWidget {
  const _SessionViewState({required this.controller, required this.deck, required this.builder});

  final AgentSessionController controller;
  final ExpansibleController? deck;
  final Widget Function(BuildContext context, _SessionViewStateBuilderProps props) builder;

  @override
  State<_SessionViewState> createState() => _SessionViewStateState();
}

class _SessionViewStateBuilderProps {
  const _SessionViewStateBuilderProps({
    required this.composerFocus,
    required this.keyboardUp,
    required this.deck,
    required this.pick,
  });

  final FocusNode composerFocus;
  final ValueListenable<bool> keyboardUp;
  final ExpansibleController deck;
  final ValueChanged<String> pick;
}

class _SessionViewStateState extends State<_SessionViewState> with WidgetsBindingObserver {
  final _composerFocus = FocusNode();
  final _keyboardUp = ValueNotifier(false);
  // The window's own insets: a Scaffold takes the keyboard out of its body's MediaQuery.
  late FlutterView _view;
  String? _pickedPrompt;
  ExpansibleController? _ownDeck;
  ExpansibleController get _deck => widget.deck ?? (_ownDeck ??= ExpansibleController());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_foldOnceStarted);
    _deck.addListener(_unpickOnClose);
    WidgetsBinding.instance.addObserver(this);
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

  @override
  void didUpdateWidget(_SessionViewState oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_foldOnceStarted);
      widget.controller.addListener(_foldOnceStarted);
      // A card picked for the last conversation isn't in this one's composer.
      if (_pickedPrompt != null) {
        _pickedPrompt = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _deck.collapse();
        });
      }
    }
    if (oldWidget.deck != widget.deck) {
      (oldWidget.deck ?? _ownDeck)?.removeListener(_unpickOnClose);
      _deck.addListener(_unpickOnClose);
      // The deck lets the pick go when the new one is closed, so the prompt goes too: after this
      // build, as clearing the composer rebuilds whatever else listens to it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _unpickOnClose();
      });
    }
  }

  void _pick(String prompt) {
    _pickedPrompt = prompt;
    widget.controller.composer.textEditingController.value = TextEditingValue(
      text: prompt,
      selection: TextSelection.collapsed(offset: prompt.length),
    );
    _composerFocus.requestFocus();
  }

  // A closed deck has no pick, so the picked prompt goes too, with the focus it gave the
  // composer, unless the person changed it: the folded stack shows again.
  void _unpickOnClose() {
    if (_deck.isExpanded) return;
    final composer = widget.controller.composer;
    if (_pickedPrompt case final prompt? when composer.text == prompt) {
      _composerFocus.unfocus();
      composer.text = '';
    }
    _pickedPrompt = null;
  }

  // The deck gives way to the conversation, so it is folded for when it shows again. It also
  // goes once opening failed, such as an app opening a new conversation while a picked prompt is
  // in the composer, and folds without its pick: what the person has in the composer stays.
  void _foldOnceStarted() {
    final session = widget.controller;
    final openFailed =
        session.connection.value is SessionConnectionFailed ||
        session.session?.failure.value != null;
    if (session.hasMessages.value) {
      _deck.collapse();
    } else if (openFailed && _deck.isExpanded) {
      _pickedPrompt = null;
      _deck.collapse();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_foldOnceStarted);
    _deck.removeListener(_unpickOnClose);
    _composerFocus.dispose();
    _keyboardUp.dispose();
    _ownDeck?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _SessionViewStateBuilderProps(
      composerFocus: _composerFocus,
      keyboardUp: _keyboardUp,
      deck: _deck,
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

// What the error banner over the composer shows, in this order: the session's socket stopped for
// good, unless a failure to open it again shows; a question, the answer or older messages that
// failed; a failure to open shown inline; or no network.
typedef _Banner = ({
  AgentsException? error,
  String? message,
  bool offline,
  bool retryable,
  bool dismissable,
});

const _Banner _noBanner = (
  error: null,
  message: null,
  offline: false,
  retryable: false,
  dismissable: false,
);

_Banner _bannerOf(AgentSessionController ctrl) {
  final offline = ctrl.isOffline.value;
  // A stopped session comes first, as Retry opens it again before anything else.
  if (ctrl.connection.value is! SessionConnectionFailed) {
    if (ctrl.session?.failure.value case final failure?) {
      return (
        error: failure,
        message: null,
        offline: offline || isOfflineError(failure),
        retryable: true,
        dismissable: false,
      );
    }
  }
  if (ctrl.status.value case ThinkingStatusError(:final cause, :final message, :final canRetry)) {
    return (
      error: cause,
      message: message,
      offline: offline || isOfflineError(cause),
      retryable: canRetry,
      dismissable: true,
    );
  }
  if (ctrl.connection.value case SessionConnectionFailed(
    :final cause,
    :final message,
    isOffline: final failedOffline,
  )) {
    return (
      error: cause,
      message: message,
      offline: offline || failedOffline || isOfflineError(cause),
      retryable: true,
      dismissable: false,
    );
  }
  return (error: null, message: null, offline: offline, retryable: true, dismissable: false);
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
