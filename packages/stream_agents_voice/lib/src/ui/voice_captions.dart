import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/internal.dart' show isMotionReduced;
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';

import 'voice_caption_line.dart';
import 'voice_captions_theme.dart';
import 'voice_text_style.dart';
import 'voice_translations.dart';

/// The band above the call's buttons that shows what is being said.
///
/// It grows with the caption to [maxLines], and then scrolls to its newest words.
class VoiceCaptions extends StatelessWidget {
  /// Creates a [VoiceCaptions] displaying a single [caption], and nothing without one.
  const VoiceCaptions({
    super.key,
    required this.caption,
    this.maxLines = 4,
    this.textStyle,
    this.speakerStyle,
    this.backgroundColor,
    this.padding,
    this.showSpeaker = false,
    this.userLabel,
    this.agentLabel,
  }) : voice = null,
       assert(maxLines >= 1, 'maxLines must be at least 1');

  /// Creates a [VoiceCaptions] for [voice]'s call: the words being said, or while there are none,
  /// what the call is doing, such as connecting or thinking, or that the microphone is off.
  ///
  /// It takes the room of two lines, or of [maxLines] if that is fewer, whatever it shows, so what
  /// is around it stays in place. A longer caption grows up over what is above it.
  const VoiceCaptions.controller(
    VoiceController this.voice, {
    super.key,
    this.maxLines = 4,
    this.textStyle,
    this.speakerStyle,
    this.backgroundColor,
    this.padding,
    this.showSpeaker = false,
    this.userLabel,
    this.agentLabel,
  }) : caption = null,
       assert(maxLines >= 1, 'maxLines must be at least 1');

  /// The caption to display when constructed directly.
  final VoiceCaption? caption;

  /// The voice controller of the call shown when constructed via [VoiceCaptions.controller].
  final VoiceController? voice;

  /// How many lines of the caption show at once. A longer one scrolls. Defaults to `4`.
  final int maxLines;

  /// Text style of the caption, laid over [VoiceCaptionsThemeData.textStyle] and the default.
  final TextStyle? textStyle;

  /// Text style of the speaker label, laid over [VoiceCaptionsThemeData.speakerStyle] and the
  /// default.
  final TextStyle? speakerStyle;

  /// Optional override for the caption surface background color.
  final Color? backgroundColor;

  /// Inner padding around the caption text.
  final EdgeInsetsGeometry? padding;

  /// Whether to show the speaker label ([userLabel] or [agentLabel]) above the words. Defaults to
  /// `false`.
  final bool showSpeaker;

  /// Label shown when [VoiceCaption.isUser] is `true` and [showSpeaker] is `true`. Defaults to
  /// [VoiceTranslations.you].
  final String? userLabel;

  /// Label shown when [VoiceCaption.isUser] is `false` and [showSpeaker] is `true`. Defaults to
  /// [VoiceTranslations.agent].
  final String? agentLabel;

