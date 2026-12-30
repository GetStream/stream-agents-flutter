import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'attach_menu_theme.g.theme.dart';

/// Overrides the theme of the menu [MessageComposer]'s `+` button opens, for the widgets below
/// it.
///
/// What it sets is laid over [AITheme.attachMenuTheme].
///
/// An [AttachMenuTheme] below another one replaces it rather than adding to it.
class AttachMenuTheme extends InheritedTheme {
  /// Creates an [AttachMenuTheme].
  const AttachMenuTheme({super.key, required this.data, required super.child});

  /// The attach menu theme for the widgets below.
  final AttachMenuThemeData data;

  /// Returns [AITheme.attachMenuTheme] with the nearest [AttachMenuTheme]'s fields
  /// laid over it.
  static AttachMenuThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<AttachMenuTheme>();
    return AITheme.of(context).attachMenuTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => AttachMenuTheme(data: data, child: child);

  @override
  bool updateShouldNotify(AttachMenuTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of the menu [MessageComposer]'s `+` button opens, with Camera, Photos
/// and the chat options, set through [AITheme.attachMenuTheme] or an [AttachMenuTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`. The fields of an item resolve by its state:
/// [WidgetState.disabled] while it can't be picked, such as Photos with the composer full, and
/// [WidgetState.pressed], [WidgetState.hovered] and [WidgetState.focused].
@themeGen
@immutable
class AttachMenuThemeData with _$AttachMenuThemeData {
  /// Creates an [AttachMenuThemeData].
  const AttachMenuThemeData({
    this.backgroundColor,
    this.borderColor,
    this.elevation,
    this.shadowColor,
    this.iconColor,
    this.checkmarkColor,
    this.optionTitleStyle,
    this.optionDescriptionStyle,
    this.optionOverlayColor,
  });

  /// Fill of the menu. Defaults to `backgroundElevation2`.
  final Color? backgroundColor;

  /// Edge of the menu and the line between its sections. Defaults to `borderDefault`.
  final Color? borderColor;

  /// How far the menu is raised over the conversation. Defaults to `StreamElevation.level3`.
  final double? elevation;

  /// The color of the shadow the menu casts at [elevation]. Defaults to
  /// `StreamColorScheme.shadowColor`.
  final Color? shadowColor;

  /// Icons of the menu's items. Defaults to `textSecondary`, at 40% opacity while disabled.
  final WidgetStateProperty<Color?>? iconColor;

  /// Check on the chosen chat option. Defaults to `accentPrimary`.
  final Color? checkmarkColor;

  /// Title of an item. Laid over `headingSm` in `textPrimary`, at 40% opacity while disabled.
  final WidgetStateProperty<TextStyle?>? optionTitleStyle;

  /// Description under a chat option's title. Laid over `metadataDefault` in `textSecondary`, at
  /// 40% opacity while disabled.
  final WidgetStateProperty<TextStyle?>? optionDescriptionStyle;

  /// Highlight of an item while it is pressed, hovered or focused. Defaults to the ink of the
  /// ambient Material theme.
  final WidgetStateProperty<Color?>? optionOverlayColor;

  /// Linearly interpolates between two attach menu themes.
  static AttachMenuThemeData? lerp(AttachMenuThemeData? a, AttachMenuThemeData? b, double t) =>
      _$AttachMenuThemeData.lerp(a, b, t);
}
