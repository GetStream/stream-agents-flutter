import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_text_style.dart';
import 'voice_translations.dart';

/// Displays an interactive tool-approval card bound to an [VoiceController].
///
/// Observes [VoiceController.pendingApproval] and [VoiceController.approvalState] and submits
/// user decisions through [VoiceController.decideTool]. Renders [SizedBox.shrink] whenever there
/// is no active pending approval.
///
/// Its colors and text styles are the [ToolApprovalTheme]'s, over the defaults of a call.
class VoiceToolApprovalCard extends StatelessWidget {
  /// Creates an [VoiceToolApprovalCard] observing [voice].
  const VoiceToolApprovalCard({super.key, required this.voice});

  /// The voice controller whose pending approval and submission state are observed.
  final VoiceController voice;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([voice.pendingApproval, voice.approvalState]),
    builder: (context, _) {
      final request = voice.pendingApproval.value;
      if (request == null) return const SizedBox.shrink();
      return _card(context, request, voice.approvalState.value);
    },
  );

  Widget _card(BuildContext context, ToolApprovalRequest request, AIToolApprovalState state) {
    final colors = context.streamColorScheme;
    final text = context.streamTextTheme;
    final spacing = context.streamSpacing;
    final theme = ToolApprovalTheme.of(context);
    final defaults = ToolApprovalDefaults(context);
    final translations = AITranslations.of(context);

    String? given(String? value) => switch (value?.trim()) {
      final trimmed? when trimmed.isNotEmpty => trimmed,
      _ => null,
    };
    final approval = request.approval;
    final title = defaults.titleFor(
      approval.title,
      toolName: translations.toolName(request.call.name),
    );
    final lines = [
      if (given(request.reason) case final reason?) _asSentence(reason),
      ?given(approval.message),
    ];
    final messageStyle = text.bodyDefault.inColor(colors.textSecondary).merge(theme.messageStyle);

    final isSending = state is AIToolApprovalSending;
    final canAnswer = !isSending && state is! AIToolApprovalSent;

    Widget button(
      AIToolApprovalDecision decision, {
      required String label,
      required VoidCallback onPressed,
    }) {
      final isAllow = decision == AIToolApprovalDecision.allowed;
      return Expanded(
        child: StreamButton(
          onPressed: canAnswer ? onPressed : null,
          style: isAllow ? StreamButtonStyle.primary : StreamButtonStyle.secondary,
          type: isAllow ? StreamButtonType.solid : StreamButtonType.outline,
          themeStyle: isAllow ? defaults.acceptButtonStyleFor(theme) : null,
          // Shrunk rather than cut: "Don't…" would ask for something else.
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
        ),
      );
    }

    final borderRadius = BorderRadius.all(context.streamRadius.xl);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: theme.backgroundColor ?? colors.backgroundElevation1,
          borderRadius: borderRadius,
        ),
        // Over the card, so that the edge takes no room from what is in it.
        foregroundDecoration: BoxDecoration(
          borderRadius: borderRadius,
          border: Border.all(color: theme.borderColor ?? colors.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: spacing.md,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: spacing.xs,
              children: [
                Icon(
                  context.streamIcons.raiseHandFill,
                  size: 20,
                  applyTextScaling: true,
                  color: theme.accentColor ?? defaults.accentColor,
                ),
                Expanded(
                  child: Text(
                    title,
                    style: text.bodyEmphasis.inColor(colors.textPrimary).merge(theme.titleStyle),
                  ),
                ),
                if (isSending)
                  SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: colors.textSecondary),
                  ),
              ],
            ),
            if (lines.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: spacing.xxs,
                children: [for (final line in lines) Text(line, style: messageStyle)],
              ),
            Row(
              spacing: spacing.xs,
              children: [
                button(
                  AIToolApprovalDecision.declined,
                  label: given(approval.declineTitle) ?? VoiceTranslations.of(context).dontAllow,
                  onPressed: () => unawaited(voice.decideTool(request.id, allowed: false)),
                ),
                button(
                  AIToolApprovalDecision.allowed,
                  label: given(approval.allowTitle) ?? translations.allow,
                  onPressed: () => unawaited(voice.decideTool(request.id, allowed: true)),
                ),
              ],
            ),
            if (state is AIToolApprovalFailed)
              Text(
                translations.approvalNotSent,
                style: text.metadataDefault.inColor(colors.accentError).merge(theme.failureStyle),
              ),
          ],
        ),
      ),
    );
  }

  /// The agent gives its reason in a few words, such as "to check the forecast".
  static String _asSentence(String reason) {
    final sentence = reason[0].toUpperCase() + reason.substring(1);
    return RegExp(r'[\p{L}\p{N}]$', unicode: true).hasMatch(sentence) ? '$sentence.' : sentence;
  }
}
