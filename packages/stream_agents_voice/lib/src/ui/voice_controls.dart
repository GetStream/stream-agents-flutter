import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/state/state.dart';

import 'call_button_colors.dart';
import 'voice_builder.dart';
import 'voice_camera_preview.dart';
import 'voice_control_button.dart';
import 'voice_controls_theme.dart';
import 'voice_hang_up.dart';
import 'voice_translations.dart';

/// Standalone circular voice call controls bar bound to an [VoiceController]: mute, the camera with
/// [showCamera], the chat with [onOpenChat], and hang up.
class VoiceControls extends StatelessWidget {
  /// Creates an [VoiceControls] bar bound to [voice].
  const VoiceControls({
    super.key,
    required this.voice,
    @Deprecated('Not needed: the buttons follow voice.') this.snapshot,
    this.onStart,
    this.onOpenChat,
    this.onHangUp,
    @Deprecated('Use onHangUp instead.') this.onClose,
    this.showStartWhenIdle = false,
    this.showCamera = false,
    this.startLabel,
  });

  /// Voice controller receiving mute, camera, start, and hang-up actions.
  final VoiceController voice;

  /// Optional pre-captured [VoiceSnapshot].
  @Deprecated('Not needed: the buttons follow voice.')
  final VoiceSnapshot? snapshot;

  /// Optional callback invoked when the idle start button is tapped.
  final VoidCallback? onStart;

  /// Opens the chat, while the call goes on. The chat button shows only when this is given, and
  /// does nothing until the call is joined.
  ///
  /// The button has a dot while something waits there ([VoiceController.hasWaitingInChat]). A tap
  /// on it calls [VoiceController.chatOpened] first.
  final VoidCallback? onOpenChat;

  /// What the button that ends the call does in place of leaving it with [VoiceController.hangUp].
  ///
  /// The button declines a tool's pending question first, with or without it.
  final VoidCallback? onHangUp;

  /// What the button that ends the call does, unless there is an [onHangUp]. With it, a close
  /// button shows beside the idle start button too.
  @Deprecated('Use onHangUp instead.')
  final VoidCallback? onClose;

  /// Whether to render a prominent start button when idle. Defaults to `false`.
  final bool showStartWhenIdle;

  /// Whether to include the camera button, which does nothing until the call is joined. Defaults to
  /// `false`.
  ///
  /// The button that switches lenses is on the [VoiceCameraPreview].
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
    required bool hasWaitingInChat,
  }) {
    final theme = VoiceControlsTheme.of(context);
    final colors = context.streamColorScheme;
    final icons = context.streamIcons;
    final spacing = theme.spacing ?? context.streamSpacing.xl;
    final (
      background: defaultBg,
      foreground: defaultFg,
      hangUpBackground: endBg,
      hangUpForeground: endFg,
    ) = callButtonColorsOf(
      context,
    );

    final translations = VoiceTranslations.of(context);

    // The app's own color for what is on, which pairs with a color that reads on it.
    Color activeForeground(Color fallback) =>
        theme.activeForegroundColor ??
        switch (theme.activeBackgroundColor) {
          // ignore: invalid_use_of_internal_member
          final background? => contrastingForeground(background),
          null => fallback,
        };

    if (showStartWhenIdle && !isJoined && !isStarting) {
      final label = startLabel ?? (hasFailed ? translations.retry : translations.talk);
      final handleStart = onStart ?? () => unawaited(voice.start());
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: spacing,
        children: [
          // As tall as the call's buttons, which take its place.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: VoiceControlButton.size),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: FilledButton.icon(
                onPressed: handleStart,
                icon: Icon(icons.voiceFill, size: 20),
                label: Text(label),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.activeBackgroundColor ?? colors.accentPrimary,
                  foregroundColor: activeForeground(colors.textOnAccent),
                  textStyle: context.streamTextTheme.bodyEmphasis,
                  shape: const StadiumBorder(),
                  padding: EdgeInsets.symmetric(
                    horizontal: context.streamSpacing.xxl,
                    vertical: context.streamSpacing.md,
                  ),
                ),
              ),
            ),
          ),
          // ignore: deprecated_member_use_from_same_package
          if (onClose case final closeCallback?)
            VoiceControlButton(
              icon: icons.xmark,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              backgroundColor: defaultBg,
              foregroundColor: defaultFg,
              onPressed: closeCallback,
            ),
        ],
      );
    }

    // Four buttons are wider than the narrowest phones.
    return Center(
      heightFactor: 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: spacing,
          children: [
            VoiceControlButton(
              icon: isMuted ? icons.voiceOffFill : icons.voiceFill,
              tooltip: isMuted ? translations.unmute : translations.mute,
              backgroundColor: isMuted ? colors.backgroundInverse : defaultBg,
              foregroundColor: isMuted ? colors.textOnInverse : defaultFg,
              isSelected: isMuted,
              onPressed: () => unawaited(voice.toggleMute()),
            ),
            if (showCamera)
              VoiceControlButton(
                icon: isCameraEnabled ? icons.videoFill : icons.videoOffFill,
                tooltip: isCameraEnabled ? translations.turnCameraOff : translations.turnCameraOn,
                backgroundColor: isCameraEnabled
                    ? theme.activeBackgroundColor ?? colors.backgroundInverse
                    : defaultBg,
                foregroundColor: isCameraEnabled
                    ? activeForeground(colors.textOnInverse)
                    : defaultFg,
                isSelected: isCameraEnabled,
                onPressed: isJoined ? () => unawaited(voice.toggleCamera()) : null,
              ),
            if (onOpenChat case final openChat?)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  VoiceControlButton(
                    icon: icons.messageBubbleFill,
                    tooltip: translations.openChat,
                    backgroundColor: defaultBg,
                    foregroundColor: defaultFg,
                    status: hasWaitingInChat ? translations.waitingInChat : null,
                    onPressed: isJoined
                        ? () {
                            voice.chatOpened();
                            openChat();
                          }
                        : null,
                  ),
                  if (hasWaitingInChat)
                    PositionedDirectional(
                      top: -2,
                      end: -2,
                      child: IgnorePointer(child: StreamBadgeNotification.dot(size: .sm)),
                    ),
                ],
              ),
            VoiceControlButton(
              icon: icons.phoneDownFill,
              tooltip: translations.hangUp,
              backgroundColor: endBg,
              foregroundColor: endFg,
              onPressed: _hangUp,
            ),
          ],
        ),
      ),
    );
  }

  void _hangUp() {
    // ignore: deprecated_member_use_from_same_package
    hangUpCall(voice, onHangUp: onHangUp ?? onClose);
  }

  @override
  Widget build(BuildContext context) {
    // ignore: deprecated_member_use_from_same_package
    if (snapshot case final current?) {
      return _buildControls(
        context,
        isJoined: current.isJoined,
        isStarting: current.isStarting,
        isMuted: current.isMuted,
        isCameraEnabled: current.isCameraEnabled,
        hasFailed: current.failure != null,
        hasWaitingInChat: current.hasWaitingInChat,
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        voice.isJoined,
        voice.isStarting,
        voice.isMuted,
        voice.isCameraEnabled,
        voice.failure,
        voice.hasWaitingInChat,
      ]),
      builder: (context, _) => _buildControls(
        context,
        isJoined: voice.isJoined.value,
        isStarting: voice.isStarting.value,
        isMuted: voice.isMuted.value,
        isCameraEnabled: voice.isCameraEnabled.value,
        hasFailed: voice.failure.value != null,
        hasWaitingInChat: voice.hasWaitingInChat.value,
      ),
    );
  }
}
