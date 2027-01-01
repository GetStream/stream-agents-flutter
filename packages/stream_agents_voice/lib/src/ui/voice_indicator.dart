// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart' show isMotionReduced;
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/rtc/rtc.dart';

import 'voice_builder.dart';
import 'voice_text_style.dart';
import 'voice_translations.dart';
import 'voice_visualization_theme.dart';
import 'voice_visualizations.dart';

/// Visual style for the voice agent visualizer in [VoiceView] and [VoiceIndicator].
enum VoiceVisual {
  /// Soft drifting orb powered by [VoiceGlow].
  glow,

  /// Flowing audio waveform powered by [VoiceWave].
  wave,
}

/// Standalone audio-reactive voice visualizer with an animated status label.
class VoiceIndicator extends StatelessWidget {
  /// Creates an [VoiceIndicator].
  const VoiceIndicator({
    super.key,
    required this.state,
    this.visual = VoiceVisual.glow,
    this.audioLevel,
    this.statusLabel,
    this.showStatusLabel = true,
    this.colors,
    this.size = 320,
  }) : _snapshot = null;

  /// Creates an [VoiceIndicator] from an [VoiceSnapshot], whose status it shows with
  /// [voiceStatusLabel].
  VoiceIndicator.fromSnapshot(
    VoiceSnapshot snapshot, {
    super.key,
    this.visual = VoiceVisual.glow,
    this.showStatusLabel = true,
    this.colors,
    this.size = 320,
  }) : state = snapshot.agentState,
       audioLevel = snapshot.presence.audioLevel,
       statusLabel = null,
       _snapshot = snapshot;

  /// Current voice agent state driving the visualizer animation.
  final VoiceAgentState state;

  /// Built-in visualizer style ([VoiceVisual.glow] or [VoiceVisual.wave]).
  final VoiceVisual visual;

  /// Optional normalized audio level in `[0.0, 1.0]`.
  final double? audioLevel;

  /// Optional human-readable status label rendered beneath the visualizer.
  final String? statusLabel;

  /// Whether to show [statusLabel] beneath the visualizer. Defaults to `true`.
  final bool showStatusLabel;

  /// Optional explicit color palette overriding [VoiceTheme].
  final List<Color>? colors;

  /// Maximum width and height of the square canvas the visualizer is drawn on. Defaults to `320`.
  ///
  /// It is laid out in five eighths of that, 200 of 320, since the glow leaves the canvas clear
  /// around it. The ends of the wave run past that.
  final double size;

  final VoiceSnapshot? _snapshot;

  static const _canvasFactor = 320 / 200;

  @override
  Widget build(BuildContext context) {
    final rawLevel = audioLevel;
    final effectiveLevel = rawLevel != null && rawLevel.isFinite ? rawLevel.clamp(0.0, 1.0) : null;
    final snapshot = _snapshot;
    final label =
        (statusLabel ??
                (snapshot == null
                    ? null
                    : voiceStatusLabel(
                        snapshot.presence,
                        VoiceTranslations.of(context),
                        isJoined: snapshot.isJoined,
                      )))
            ?.trim() ??
        '';

    final reduceMotion = isMotionReduced(context);
    final resolvedColors =
        colors ??
        VoiceVisualizationTheme.paletteOf(context, listening: state == VoiceAgentState.listening);

    // VoiceVisualizationDriver smooths audioLevel internally at 60 Hz; pass directly without
    // spawning a redundant TweenAnimationBuilder.
    final indicatorCanvas = switch (visual) {
      VoiceVisual.glow => VoiceGlow(
        state: state,
        colors: resolvedColors,
        audioLevel: effectiveLevel,
      ),
      VoiceVisual.wave => VoiceWave(
        state: state,
        colors: resolvedColors,
        audioLevel: effectiveLevel,
      ),
    };

    final statusWidget = showStatusLabel && label.isNotEmpty
        ? AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
            child: Text(
              label,
              key: ValueKey(label),
              style: context.streamTextTheme.captionEmphasis.inColor(
                context.streamColorScheme.textSecondary,
              ),
            ),
          )
        : null;

    final laidOutSize = size / _canvasFactor;
    final overflowingCanvas = FractionallySizedBox(
      widthFactor: _canvasFactor,
      heightFactor: _canvasFactor,
      child: indicatorCanvas,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedVisual = constraints.hasBoundedHeight
            ? Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: laidOutSize, maxHeight: laidOutSize),
                  child: AspectRatio(aspectRatio: 1, child: overflowingCanvas),
                ),
              )
            : SizedBox.square(dimension: laidOutSize, child: overflowingCanvas);

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: context.streamSpacing.md,
          children: [boundedVisual, ?statusWidget],
        );
      },
    );
  }
}
