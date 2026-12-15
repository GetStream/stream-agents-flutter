import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'ai_translations.dart';
import 'code_block_theme.dart';
import 'token_text_selection.dart';

/// Builds a syntax-highlighted [TextSpan] for a fenced code block.
///
/// Return `null` for unsupported languages to fall back to plain monospace text.
typedef CodeHighlighter = TextSpan? Function(CodeHighlightRequest request);

/// Input passed to a [CodeHighlighter].
@immutable
final class CodeHighlightRequest {
  /// Creates a [CodeHighlightRequest].
  const CodeHighlightRequest({
    required this.code,
    required this.language,
    required this.baseStyle,
    required this.brightness,
  });

  /// Raw source text without surrounding markdown fences.
  final String code;

  /// Language tag from the opening fence, verbatim (e.g. `'dart'`, `'python'`).
  final String language;

  /// Resolved monospace base style of the code block.
  final TextStyle baseStyle;

  /// Brightness of the code block's background, so the highlighter picks colors that read on it.
  final Brightness brightness;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CodeHighlightRequest &&
          other.code == code &&
          other.language == language &&
          other.baseStyle == baseStyle &&
          other.brightness == brightness;

  @override
  int get hashCode => Object.hash(code, language, baseStyle, brightness);
}

const _kMaxHighlightChars = 20000;
const _kHighlightGrowthThreshold = 64;
const _kHighlightSettleDelay = Duration(milliseconds: 120);

/// Renders a fenced code block with a language label, copy-to-clipboard button, horizontal scroll,
/// and optional throttled syntax highlighting via [highlighter].
class CodeBlockView extends StatefulWidget {
  /// Creates a [CodeBlockView].
  const CodeBlockView({
    super.key,
    required this.code,
    this.language,
    this.highlighter,
    this.backgroundColor,
    this.headerBackgroundColor,
    this.codeTextStyle,
  });

  /// Raw code text without surrounding fences.
  final String code;

  /// Optional language identifier shown in the header and passed to [highlighter].
  final String? language;

  /// Optional syntax highlighter callback.
  final CodeHighlighter? highlighter;

  /// Optional code block background override.
  final Color? backgroundColor;

  /// Optional header bar background override.
  final Color? headerBackgroundColor;

  /// Text style of the code, laid over [CodeBlockThemeData.textStyle] and the default.
  final TextStyle? codeTextStyle;

  @override
  State<CodeBlockView> createState() => _CodeBlockViewState();
}

