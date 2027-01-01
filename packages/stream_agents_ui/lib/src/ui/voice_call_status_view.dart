import 'package:flutter/foundation.dart' show internal;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart';

import 'ai_translations.dart';
import 'call_time.dart';

/// Builds the line of a finished voice [call] in a conversation.
typedef VoiceCallStatusBuilder = Widget Function(BuildContext context, VoiceCallRecord call);

/// The line a voice call leaves in the conversation: how long it lasted, or that it came to
/// nothing.
///
/// `MessageList` shows one for each of [AgentSessionController.voiceCalls].
class VoiceCallStatusView extends StatelessWidget {
  /// Creates a [VoiceCallStatusView] for [call].
  const VoiceCallStatusView({super.key, required this.call});

  /// The call, once it is over.
  final VoiceCallRecord call;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final icons = context.streamIcons;
    final spacing = context.streamSpacing;
    final translations = AITranslations.of(context);
    final (icon, iconColor, text) = switch (call.outcome) {
      VoiceCallOutcome.ended => (
        Icons.graphic_eq,
        colors.textSecondary,
        translations.voiceCallEnded(formatCallTime(call.duration ?? Duration.zero)),
      ),
      VoiceCallOutcome.cancelled => (
        icons.phoneDownFill,
        colors.textSecondary,
        translations.voiceCallCancelled,
      ),
      VoiceCallOutcome.failed => (
        icons.exclamationCircleFill,
        colors.accentError,
        translations.voiceCallFailed,
      ),
    };
    final style = context.streamTextTheme.captionDefault;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: spacing.xs,
          children: [
            Icon(icon, size: 16, color: iconColor),
            Flexible(
              child: Text(
                text,
                style: style.copyWith(
                  color: colors.textSecondary,
                  letterSpacing: style.letterSpacing ?? 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The empty state of a conversation, [child], under the lines of the voice [calls] made in it.
@internal
class UnderEmptyVoiceCalls extends StatelessWidget {
  /// Creates an [UnderEmptyVoiceCalls].
  const UnderEmptyVoiceCalls({
    super.key,
    required this.calls,
    this.builder,
    required this.padding,
    required this.child,
  });

  /// The calls, oldest first.
  final List<VoiceCallRecord> calls;

  /// Builds each call's line in place of the [VoiceCallStatusView].
  final VoiceCallStatusBuilder? builder;

  /// The room around the lines, except under them.
  final EdgeInsets padding;

  /// The empty state.
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Many calls leave the empty state its room, and scroll with the latest in view.
        if (calls.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 4),
            child: SingleChildScrollView(
              reverse: true,
              padding: padding.copyWith(bottom: 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final call in calls)
                    KeyedSubtree(
                      key: ValueKey(call.id),
                      child: builder?.call(context, call) ?? VoiceCallStatusView(call: call),
                    ),
                ],
              ),
            ),
          ),
        Expanded(child: child),
      ],
    ),
  );
}
