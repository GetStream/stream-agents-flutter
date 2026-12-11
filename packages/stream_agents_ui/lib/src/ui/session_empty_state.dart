// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'ai_theme.dart';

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
    final aiTheme = AITheme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          // The design's heading/md and body/default.
          Text(
            'How can I help?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: aiTheme.textPrimaryColor,
              fontSize: 20,
              height: 24 / 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Ask anything to start the conversation',
            textAlign: TextAlign.center,
            style: TextStyle(color: aiTheme.textTertiaryColor, fontSize: 17, height: 20 / 17),
          ),
        ],
      ),
    );
  }
}
