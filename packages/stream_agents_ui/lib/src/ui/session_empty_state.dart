// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

/// The empty state [MessageList] and `AgentSessionView` show before the first message, when the
/// app gives none of its own.
///
/// "How can I help?" over "Ask anything to start the conversation", as in the Agent SDK design
/// and on iOS (`DefaultSessionEmptyState`). Replace it with `MessageList.emptyContent` or
/// `AgentSessionView.emptyBuilder`.
class DefaultSessionEmptyState extends StatelessWidget {
  /// Creates a [DefaultSessionEmptyState].
  const DefaultSessionEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final textTheme = context.streamTextTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            'How can I help?',
            textAlign: TextAlign.center,
            style: textTheme.headingMd.copyWith(color: colors.textPrimary),
          ),
          Text(
            'Ask anything to start the conversation',
            textAlign: TextAlign.center,
            style: textTheme.bodyDefault.copyWith(color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}