class _CodeBlockViewState extends State<CodeBlockView> {
  TextSpan? _span;
  var _highlightedCode = '';
  Timer? _settleTimer;
  TextStyle? _lastBaseStyle;
  Brightness? _lastBrightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final resolved = _resolve(context);
    final style = resolved.textStyle;
    final brightness = resolved.brightness;
    if (style != _lastBaseStyle || brightness != _lastBrightness) {
      _lastBaseStyle = style;
      _lastBrightness = brightness;
      _highlight(style, brightness);
    }
  }

  @override
  void didUpdateWidget(covariant CodeBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final resolved = _resolve(context);
    final style = resolved.textStyle;
    final brightness = resolved.brightness;
    final structuralChange =
        widget.language != oldWidget.language ||
        widget.highlighter != oldWidget.highlighter ||
        style != _lastBaseStyle ||
        brightness != _lastBrightness ||
        !widget.code.startsWith(_highlightedCode);

    _lastBaseStyle = style;
    _lastBrightness = brightness;

    if (structuralChange ||
        widget.code.length - _highlightedCode.length >= _kHighlightGrowthThreshold) {
      _highlight(style, brightness);
    } else if (widget.code.length != _highlightedCode.length) {
      _settleTimer?.cancel();
      _settleTimer = Timer(_kHighlightSettleDelay, () {
        if (!mounted) return;
        final resolved = _resolve(context);
        setState(() => _highlight(resolved.textStyle, resolved.brightness));
      });
    }
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    super.dispose();
  }

  _CodeBlockStyle _resolve(BuildContext context) {
    final theme = CodeBlockTheme.of(context);
    final defaults = _CodeBlockDefaults(context);
    final background = widget.backgroundColor ?? theme.backgroundColor ?? defaults.backgroundColor;
    return (
      background: background,
      brightness: ThemeData.estimateBrightnessForColor(background),
      headerBackground:
          widget.headerBackgroundColor ??
          theme.headerBackgroundColor ??
          defaults.headerBackgroundColor,
      headerTextStyle: defaults.headerTextStyle.merge(theme.headerTextStyle),
      textStyle: defaults.textStyle.merge(theme.textStyle).merge(widget.codeTextStyle),
    );
  }

  void _highlight(TextStyle baseStyle, Brightness brightness) {
    _settleTimer?.cancel();
    _settleTimer = null;
    _highlightedCode = widget.code;

    final highlighter = widget.highlighter;
    final language = widget.language;
    if (highlighter == null ||
        language == null ||
        language.isEmpty ||
        widget.code.length > _kMaxHighlightChars) {
      _span = null;
      return;
    }

    try {
      final result = highlighter(
        CodeHighlightRequest(
          code: widget.code,
          language: language,
          baseStyle: baseStyle,
          brightness: brightness,
        ),
      );
      if (result == null) {
        _span = null;
        return;
      }
      final plain = result.toPlainText(includeSemanticsLabels: false, includePlaceholders: false);
      _span = plain == widget.code ? result : null;
    } on Object {
      _span = null;
    }
  }

  TextSpan? _displaySpan(TextStyle baseStyle) {
    final span = _span;
    if (span == null) return null;
    if (_highlightedCode.length >= widget.code.length) return span;
    return TextSpan(
      style: baseStyle,
      children: [
        span,
        TextSpan(text: widget.code.substring(_highlightedCode.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolve(context);
    final spacing = context.streamSpacing;
    final baseStyle = resolved.textStyle;
    final span = _displaySpan(baseStyle);

    return Container(
      margin: EdgeInsets.symmetric(vertical: spacing.xs),
      decoration: BoxDecoration(
        color: resolved.background,
        borderRadius: BorderRadius.all(context.streamRadius.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ColoredBox(
            color: resolved.headerBackground,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                spacing.md,
                spacing.xxs,
                spacing.xxs,
                spacing.xxs,
              ),
              child: Row(
                children: [
                  if (widget.language case final lang? when lang.isNotEmpty)
                    Text(lang, style: resolved.headerTextStyle),
                  const Spacer(),
                  _CopyCodeButton(
                    code: widget.code,
                    color: resolved.headerTextStyle.color ?? context.streamColorScheme.textPrimary,
                    copiedColor: context.streamColorScheme.accentSuccess,
                  ),
                ],
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.all(spacing.md),
            child: TokenTextSelection(
              child: span == null
                  ? SelectableText(widget.code, style: baseStyle)
                  : SelectableText.rich(span, style: baseStyle),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyCodeButton extends StatefulWidget {
  const _CopyCodeButton({required this.code, required this.color, required this.copiedColor});

  final String code;
  final Color color;
  final Color copiedColor;

  @override
  State<_CopyCodeButton> createState() => _CopyCodeButtonState();
}

class _CopyCodeButtonState extends State<_CopyCodeButton> {
  var _copied = false;
  Timer? _resetTimer;

  Future<void> _onTap() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 2), () {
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
    final icons = context.streamIcons;
    return IconButton(
      onPressed: _onTap,
      tooltip: _copied ? AITranslations.of(context).copied : AITranslations.of(context).copyCode,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: const EdgeInsets.all(6),
      icon: Icon(
        _copied ? icons.checkmark : icons.copy,
        size: 16,
        color: _copied ? widget.copiedColor : widget.color,
      ),
    );
  }
}

typedef _CodeBlockStyle = ({
  Color background,
  Brightness brightness,
  Color headerBackground,
  TextStyle headerTextStyle,
  TextStyle textStyle,
});

class _CodeBlockDefaults extends CodeBlockThemeData {
  _CodeBlockDefaults(BuildContext context)
    : _colors = context.streamColorScheme,
      _textTheme = context.streamTextTheme;

  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;

  @override
  Color get backgroundColor => _colors.backgroundSurfaceSubtle;

  @override
  Color get headerBackgroundColor => _colors.backgroundSurface;

  @override
  TextStyle get headerTextStyle =>
      _textTheme.metadataDefault.copyWith(fontFamily: 'monospace', color: _colors.textPrimary);

  @override
  TextStyle get textStyle => _textTheme.metadataDefault.copyWith(
    fontFamily: 'monospace',
    height: 1.5,
    color: _colors.textPrimary,
  );
}
