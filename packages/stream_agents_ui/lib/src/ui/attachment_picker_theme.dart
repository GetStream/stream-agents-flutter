import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'attachment_picker_theme.g.theme.dart';

/// Overrides the theme of the menu [MessageComposer]'s `+` button opens, for the widgets below
/// it.
///
/// What it sets is laid over [AITheme.attachmentPickerTheme].
///
/// An [AttachmentPickerTheme] below another one replaces it rather than adding to it. To keep
/// what the outer one set, build `data` from `AttachmentPickerTheme.of(context).merge(...)`.
class AttachmentPickerTheme extends InheritedTheme {
  /// Creates an [AttachmentPickerTheme].
  const AttachmentPickerTheme({super.key, required this.data, required super.child});

  /// The attachment picker theme for the widgets below.
  final AttachmentPickerThemeData data;

  /// Returns [AITheme.attachmentPickerTheme] with the nearest [AttachmentPickerTheme]'s fields
  /// laid over it.
  static AttachmentPickerThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<AttachmentPickerTheme>();
    return AITheme.of(context).attachmentPickerTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) =>
      AttachmentPickerTheme(data: data, child: child);

  @override
  bool updateShouldNotify(AttachmentPickerTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of the menu [MessageComposer]'s `+` button opens, with Camera, Photos
/// and the chat options, set through [AITheme.attachmentPickerTheme] or an
/// [AttachmentPickerTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class AttachmentPickerThemeData with _$AttachmentPickerThemeData {
  /// Creates an [AttachmentPickerThemeData].
  const AttachmentPickerThemeData({
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
    this.optionTitleStyle,
    this.optionDescriptionStyle,
  });

  /// Fill of the menu. Defaults to `backgroundElevation2`.
  final Color? backgroundColor;

  /// Edge of the menu and the line between its sections. Defaults to `borderDefault`.
  final Color? borderColor;

  /// Icons of the menu's items. Defaults to `textSecondary`.
  final Color? iconColor;

  /// Title of an item. Laid over `headingSm` in `textPrimary`.
  final TextStyle? optionTitleStyle;

  /// Description under a chat option's title. Laid over `metadataDefault` in `textSecondary`.
  final TextStyle? optionDescriptionStyle;

  /// Linearly interpolates between two attachment picker themes.
  static AttachmentPickerThemeData? lerp(
    AttachmentPickerThemeData? a,
    AttachmentPickerThemeData? b,
    double t,
  ) => _$AttachmentPickerThemeData.lerp(a, b, t);
}
