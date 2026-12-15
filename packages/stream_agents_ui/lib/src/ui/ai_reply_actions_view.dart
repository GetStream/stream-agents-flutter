import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;
import 'ai_translations.dart';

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
  /// Creates the options for [message]'s actions, whose [text] is the message's own by default.
  ReplyActionsOptions({
    required this.message,
    String? text,
    this.isLatestReply = false,
    this.actions,
    this.onShare,
  }) : text = text ?? message.text;

  /// The reply the actions are for.
  final AIMessage message;

  /// The text copying and sharing the reply hand on: the reply's own, unless whoever made the
  /// options named other text, such as the words of a reply whose answer is generated UI.
  final String text;

  /// Whether this is the conversation's latest reply: the last reply of the latest turn. While the
  /// newest question has no reply yet, no reply is. `MessageList` sets it, and
  /// `AssistantMessageItem` leaves it false, since it does not know the conversation.
  final bool isLatestReply;

  /// What the reply offers besides copying and sharing it, or null when it offers nothing more.
  final AIReplyActions? actions;

  /// Shares the reply, or null when the app shares nothing: `MessageList.onShare` for the reply.
  final VoidCallback? onShare;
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
    final translations = AITranslations.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        if (widget.text.trim().isNotEmpty)
          _ActionIcon(
            icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
            tooltip: _copied ? translations.copied : translations.copy,
            color: _copied ? colors.accentSuccess : colors.textTertiary,
            onPressed: _copy,
          ),
        if (widget.onShare case final share?)
          _ActionIcon(
            icon: Icons.share_outlined,
            tooltip: translations.share,
            color: colors.textTertiary,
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
            color: widget.rating == AIMessageRating.positive
                ? colors.accentPrimary
                : colors.textTertiary,
            onPressed: () =>
                rate(widget.rating == AIMessageRating.positive ? null : AIMessageRating.positive),
          ),
          _ActionIcon(
            icon: widget.rating == AIMessageRating.negative
                ? Icons.thumb_down_rounded
                : Icons.thumb_down_outlined,
            tooltip: translations.badResponse,
            color: widget.rating == AIMessageRating.negative
                ? colors.accentPrimary
                : colors.textTertiary,
            onPressed: () =>
                rate(widget.rating == AIMessageRating.negative ? null : AIMessageRating.negative),
          ),
        ],
      ],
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
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 16, color: color),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
    );
  }
}
