// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'conversation_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$ConversationThemeData {
  bool get canMerge => true;

  static ConversationThemeData? lerp(
    ConversationThemeData? a,
    ConversationThemeData? b,
    double t,
  ) {
    if (identical(a, b)) {
      return a;
    }

    if (a == null) {
      return t == 1.0 ? b : null;
    }

    if (b == null) {
      return t == 0.0 ? a : null;
    }

    return ConversationThemeData(
      userMessageBackgroundColor: Color.lerp(
        a.userMessageBackgroundColor,
        b.userMessageBackgroundColor,
        t,
      ),
      userMessageTextStyle: TextStyle.lerp(
        a.userMessageTextStyle,
        b.userMessageTextStyle,
        t,
      ),
      assistantMessageTextStyle: TextStyle.lerp(
        a.assistantMessageTextStyle,
        b.assistantMessageTextStyle,
        t,
      ),
      assistantMessageLinkColor: Color.lerp(
        a.assistantMessageLinkColor,
        b.assistantMessageLinkColor,
        t,
      ),
      assistantMessageTableBorderColor: Color.lerp(
        a.assistantMessageTableBorderColor,
        b.assistantMessageTableBorderColor,
        t,
      ),
    );
  }

  ConversationThemeData copyWith({
    Color? userMessageBackgroundColor,
    TextStyle? userMessageTextStyle,
    TextStyle? assistantMessageTextStyle,
    Color? assistantMessageLinkColor,
    Color? assistantMessageTableBorderColor,
  }) {
    final _this = (this as ConversationThemeData);

    return ConversationThemeData(
      userMessageBackgroundColor:
          userMessageBackgroundColor ?? _this.userMessageBackgroundColor,
      userMessageTextStyle: userMessageTextStyle ?? _this.userMessageTextStyle,
      assistantMessageTextStyle:
          assistantMessageTextStyle ?? _this.assistantMessageTextStyle,
      assistantMessageLinkColor:
          assistantMessageLinkColor ?? _this.assistantMessageLinkColor,
      assistantMessageTableBorderColor:
          assistantMessageTableBorderColor ??
          _this.assistantMessageTableBorderColor,
    );
  }

  ConversationThemeData merge(ConversationThemeData? other) {
    final _this = (this as ConversationThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      userMessageBackgroundColor: other.userMessageBackgroundColor,
      userMessageTextStyle:
          _this.userMessageTextStyle?.merge(other.userMessageTextStyle) ??
          other.userMessageTextStyle,
      assistantMessageTextStyle:
          _this.assistantMessageTextStyle?.merge(
            other.assistantMessageTextStyle,
          ) ??
          other.assistantMessageTextStyle,
      assistantMessageLinkColor: other.assistantMessageLinkColor,
      assistantMessageTableBorderColor: other.assistantMessageTableBorderColor,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other.runtimeType != runtimeType) {
      return false;
    }

    final _this = (this as ConversationThemeData);
    final _other = (other as ConversationThemeData);

    return _other.userMessageBackgroundColor ==
            _this.userMessageBackgroundColor &&
        _other.userMessageTextStyle == _this.userMessageTextStyle &&
        _other.assistantMessageTextStyle == _this.assistantMessageTextStyle &&
        _other.assistantMessageLinkColor == _this.assistantMessageLinkColor &&
        _other.assistantMessageTableBorderColor ==
            _this.assistantMessageTableBorderColor;
  }

  @override
  int get hashCode {
    final _this = (this as ConversationThemeData);

    return Object.hash(
      runtimeType,
      _this.userMessageBackgroundColor,
      _this.userMessageTextStyle,
      _this.assistantMessageTextStyle,
      _this.assistantMessageLinkColor,
      _this.assistantMessageTableBorderColor,
    );
  }
}
