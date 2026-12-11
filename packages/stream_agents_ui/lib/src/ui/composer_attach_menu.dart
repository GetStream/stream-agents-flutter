// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'attachment_picker_theme.dart';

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
/// [sections] are listed top to bottom as they show. It fades and grows in from its bottom start
/// corner, where the button is.
@internal
class ComposerAttachMenu extends StatefulWidget {
  const ComposerAttachMenu({super.key, required this.sections});

  final List<List<ComposerAttachMenuItem>> sections;

  // The design's menu is 204 wide; with chat options, which carry a description, it is 250.
  static const _width = 204.0;
  static const _widthWithDescriptions = 250.0;

  @override
  State<ComposerAttachMenu> createState() => _ComposerAttachMenuState();
}

class _ComposerAttachMenuState extends State<ComposerAttachMenu>
    with SingleTickerProviderStateMixin {
  late final _appear = AnimationController(vsync: this, duration: const Duration(milliseconds: 150))
    ..forward();
  late final _curve = CurvedAnimation(parent: _appear, curve: Curves.easeOutCubic);

  @override
  void dispose() {
    _curve.dispose();
    _appear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = AttachmentPickerTheme.of(context);
    final defaults = _AttachmentPickerDefaults(context);
    final border = theme.borderColor ?? defaults.borderColor;
    final radius = BorderRadius.all(context.streamRadius.xxxl);
    final sections = [
      for (final section in widget.sections)
        if (section.isNotEmpty) section,
    ];
    final hasDescriptions = sections.any((s) => s.any((item) => item.description != null));

    return FadeTransition(
      opacity: _curve,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(_curve),
        alignment: AlignmentDirectional.bottomStart.resolve(Directionality.of(context)),
        child: Container(
          width: hasDescriptions
              ? ComposerAttachMenu._widthWithDescriptions
              : ComposerAttachMenu._width,
          padding: EdgeInsets.symmetric(vertical: context.streamSpacing.xxs),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.backgroundColor ?? defaults.backgroundColor,
            borderRadius: radius,
            border: Border.all(color: border),
            boxShadow: context.streamBoxShadow.elevation3,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, section) in sections.indexed) ...[
                  if (index > 0) Divider(height: 8, thickness: 1, color: border),
                  for (final item in section)
                    _MenuItemTile(
                      item: item,
                      iconColor: theme.iconColor ?? defaults.iconColor,
                      titleStyle: defaults.optionTitleStyle.merge(theme.optionTitleStyle),
                      descriptionStyle: defaults.optionDescriptionStyle.merge(
                        theme.optionDescriptionStyle,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItemTile extends StatelessWidget {
  const _MenuItemTile({
    required this.item,
    required this.iconColor,
    required this.titleStyle,
    required this.descriptionStyle,
  });

  final ComposerAttachMenuItem item;
  final Color iconColor;
  final TextStyle titleStyle;
  final TextStyle descriptionStyle;

  @override
  Widget build(BuildContext context) {
    final spacing = context.streamSpacing;
    final description = item.description;
    final rowRadius = BorderRadius.all(context.streamRadius.lg);

    final tile = Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing.xxs),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: rowRadius,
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
                    color: context.streamColorScheme.accentPrimary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: item.selected,
      child: item.onTap == null ? Opacity(opacity: 0.4, child: tile) : tile,
    );
  }
}

class _AttachmentPickerDefaults extends AttachmentPickerThemeData {
  _AttachmentPickerDefaults(BuildContext context)
    : _colors = context.streamColorScheme,
      _textTheme = context.streamTextTheme;

  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;

  @override
  Color get backgroundColor => _colors.backgroundElevation2;

  @override
  Color get borderColor => _colors.borderDefault;

  @override
  Color get iconColor => _colors.textSecondary;

  @override
  TextStyle get optionTitleStyle => _textTheme.headingSm.copyWith(color: _colors.textPrimary);

  @override
  TextStyle get optionDescriptionStyle =>
      _textTheme.metadataDefault.copyWith(color: _colors.textSecondary);
}
