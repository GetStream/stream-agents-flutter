import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_control_button.dart';
import 'voice_controls_theme.dart';
import 'voice_translations.dart';

/// Standalone circular voice call controls bar bound to an [VoiceController].
class VoiceControls extends StatelessWidget {
  /// Creates an [VoiceControls] bar bound to [voice].
  const VoiceControls({
    super.key,
    required this.voice,
    this.snapshot,
    this.onStart,
    this.onHangUp,
    @Deprecated('Use onHangUp instead. Will be removed in 1.0.0.') this.onClose,
    this.showStartWhenIdle = false,
    this.showCamera = true,
    this.startLabel,
  });

  /// Voice controller receiving mute, camera, start, and leave actions.
  final VoiceController voice;

  /// Optional pre-captured [VoiceSnapshot].
  final VoiceSnapshot? snapshot;

  /// Optional callback invoked when the idle start button is tapped.
  final VoidCallback? onStart;

  /// What the button that ends the call does in place of leaving it with [VoiceController.leave].
  final VoidCallback? onHangUp;

  /// What the button that ends the call does, unless there is an [onHangUp]. With it, a close
  /// button shows beside the idle start button too.
  @Deprecated('Use onHangUp instead. Will be removed in 1.0.0.')
  final VoidCallback? onClose;

  /// Whether to render a prominent start button when idle. Defaults to `false`.
  final bool showStartWhenIdle;

  /// Whether to include the camera toggle and lens-switch buttons. Defaults to `true`.
  final bool showCamera;

  /// Label for the idle start button. Defaults to [VoiceTranslations.talk], or to
  /// [VoiceTranslations.retry] after a call that failed.
  final String? startLabel;

  Widget _buildControls(
    BuildContext context, {
    required bool isJoined,
    required bool isStarting,
    required bool isMuted,
    required bool isCameraEnabled,
    required bool hasFailed,
  }) {
    final theme = VoiceControlsTheme.of(context);
    final colors = context.streamColorScheme;
    final icons = context.streamIcons;
    final spacing = theme.spacing ?? context.streamSpacing.xl;
    final defaultBg = theme.backgroundColor ?? colors.backgroundSurface;
    final defaultFg = theme.foregroundColor ?? colors.textPrimary;
    final activeBg = theme.activeBackgroundColor ?? colors.accentPrimary;
    final activeFg =
        theme.activeForegroundColor ??
        switch (theme.activeBackgroundColor) {
          // ignore: invalid_use_of_internal_member
          final background? => contrastingForeground(background),
          null => colors.textOnAccent,
        };
    final endBg = theme.endCallBackgroundColor ?? colors.accentError;
    final endFg =
        theme.endCallForegroundColor ??
        switch (theme.endCallBackgroundColor) {
          // ignore: invalid_use_of_internal_member
          final background? => contrastingForeground(background),
          null => colors.textOnAccent,
        };

    final translations = VoiceTranslations.of(context);

    if (showStartWhenIdle && !isJoined && !isStarting) {
      final label = startLabel ?? (hasFailed ? translations.retry : translations.talk);
      final handleStart = onStart ?? () => unawaited(voice.start());
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: spacing,
        children: [
          Semantics(
            button: true,
            label: label,
            child: FilledButton.icon(
              onPressed: handleStart,
              icon: Icon(icons.voiceFill, size: 22),
              label: Text(label),
              style: FilledButton.styleFrom(
                backgroundColor: activeBg,
                foregroundColor: activeFg,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              ),
            ),
          ),
          // ignore: deprecated_member_use_from_same_package
          if (onClose case final closeCallback?)
            VoiceControlButton(
              icon: icons.xmark,
              tooltip: translations.close,
              backgroundColor: defaultBg,
              foregroundColor: defaultFg,
              onPressed: closeCallback,
            ),
        ],
      );
    }

    // ignore: deprecated_member_use_from_same_package
    final handleHangUp = onHangUp ?? onClose ?? () => unawaited(voice.leave());
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: spacing,
      children: [
        VoiceControlButton(
          icon: isMuted ? icons.voiceOffFill : icons.voiceFill,
          tooltip: isMuted ? translations.unmute : translations.mute,
          backgroundColor: isMuted ? endBg : defaultBg,
          foregroundColor: isMuted ? endFg : defaultFg,
          isSelected: isMuted,
          onPressed: () => unawaited(voice.toggleMute()),
        ),
        if (showCamera)
          VoiceControlButton(
            icon: isCameraEnabled ? icons.videoFill : icons.videoOffFill,
            tooltip: isCameraEnabled ? translations.turnCameraOff : translations.turnCameraOn,
            backgroundColor: isCameraEnabled ? activeBg : defaultBg,
            foregroundColor: isCameraEnabled ? activeFg : defaultFg,
            isSelected: isCameraEnabled,
            onPressed: () => unawaited(voice.toggleCamera()),
          ),
        if (showCamera && isCameraEnabled)
          VoiceControlButton(
            icon: icons.cameraFlipFill,
            tooltip: translations.switchCamera,
            backgroundColor: defaultBg,
            foregroundColor: defaultFg,
            onPressed: () => unawaited(voice.switchCamera()),
          ),
        VoiceControlButton(
          icon: icons.phoneDownFill,
          tooltip: translations.hangUp,
          backgroundColor: endBg,
          foregroundColor: endFg,
          onPressed: handleHangUp,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (snapshot case final current?) {
      return _buildControls(
        context,
        isJoined: current.isJoined,
        isStarting: current.isStarting,
        isMuted: current.isMuted,
        isCameraEnabled: current.isCameraEnabled,
        hasFailed: current.failure != null,
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        voice.isJoined,
        voice.isStarting,
        voice.isMuted,
        voice.isCameraEnabled,
        voice.failure,
      ]),
      builder: (context, _) => _buildControls(
        context,
        isJoined: voice.isJoined.value,
        isStarting: voice.isStarting.value,
        isMuted: voice.isMuted.value,
        isCameraEnabled: voice.isCameraEnabled.value,
        hasFailed: voice.failure.value != null,
      ),
    );
  }
}
