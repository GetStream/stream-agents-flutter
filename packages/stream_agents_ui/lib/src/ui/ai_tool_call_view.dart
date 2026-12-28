import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'ai_translations.dart';
import 'tool_call_theme.dart';

/// Compact inline row displaying a single [AIToolCallPart] step inside an assistant message.
class AIToolCallView extends StatelessWidget {
  /// Creates an [AIToolCallView] for [call].
  const AIToolCallView({super.key, required this.call, this.onRetryAuthorization})
    : _canAnswer = true;

  /// Creates the [AIToolCallView] of a [call] that waits for an answer this person can't give, such
  /// as somebody else's.
  @internal
  const AIToolCallView.unanswerable({super.key, required this.call})
    : onRetryAuthorization = null,
      _canAnswer = false;

  /// The tool call step to display.
  final AIToolCallPart call;

  /// Optional callback invoked when the user taps "Try again" on an expired or failed connector
  /// sign-in.
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  final bool _canAnswer;

  @override
  Widget build(BuildContext context) {
    final spacing = context.streamSpacing;
    final durationText = !call.isDeclined && call.duration != null
        ? AITranslations.of(context).toolCallDuration(call.duration!, running: false)
        : null;

    return DecoratedBox(
      decoration: ToolCallDefaults(context).containerDecoration,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
        child: ToolCallRowContent(
          call: call,
          expandTitle: false,
          iconSize: 15,
          spacing: spacing.xs,
          canAnswer: _canAnswer,
          durationWidget: durationText == null
              ? null
              : Text(durationText, style: ToolCallDefaults.durationStyleOf(context)),
          onRetryAuthorization: onRetryAuthorization,
        ),
      ),
    );
  }
}

/// Shared row content used by both [AIToolCallView] and `ToolCallsPanel`.
@internal
class ToolCallRowContent extends StatelessWidget {
  /// Creates a [ToolCallRowContent].
  const ToolCallRowContent({
    super.key,
    required this.call,
    required this.expandTitle,
    this.iconSize = 16,
    this.spacing = 10,
    this.durationWidget,
    this.clock = DateTime.now,
    this.askedAloudText,
    this.canAnswer = true,
    this.onRetryAuthorization,
  });

  /// The tool call to render.
  final AIToolCallPart call;

  /// Whether the title column expands to fill available horizontal space.
  final bool expandTitle;

  /// Size of the leading status indicator icon.
  final double iconSize;

  /// Horizontal spacing between elements in the row.
  final double spacing;

  /// Optional trailing duration widget, left out while the call waits for the person: it shows no
  /// time counting up, as if the agent worked.
  final Widget? durationWidget;

  /// The current time, for how long a call still waits for the person.
  final DateTime Function() clock;

  /// What a call says that the agent asked about aloud, for the rows of a voice call, or null for
  /// the chat's.
  final String? askedAloudText;

  /// Whether this person can answer a call that waits. When not, the row doesn't ask them to.
  final bool canAnswer;

  /// Optional retry callback for failed or expired connector sign-ins.
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  /// What a call that waits for the person says under its [title], over its own [detail].
  String _waitingText(AITranslations translations, {required String title, String? detail}) {
    final own = detail == title ? null : detail;
    if (call.status == AIToolCallStatus.awaitingAuthorization) {
      return own ?? translations.toolAwaitingSignIn;
    }
    final askedAloudText = this.askedAloudText;
    if (askedAloudText == null) return translations.toolWaitingForYou;
    return call.isAskedAloud ? askedAloudText : own ?? translations.toolAwaitingApproval;
  }

