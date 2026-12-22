// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_translations.dart';

/// The empty state `MessageList` and `AgentSessionView` show before the first message, when the
/// app gives none of its own.
///
/// [AITranslations.emptyTitle] over [AITranslations.emptyMessage], as in the Agent SDK design.
/// Replace it with `MessageList.emptyContent` or `AgentSessionView.emptyBuilder`.
class DefaultSessionEmptyState extends StatelessWidget {
  /// Creates a [DefaultSessionEmptyState].
  const DefaultSessionEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final textTheme = context.streamTextTheme;
    final translations = AITranslations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            translations.emptyTitle,
            textAlign: TextAlign.center,
            style: textTheme.headingMd.copyWith(color: colors.textPrimary),
          ),
          Text(
            translations.emptyMessage,
            textAlign: TextAlign.center,
            style: textTheme.bodyDefault.copyWith(color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}
