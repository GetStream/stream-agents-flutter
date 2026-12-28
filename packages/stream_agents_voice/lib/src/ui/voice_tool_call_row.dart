// Sibling Flutter package bridging internal UI helpers in stream_agents_ui.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'voice_translations.dart';

/// The row of one [call] in [VoiceToolCalls].
class VoiceToolCallRow extends StatelessWidget {
  /// Creates a [VoiceToolCallRow] for [call].
  const VoiceToolCallRow({super.key, required this.call});

  /// The tool call to show.
  final AIToolCallPart call;

  @override
  Widget build(BuildContext context) {
    final theme = ToolCallTheme.of(context);
    final defaults = ToolCallDefaults(context);
    final translations = AITranslations.of(context);
    final detailStyle = defaults.detailStyle.merge(theme.detailStyle);
    final failure = theme.failureColor ?? defaults.failureColor;

    final status = call.isDeclined ? AIToolCallStatus.cancelled : call.status;
    final toolName = translations.toolName(call.name).trim();
    final what = call.displayTitleText ?? (toolName.isEmpty ? translations.toolCall : toolName);
    // While it runs, titled by what it is doing, with what it is under it.
    final title = (call.isRunning && !call.isDeclined ? call.progressText : null) ?? what;
    final own = call.summaryText ?? what;
    final detail = own == title ? null : own;

    final text = switch (status) {
      AIToolCallStatus.awaitingApproval =>
        call.isAskedAloud
            ? VoiceTranslations.of(context).sayYesOrNo
            : translations.toolAwaitingApproval,
      AIToolCallStatus.awaitingAuthorization => detail ?? translations.toolAwaitingSignIn,
      AIToolCallStatus.cancelled when call.isDeclined => translations.cancelled,
      _ => detail,
    };

    return Row(
      spacing: 10,
      children: [
        _indicator(context, status, theme, defaults),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: defaults.titleStyle.merge(theme.titleStyle),
              ),
              if (text != null)
                Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: status == AIToolCallStatus.failed
                      ? detailStyle.copyWith(color: failure)
                      : detailStyle,
                ),
            ],
          ),
        ),
        // A call that waits for the person shows no time counting up, as if the agent worked.
        if (!status.requiresUserAction &&
            !call.isDeclined &&
            (call.isRunning || call.duration != null))
          _Elapsed(call: call),
      ],
    );
  }

  Widget _indicator(
    BuildContext context,
    AIToolCallStatus status,
    ToolCallThemeData theme,
    ToolCallDefaults defaults,
  ) {
    final translations = AITranslations.of(context);
    final icons = context.streamIcons;
    final accent = theme.accentColor ?? defaults.accentColor;

    // The text under the title says what a call waits for.
    final (icon, color, label) = switch (status) {
      AIToolCallStatus.completed => (
        icons.checkmark,
        theme.successColor ?? defaults.successColor,
        translations.toolCompleted,
      ),
      AIToolCallStatus.failed => (
        icons.exclamationCircle,
        theme.failureColor ?? defaults.failureColor,
        translations.toolFailed,
      ),
      AIToolCallStatus.cancelled => (
        icons.noSign,
        theme.detailStyle?.color ?? defaults.detailStyle.color!,
        translations.cancelled,
      ),
      AIToolCallStatus(requiresUserAction: true) => (icons.clock, accent, null),
      _ => (null, accent, translations.toolRunning),
    };

    return SizedBox.square(
      dimension: 18,
      child: Center(
        child: Semantics(
          label: label,
          child: ExcludeSemantics(
            child: icon == null
                ? SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: color),
                  )
                : Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}

/// How long [call] has run, ticking alone while it does.
class _Elapsed extends StatefulWidget {
  const _Elapsed({required this.call});

  final AIToolCallPart call;

  @override
  State<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<_Elapsed> {
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(_Elapsed oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    final isTicking =
        TickerMode.valuesOf(context).enabled &&
        widget.call.isRunning &&
        widget.call.startedAt != null;
    if (!isTicking) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(milliseconds: 100), (_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) => Text(
    AITranslations.of(
      context,
    ).toolCallDuration(widget.call.elapsedAt(DateTime.now()), running: widget.call.isRunning),
    style: ToolCallDefaults.durationStyleOf(context),
  );
}
