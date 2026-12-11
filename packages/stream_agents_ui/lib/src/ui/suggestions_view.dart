// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'suggestions_theme.dart';

/// Horizontal scrollable strip of quick-reply suggestion chips.
class SuggestionsView extends StatelessWidget {
  /// Creates an [SuggestionsView].
  const SuggestionsView({
    super.key,
    required this.suggestions,
    required this.onSuggestionSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  /// Suggestion prompts shown as tappable chips.
  final List<String> suggestions;

  /// Invoked with the selected suggestion string.
  final ValueChanged<String> onSuggestionSelected;

  /// Outer padding around the scrollable chip strip.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    final theme = SuggestionsTheme.of(context);
    final colors = context.streamColorScheme;
    final spacing = context.streamSpacing;
    final background = theme.backgroundColor ?? colors.backgroundSurface;
    final style = context.streamTextTheme.captionDefault
        .copyWith(color: colors.textPrimary)
        .merge(theme.textStyle);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(context.streamRadius.xl));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.xs,
        children: [
          for (final suggestion in suggestions)
            Material(
              color: background,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSuggestionSelected(suggestion),
                child: Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxTextWidth),
                    child: Text(
                      suggestion,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // The widest a suggestion's text grows before it wraps, as on iOS.
  static const _maxTextWidth = 160.0;
}
