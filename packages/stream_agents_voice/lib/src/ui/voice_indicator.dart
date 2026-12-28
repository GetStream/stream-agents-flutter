// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/rtc/rtc.dart';

import 'voice_builder.dart';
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

  /// Maximum width and height of the square visualizer canvas. Defaults to `320`.
  final double size;

  final VoiceSnapshot? _snapshot;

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

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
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
              style: TextStyle(
                color: context.streamColorScheme.textSecondary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedVisual = constraints.hasBoundedHeight
            ? Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size, maxHeight: size),
                  child: AspectRatio(aspectRatio: 1, child: indicatorCanvas),
                ),
              )
            : SizedBox.square(dimension: size, child: indicatorCanvas);

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 16,
          children: [boundedVisual, ?statusWidget],
        );
      },
    );
  }
}
