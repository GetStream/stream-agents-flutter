import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_core_flutter/core.dart';

import 'agent_chat.dart';
import 'assistant.dart';
import 'brand_theme.dart';
import 'smooth_size.dart';
import 'voice_mode.dart';

/// One conversation: the messages, the composer floating over them, and the way into voice mode.
///
/// Backed by [AgentChat], and by the [VoiceMode] that carries the conversation onto a call.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.sessionId, required this.onStarted, this.agents});

  /// The conversation to carry on, or null for a new one.
  final String? sessionId;

  /// Called with the session a new conversation became, once it is first written or talked to.
  final ValueChanged<String> onStarted;

  /// Where the conversation is held: [Assistant.agents] unless given.
  final StreamAgents? agents;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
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
    id: 'think_harder',
    title: 'Think harder',
    description: 'More time to reason before answering',
    // Core has no thinking glyph; its bolt reads as "more effort".
    icon: StreamIcons().bolt,
    reasoningEffort: 'high',
  );

  final _composer = MessageComposerController(chatOptions: [_thinkHarder], maxAttachments: 10);

  late final _chat = AgentChat(
    widget.sessionId,
    agents: widget.agents,
    composer: _composer,
    onSessionStarted: widget.sessionId == null ? widget.onStarted : null,
  );

  late final _voiceMode = VoiceMode(_chat);

  @override
  void dispose() {
    _voiceMode.dispose();
    _chat.dispose();
    _composer.dispose();
    super.dispose();
  }

  void _openCall() => unawaited(_voiceMode.openScreen(context));

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollUpdateNotification>(
    onNotification: (notification) {
      if (notification.dragDetails == null) return false;
      // Not the composer's own text, which scrolls too.
      if (notification.context?.findAncestorWidgetOfExactType<MessageList>() != null) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      return false;
    },
    child: AgentChatScope(
      chat: _chat,
      child: BrandThemeScope(
        child: AgentSessionView(
          controller: _chat.controller,
          ui: _chat.ui,
          suggestionCards: _starters,
          topBarBuilder: (_, _) => ListenableBuilder(
            listenable: _voiceMode,
            builder: (_, _) => VoiceCallBar(
              voice: _voiceMode.voice,
              isVisible: !_voiceMode.isScreenOpen,
              onOpenCall: _openCall,
              // Clear of the line under the app bar.
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            ),
          ),
          headerBuilder: (_, _) => _ToolFailure(_chat.toolFailure),
          composerTrailingBuilder: (_, _) =>
              _VoiceButton(voice: _voiceMode.voice, onPressed: _openCall),
          assistantMessageBuilder: _easeIntoUI,
        ),
      ),
    ),
  );

  // A reply's text gives way to its UI as the UI arrives, rather than jumping. Only then: a
  // text-only reply streams smoothly without animation lag, and reopened history renders
  // immediately.
  static Widget _easeIntoUI(BuildContext context, AIMessage message, Widget defaultView) =>
      SmoothSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        animates: message.parts.any((part) => part.ui != null) && message.isGenerating,
        child: defaultView,
      );
}

/// The button into voice, in the send button's place while there is nothing to send, and in its
/// size and colors so the two swap without a jump. It does nothing while a call is on.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton({required this.voice, required this.onPressed});

  final VoiceController voice;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 6, 6),
      child: ListenableBuilder(
        listenable: Listenable.merge([voice.isStarting, voice.isJoined]),
        builder: (context, _) {
          final isOnCall = voice.isStarting.value || voice.isJoined.value;
          return Tooltip(
            message: 'Talk to Juno',
            child: Material(
              color: isOnCall ? colors.backgroundDisabled : colors.accentPrimary,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: isOnCall ? null : onPressed,
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(
                    Icons.graphic_eq,
                    size: 20,
                    color: isOnCall ? colors.textDisabled : colors.textOnAccent,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Why the tables of a seat selector can't be booked, over the conversation.
class _ToolFailure extends StatelessWidget {
  const _ToolFailure(this.failure);

  final ValueListenable<String?> failure;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: failure,
    builder: (context, failure, _) {
      if (failure == null) return const SizedBox.shrink();
      final colors = context.streamColorScheme;
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.backgroundErrorSubtle,
          borderRadius: BorderRadius.all(context.streamRadius.lg),
        ),
        child: Text(
          failure,
          style: context.streamTextTheme.metadataDefault.copyWith(color: colors.textPrimary),
        ),
      );
    },
  );
}
