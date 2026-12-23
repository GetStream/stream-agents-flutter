// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamElevation, StreamTextTheme, StreamThemeExtension;

import 'attach_menu_theme.dart';

/// One item of the composer's attach menu.
@internal
class ComposerAttachMenuItem {
  const ComposerAttachMenuItem({
    required this.icon,
    required this.title,
    this.description,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String title;

  /// A second line under [title], as a chat option has.
  final String? description;

  /// Whether the item is on, as a chosen chat option is: it then shows a check.
  final bool selected;

  /// What tapping the item does, or `null` to show it disabled.
  final VoidCallback? onTap;
}

/// The menu the composer's `+` button opens: a card of items, its sections apart by a hairline.
///
/// [sections] are listed top to bottom as they show. As [animation] runs forward, the menu fades
/// and grows in from the corner nearest the button: its bottom start corner, or its top start
/// corner when it [opensDown]. In reverse it shrinks back into that corner. Taller than
/// [maxHeight], it scrolls.
@internal
class ComposerAttachMenu extends StatelessWidget {
  const ComposerAttachMenu({
    super.key,
    required this.sections,
    required this.animation,
    this.opensDown = false,
    this.maxHeight = double.infinity,
  });

  final List<List<ComposerAttachMenuItem>> sections;

  /// How far the menu is shown, from 0 gone to 1 in full.
  final Animation<double> animation;
  final bool opensDown;
  final double maxHeight;

  // The design's menu is 204 wide; with chat options, which carry a description, it is 250.
  static const _width = 204.0;
  static const _widthWithDescriptions = 250.0;

  static const _closedScale = 0.92;
  static const _closedShift = 8.0;

  @override
  Widget build(BuildContext context) {
    final theme = AttachMenuTheme.of(context);
    final defaults = _AttachMenuDefaults(context);
    final border = theme.borderColor ?? defaults.borderColor;
    final radius = BorderRadius.all(context.streamRadius.xxxl);
    final sections = [
      for (final section in this.sections)
        if (section.isNotEmpty) section,
    ];
    final hasDescriptions = sections.any((s) => s.any((item) => item.description != null));

    final menu = Material(
      color: theme.backgroundColor ?? defaults.backgroundColor,
      borderRadius: radius,
      elevation: theme.elevation ?? defaults.elevation,
      shadowColor: theme.shadowColor ?? defaults.shadowColor,
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: hasDescriptions ? _widthWithDescriptions : _width,
        constraints: BoxConstraints(maxHeight: maxHeight),
        padding: EdgeInsets.symmetric(vertical: context.streamSpacing.xxs),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: border),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, section) in sections.indexed) ...[
                if (index > 0) Divider(height: 8, thickness: 1, color: border),
                for (final item in section)
                  _MenuItemTile(item: item, theme: theme, defaults: defaults),
              ],
            ],
          ),
        ),
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: menu);
    }
    final shift = opensDown ? -_closedShift : _closedShift;
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, shift * (1 - animation.value)), child: child),
        child: ScaleTransition(
          scale: Tween<double>(begin: _closedScale, end: 1).animate(animation),
          alignment: (opensDown ? AlignmentDirectional.topStart : AlignmentDirectional.bottomStart)
              .resolve(Directionality.of(context)),
          child: menu,
        ),
      ),
    );
  }
}

class _MenuItemTile extends StatelessWidget {
  const _MenuItemTile({required this.item, required this.theme, required this.defaults});

  final ComposerAttachMenuItem item;
  final AttachMenuThemeData theme;
  final _AttachMenuDefaults defaults;

  @override
  Widget build(BuildContext context) {
    final spacing = context.streamSpacing;
    final description = item.description;
    final rowRadius = BorderRadius.all(context.streamRadius.lg);
    final states = {if (item.onTap == null) WidgetState.disabled};

    final iconColor = theme.iconColor?.resolve(states) ?? defaults.iconColor.resolve(states);
    final titleStyle = defaults.optionTitleStyle
        .resolve(states)
        .merge(theme.optionTitleStyle?.resolve(states));
    final descriptionStyle = defaults.optionDescriptionStyle
        .resolve(states)
        .merge(theme.optionDescriptionStyle?.resolve(states));

    return Semantics(
      button: true,
      selected: item.selected,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.xxs),
        child: InkWell(
          onTap: item.onTap,
          borderRadius: rowRadius,
          overlayColor: theme.optionOverlayColor,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: description == null ? 0 : 10,
              ),
              child: Row(
                spacing: spacing.xs,
                children: [
                  Icon(item.icon, size: 20, color: iconColor),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle,
                        ),
                        if (description != null)
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: descriptionStyle,
                          ),
                      ],
                    ),
                  ),
                  if (item.selected)
                    Icon(
                      context.streamIcons.checkmark,
                      size: 20,
                      color: theme.checkmarkColor ?? defaults.checkmarkColor,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// A disabled item shows at this opacity, as the design's disabled controls do.
const _disabledOpacity = 0.4;

class _AttachMenuDefaults extends AttachMenuThemeData {
  _AttachMenuDefaults(BuildContext context)
    : _colors = context.streamColorScheme,
      _elevation = context.streamElevation,
      _textTheme = context.streamTextTheme;

  final StreamColorScheme _colors;
  final StreamElevation _elevation;
  final StreamTextTheme _textTheme;

  static Color _faded(Color color, Set<WidgetState> states) => states.contains(WidgetState.disabled)
      ? color.withValues(alpha: color.a * _disabledOpacity)
      : color;

  @override
  Color get backgroundColor => _colors.backgroundElevation2;

  @override
  Color get borderColor => _colors.borderDefault;

  @override
  double get elevation => _elevation.level3;

  @override
  Color get shadowColor => _colors.shadowColor;

  @override
  WidgetStateProperty<Color> get iconColor =>
      WidgetStateProperty.resolveWith((states) => _faded(_colors.textSecondary, states));

  @override
  Color get checkmarkColor => _colors.accentPrimary;

  @override
  WidgetStateProperty<TextStyle> get optionTitleStyle => WidgetStateProperty.resolveWith(
    (states) => _textTheme.headingSm.copyWith(color: _faded(_colors.textPrimary, states)),
  );

  @override
  WidgetStateProperty<TextStyle> get optionDescriptionStyle => WidgetStateProperty.resolveWith(
    (states) => _textTheme.metadataDefault.copyWith(color: _faded(_colors.textSecondary, states)),
  );
}