  /// Returns the trailing portion of [text] that fits within [maxLines] at [maxWidth] in [style],
  /// prefixed with an ellipsis (`…`) when earlier words are omitted.
  @Deprecated(
    'Use VoiceCaptions instead: it scrolls to the newest words rather than cutting the older ones.',
  )
  static String fitTail(
    String text, {
    required TextStyle? style,
    required double maxWidth,
    int maxLines = 2,
    TextScaler textScaler = TextScaler.noScaling,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    if (text.isEmpty || maxLines < 1 || !maxWidth.isFinite || maxWidth <= 0) {
      return text;
    }

    final painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: maxLines,
    );
    try {
      bool fits(String candidate) {
        painter
          ..text = TextSpan(text: candidate, style: style)
          ..layout(maxWidth: maxWidth);
        return !painter.didExceedMaxLines;
      }

      if (fits(text)) return text;

      final words = text.split(RegExp(r'\s+'));
      if (words.length <= 1) return text;

      String from(int start) => '…${words.sublist(start).join(' ')}';

      var low = 1;
      var high = words.length - 1;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (fits(from(middle))) {
          high = middle;
        } else {
          low = middle + 1;
        }
      }
      return from(low);
    } finally {
      painter.dispose();
    }
  }

  Widget _band(BuildContext context, VoiceCaptionLine line) {
    final theme = VoiceCaptionsTheme.of(context);
    final colors = context.streamColorScheme;
    final translations = VoiceTranslations.of(context);
    final style = VoiceCaptionLine.styleOf(
      context,
      override: textStyle,
      isSecondary: line.isSecondary,
    );
    final speaker = switch (line.isUser) {
      true when showSpeaker => userLabel ?? translations.you,
      false when showSpeaker => agentLabel ?? translations.agent,
      _ => '',
    };

    return Semantics(
      // The agent's words are heard already.
      liveRegion: line.isUser ?? true,
      label: speaker.isEmpty ? line.text : '$speaker: ${line.text}',
      excludeSemantics: true,
      child: Container(
        padding: _paddingOf(context),
        decoration: BoxDecoration(
          color: backgroundColor ?? theme.backgroundColor ?? colors.backgroundSurfaceSubtle,
          borderRadius: BorderRadius.all(context.streamRadius.xl),
        ),
        child: Align(
          heightFactor: 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: context.streamSpacing.xxxs,
            children: [
              if (speaker.isNotEmpty)
                Text(
                  speaker,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.streamTextTheme.metadataEmphasis
                      .inColor(colors.textSecondary)
                      .merge(theme.speakerStyle)
                      .merge(speakerStyle),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: maxLines * VoiceCaptionLine.heightOf(context, style),
                ),
                child: _NewestWords(text: line.text, style: style),
              ),
            ],
          ),
        ),
      ),
    );
  }

  EdgeInsetsGeometry _paddingOf(BuildContext context) =>
      padding ??
      EdgeInsets.symmetric(
        horizontal: context.streamSpacing.md,
        vertical: context.streamSpacing.sm,
      );

  Duration _fadeOf(BuildContext context) =>
      isMotionReduced(context) ? Duration.zero : const Duration(milliseconds: 250);

  @override
  Widget build(BuildContext context) {
    final voice = this.voice;
    if (voice == null) {
      final caption = this.caption;
      if (caption == null || caption.text.trim().isEmpty) return const SizedBox.shrink();
      return AnimatedOpacity(
        opacity: caption.isVisible ? 1 : 0,
        duration: _fadeOf(context),
        curve: Curves.easeOut,
        child: _band(context, VoiceCaptionLine(caption.text.trim(), isUser: caption.isUser)),
      );
    }

    final lineHeight = VoiceCaptionLine.heightOf(
      context,
      VoiceCaptionLine.styleOf(context, override: textStyle),
    );
    return SizedBox(
      height: math.min(2, maxLines) * lineHeight + _paddingOf(context).vertical,
      child: OverflowBox(
        fit: OverflowBoxFit.deferToChild,
        alignment: Alignment.bottomCenter,
        minHeight: 0,
        maxHeight: double.infinity,
        child: _CallLineBuilder(
          voice: voice,
          builder: (context, line) => AnimatedSwitcher(
            duration: _fadeOf(context),
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
            child: switch (line) {
              final line? => KeyedSubtree(key: const ValueKey('band'), child: _band(context, line)),
              null => const SizedBox.shrink(),
            },
          ),
        ),
      ),
    );
  }
}

/// Builds with what a call says now, and again only once it says something else: the presence it
/// comes from also changes with every audio level.
class _CallLineBuilder extends StatefulWidget {
  const _CallLineBuilder({required this.voice, required this.builder});

  final VoiceController voice;
  final Widget Function(BuildContext context, VoiceCaptionLine? line) builder;

  @override
  State<_CallLineBuilder> createState() => _CallLineBuilderState();
}

class _CallLineBuilderState extends State<_CallLineBuilder> {
  late Listenable _changes;
  late VoiceTranslations _translations;
  VoiceCaptionLine? _line;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(_CallLineBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.voice, widget.voice)) return;
    _changes.removeListener(_onChanged);
    _follow();
  }

  @override
  void dispose() {
    _changes.removeListener(_onChanged);
    super.dispose();
  }

  void _follow() {
    final voice = widget.voice;
    _changes = Listenable.merge([voice.caption, voice.presence, voice.isJoined, voice.isMuted])
      ..addListener(_onChanged);
  }

  void _onChanged() {
    if (VoiceCaptionLine.of(widget.voice, _translations) != _line) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _translations = VoiceTranslations.of(context);
    return widget.builder(context, _line = VoiceCaptionLine.of(widget.voice, _translations));
  }
}

/// Text that scrolls to its end as it grows past the height it is given, and fades out at the top
/// while there is more above.
class _NewestWords extends StatefulWidget {
  const _NewestWords({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<_NewestWords> createState() => _NewestWordsState();
}

class _NewestWordsState extends State<_NewestWords> {
  final _scroll = ScrollController();
  var _hasMoreAbove = false;

  @override
  void didUpdateWidget(_NewestWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text == oldWidget.text) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients && _scroll.offset != 0) _scroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollMetricsNotification(:final metrics) => metrics,
      ScrollUpdateNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics == null) return false;
    final hasMoreAbove = metrics.extentAfter > 0;
    if (hasMoreAbove != _hasMoreAbove) setState(() => _hasMoreAbove = hasMoreAbove);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.streamColorScheme.textPrimary;
    return NotificationListener<Notification>(
      onNotification: _onNotification,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.25],
          colors: [
            ink.withValues(alpha: _hasMoreAbove ? 0 : 1),
            ink.withValues(alpha: 1),
          ],
        ).createShader(bounds),
        // Reversed, so that the end is where it starts and where it stays as the text grows.
        child: SingleChildScrollView(
          controller: _scroll,
          reverse: true,
          child: Text(widget.text, textAlign: TextAlign.center, style: widget.style),
        ),
      ),
    );
  }
}
