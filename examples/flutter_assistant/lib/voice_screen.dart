// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_core_flutter/core.dart';

import 'permissions.dart';
import 'voice_mode.dart';

/// The screen of the call of a [VoiceMode], over the conversation that was open: the SDK's
/// [VoiceView].
class VoiceScreen extends StatelessWidget {
  const VoiceScreen({super.key, required this.mode});

  /// The call, which goes on once this screen is closed for the chat.
  final VoiceMode mode;

  Widget _error(BuildContext context, AgentsException error) {
    final isCamera = identical(error, mode.cameraFailure);
    // The camera was allowed since.
    if (isCamera && mode.refused != Permission.camera) return const SizedBox.shrink();
    return Column(
      children: [
        Text(
          isCamera
              ? 'Showing Juno the camera needs the camera.'
              : voiceFailureMessage(error, VoiceTranslations.of(context)),
          textAlign: TextAlign.center,
          style: context.streamTextTheme.metadataDefault.copyWith(
            color: context.streamColorScheme.accentError,
          ),
        ),
        if (isCamera)
          StreamButton(
            onPressed: Permissions.openSettings,
            type: .ghost,
            size: .small,
            child: const Text('Open settings'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoiceTranslationsScope(
        translations: const _JunoVoiceTranslations(),
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: mode,
              builder: (context, _) => VoiceView(
                key: ValueKey(mode.attempt),
                voice: mode.voice,
                autoStart: true,
                showCamera: true,
                onRequestPermission: mode.requestMicrophone,
                onOpenChat: mode.closeScreen,
                onHangUp: mode.hangUp,
                errorBuilder: (context, error, _) => _error(context, error),
                controlsBuilder: switch (mode) {
                  VoiceMode(isLeavingScreen: true) => (_, _) => const SizedBox(height: 64),
                  VoiceMode(refused: Permission.microphone) => (_, _) => StreamButton(
                    onPressed: Permissions.openSettings,
                    child: const Text('Open settings'),
                  ),
                  _ => null,
                },
              ),
            ),
            _BackToChat(mode: mode),
          ],
        ),
      ),
    );
  }
}

/// The way out of a call that is not on, which has no button to hang up.
class _BackToChat extends StatelessWidget {
  const _BackToChat({required this.mode});

  final VoiceMode mode;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Listenable.merge([mode, mode.voice.isStarting, mode.voice.isJoined]),
      builder: (context, _) =>
          mode.isLeavingScreen || mode.voice.isStarting.value || mode.voice.isJoined.value
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.all(12),
              child: StreamButton.icon(
                style: .secondary,
                type: .ghost,
                tooltip: 'Back to chat',
                onPressed: mode.closeScreen,
                icon: Icon(context.streamIcons.xmark),
              ),
            ),
    ),
  );
}

/// The SDK's texts, in Juno's name.
class _JunoVoiceTranslations extends DefaultVoiceTranslations {
  const _JunoVoiceTranslations();

  @override
  String get assistant => 'Juno';

  @override
  String get microphonePermissionRequired => 'Talking to Juno needs the microphone.';

  @override
  String get speechRecognitionFailed =>
      "Juno can't hear you right now: speech recognition isn't working.";

  @override
  String get modelFailed => "Juno can't answer right now: its model isn't working.";

  @override
  String get voiceSynthesisFailed => "Juno can't speak right now: its voice isn't working.";

  @override
  String get agentFailed => "Something went wrong on Juno's side.";
}