  @override
  Widget build(BuildContext context) {
    final theme = ToolCallTheme.of(context);
    final defaults = ToolCallDefaults(context);
    final icons = context.streamIcons;
    final accent = theme.accentColor ?? defaults.accentColor;
    final success = theme.successColor ?? defaults.successColor;
    final failure = theme.failureColor ?? defaults.failureColor;
    final titleStyle = defaults.titleStyle.merge(theme.titleStyle);
    final detailStyle = defaults.detailStyle.merge(theme.detailStyle);
    final detailColor = detailStyle.color ?? defaults.detailStyle.color!;

    final translations = AITranslations.of(context);
    // What the call is: the agent's title, or the tool's name in the app's language.
    final what = call.displayTitleText ?? _toolName(translations, call);
    // While it runs, titled by what it is doing, with what it is under it.
    final progress = call.isRunning && !call.isDeclined ? call.progressText : null;
    final title = progress ?? what;
    final summary = call.isDeclined
        ? translations.cancelled
        : call.summaryText ?? (progress != null && progress != what ? what : null);

    final isWaiting = call.requiresUserAction && !call.isDeclined;
    final asksPerson = isWaiting && canAnswer;

    final Widget indicator;
    // Null when the text under the title says it.
    final String? status;
    if (call.isDeclined || call.status == AIToolCallStatus.cancelled) {
      status = translations.cancelled;
      indicator = Icon(icons.noSign, size: iconSize, color: detailColor);
    } else if (call.status == AIToolCallStatus.completed) {
      status = translations.toolCompleted;
      indicator = Icon(icons.checkmark, size: iconSize, color: success);
    } else if (call.status == AIToolCallStatus.failed) {
      status = translations.toolFailed;
      indicator = Icon(icons.exclamationCircle, size: iconSize, color: failure);
    } else if (isWaiting) {
      status = asksPerson
          ? null
          : call.status == AIToolCallStatus.awaitingApproval
          ? translations.toolAwaitingApproval
          : translations.toolAwaitingSignIn;
      indicator = Icon(icons.clock, size: iconSize, color: accent);
    } else {
      status = translations.toolRunning;
      indicator = SizedBox.square(
        dimension: iconSize - 2,
        child: CircularProgressIndicator(strokeWidth: 2, color: accent),
      );
    }

    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: expandTitle ? 2 : 1,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
        if (asksPerson)
          _WaitingLine(
            text: _waitingText(translations, title: title, detail: summary),
            secondsLeft: () => askedAloudText == null ? call.secondsLeftAt(clock()) : null,
            style: detailStyle,
          )
        else if (summary != null)
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: !call.isDeclined && call.status == AIToolCallStatus.failed
                ? detailStyle.copyWith(color: failure)
                : detailStyle,
          ),
      ],
    );

    final canRetry = call.canRetryAuthorization() && onRetryAuthorization != null;

    return Row(
      mainAxisSize: expandTitle ? MainAxisSize.max : MainAxisSize.min,
      spacing: spacing,
      children: [
        SizedBox.square(
          dimension: iconSize + 2,
          child: Center(
            child: Semantics(
              label: status,
              child: ExcludeSemantics(child: indicator),
            ),
          ),
        ),
        if (expandTitle) Expanded(child: textColumn) else Flexible(child: textColumn),
        if (canRetry)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: accent,
              textStyle: context.streamTextTheme.metadataEmphasis,
            ),
            onPressed: () => onRetryAuthorization!(call),
            child: Text(AITranslations.of(context).tryAgain),
          ),
        if (!isWaiting) ?durationWidget,
      ],
    );
  }
}

/// What a tool call waits for the person to do, and the seconds left for it, counting down.
class _WaitingLine extends StatefulWidget {
  const _WaitingLine({required this.text, required this.secondsLeft, required this.style});

  final String text;
  final int? Function() secondsLeft;
  final TextStyle style;

  @override
  State<_WaitingLine> createState() => _WaitingLineState();
}

class _WaitingLineState extends State<_WaitingLine> {
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(_WaitingLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (TickerMode.valuesOf(context).enabled && widget.secondsLeft() != null) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        setState(_syncTicker);
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.secondsLeft();
    return Text(
      seconds == null
          ? widget.text
          : AITranslations.of(context).toolSecondsLeft(widget.text, seconds),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: widget.style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// [call]'s tool in the app's language, or [AITranslations.toolCall] when that is blank.
String _toolName(AITranslations translations, AIToolCallPart call) {
  final name = translations.toolName(call.name).trim();
  return name.isEmpty ? translations.toolCall : name;
}

/// Defaults of the agent's tool calls, shared by [AIToolCallView] and `ToolCallsPanel`.
@internal
class ToolCallDefaults extends ToolCallThemeData {
  ToolCallDefaults(this._context)
    : _colors = _context.streamColorScheme,
      _textTheme = _context.streamTextTheme;

  final BuildContext _context;
  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;

  /// The duration of a call, as a monospaced, tabular detail.
  static TextStyle durationStyleOf(BuildContext context) => ToolCallDefaults(context).detailStyle
      .merge(ToolCallTheme.of(context).detailStyle)
      .copyWith(fontFamily: 'monospace', fontFeatures: const [FontFeature.tabularFigures()]);

  /// The raised surface the calls sit on.
  BoxDecoration get containerDecoration => BoxDecoration(
    color: _colors.backgroundElevation1,
    borderRadius: BorderRadius.all(_context.streamRadius.lg),
    border: Border.all(color: _colors.borderSubtle),
    boxShadow: _context.streamBoxShadow.elevation1,
  );

  @override
  TextStyle get titleStyle => _textTheme.captionDefault.copyWith(color: _colors.textPrimary);

  @override
  TextStyle get detailStyle => _textTheme.metadataDefault.copyWith(color: _colors.textSecondary);

  @override
  Color get accentColor => _colors.accentPrimary;

  @override
  Color get successColor => _colors.accentSuccess;

  @override
  Color get failureColor => _colors.accentError;
}
