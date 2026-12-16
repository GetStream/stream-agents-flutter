import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show
        StreamButton,
        StreamButtonSize,
        StreamButtonStyle,
        StreamButtonThemeStyle,
        StreamButtonType,
        StreamThemeExtension;
import 'ai_translations.dart';

import 'conversation_theme.dart';

/// What a reply offers besides copying and sharing it.
final class AIReplyActions {
  /// Creates the actions of a reply.
  const AIReplyActions({this.rating, this.onRegenerate, this.onRate});

  /// How the person rated the reply, if they did.
  final AIMessageRating? rating;

  /// Asks the reply's question again, which the agent answers after the latest reply.
  final VoidCallback? onRegenerate;

  /// Rates the reply, or takes the rating back with null.
  final ValueChanged<AIMessageRating?>? onRate;
}

/// What a custom row of reply actions is built from.
final class ReplyActionsOptions {
  /// Creates the options for [message]'s actions.
  const ReplyActionsOptions({required this.message, this.isLatestReply = false, this.actions});

  /// The reply the actions are for.
  final AIMessage message;

  /// Whether this is the conversation's latest reply: the last reply of the latest turn. While the
  /// newest question has no reply yet, no reply is. `MessageList` sets it, and
  /// `AssistantMessageItem` leaves it false, since it does not know the conversation.
  final bool isLatestReply;

  /// What the reply offers besides copying and sharing it, or null when it offers nothing more.
  final AIReplyActions? actions;
}

/// Compact action bar rendered beneath a finished assistant reply (copy, optional share, optional
/// regenerate, and thumbs up/down rating).
///
/// Uses Flutter's built-in [Clipboard] for copy and exposes a pluggable [onShare] hook so no
/// native sharing plugin is required.
class AIReplyActionsView extends StatefulWidget {
  /// Creates an [AIReplyActionsView].
  const AIReplyActionsView({
    super.key,
    required this.text,
    this.rating,
    this.onRate,
    this.onShare,
    this.onRegenerate,
  });

  /// Reply text copied to the clipboard when the user taps Copy.
  final String text;

  /// Current rating selected for this reply, or `null` if unrated.
  final AIMessageRating? rating;

  /// Optional callback invoked when the user taps thumbs up or thumbs down.
  final ValueChanged<AIMessageRating?>? onRate;

  /// Optional callback invoked when the user taps Share (hides the share button when `null`).
  final VoidCallback? onShare;

  /// Optional callback invoked when the user taps Regenerate (hides the button when `null`).
  final VoidCallback? onRegenerate;

  @override
  State<AIReplyActionsView> createState() => _AIReplyActionsViewState();
}

class _AIReplyActionsViewState extends State<AIReplyActionsView> {
  var _copied = false;
  Timer? _resetTimer;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final icons = context.streamIcons;
    final spacing = context.streamSpacing;
    final actionColor = ConversationTheme.of(context).messageActionColor;
    final translations = AITranslations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing.xs,
      children: [
        if (widget.text.trim().isNotEmpty)
          _ActionIcon(
            icon: _copied ? icons.checkmark : icons.copy,
            tooltip: _copied ? translations.copied : translations.copy,
            color: _copied ? colors.accentSuccess : actionColor,
            onPressed: _copy,
          ),
        if (widget.onShare case final share?)
          _ActionIcon(
            icon: icons.share,
            tooltip: translations.share,
            color: actionColor,
            onPressed: share,
          ),
        if (widget.onRegenerate case final regenerate?)
          _ActionIcon(
            icon: Icons.refresh_rounded,
            tooltip: translations.regenerate,
            color: colors.textTertiary,
            onPressed: regenerate,
          ),
        if (widget.onRate case final rate?) ...[
          _ActionIcon(
            icon: widget.rating == AIMessageRating.positive
                ? Icons.thumb_up_rounded
                : Icons.thumb_up_outlined,
            tooltip: translations.goodResponse,
            color: widget.rating == AIMessageRating.positive ? colors.accentPrimary : actionColor,
            onPressed: () =>
                rate(widget.rating == AIMessageRating.positive ? null : AIMessageRating.positive),
          ),
          _ActionIcon(
            icon: widget.rating == AIMessageRating.negative
                ? Icons.thumb_down_rounded
                : Icons.thumb_down_outlined,
            tooltip: translations.badResponse,
            color: widget.rating == AIMessageRating.negative ? colors.accentPrimary : actionColor,
            onPressed: () =>
                rate(widget.rating == AIMessageRating.negative ? null : AIMessageRating.negative),
          ),
        ],
      ],
    );

    // A small button is a 32 square around a 20 icon, so the row starts that inset before its
    // leading edge, and the first icon lines up with the reply's text above it.
    const inset = (32 - 20) / 2;
    return Transform.translate(
      offset: Offset(rtl ? inset : -inset, 0),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xxs),
        child: row,
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color? color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Center(
        child: StreamButton.icon(
          icon: Icon(icon),
          tooltip: tooltip,
          style: StreamButtonStyle.secondary,
          type: StreamButtonType.ghost,
          size: StreamButtonSize.small,
          themeStyle: StreamButtonThemeStyle.from(
            foregroundColor: color,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
