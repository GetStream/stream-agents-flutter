import 'dart:async';
import 'dart:io' show Platform;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'demo.dart';

/// A spoken conversation powered by [VoiceController] and [VoiceView].
///
/// Tapping talk starts a voice session and joins its call. [VoiceView] drives
/// the visualizer, live closed captions, inline tool approval cards and the call's buttons.
class DemoVoiceView extends StatefulWidget {
  const DemoVoiceView({super.key, required this.style, this.voice});

  final VoiceVisual style;
  final VoiceController? voice;

  @override
  State<DemoVoiceView> createState() => _DemoVoiceViewState();
}

class _DemoVoiceViewState extends State<DemoVoiceView> {
  late final bool _ownsVoice = widget.voice == null;
  late final VoiceController _voice =
      widget.voice ??
      VoiceController.create(
        () => VoiceSession.start(
          Demo.agents,
          agent: Demo.agentName,
          tools: Demo.tools,
        ),
      );

  @override
  void dispose() {
    if (_ownsVoice) {
      _voice.dispose();
    }
    super.dispose();
  }

  // iOS asks by itself as the call joins.
  Future<bool> _requestMicrophone() async {
    if (!Platform.isAndroid) return true;
    if (!await Permission.microphone.request().isGranted) return false;
    // A call without its notification works all the same.
    await Permission.notification.request();
    return true;
  }

  @override
  Widget build(BuildContext context) => VoiceView(
    voice: _voice,
    visual: widget.style,
    onRequestPermission: _requestMicrophone,
    onHangUp: () => unawaited(_voice.end()),
  );
}

/// The orb and the wave, each moving as it would on a call, to pick how the agent is shown.
class VoiceStyleSheet extends StatelessWidget {
  const VoiceStyleSheet({
    super.key,
    required this.style,
    required this.onChanged,
  });

  final VoiceVisual style;
  final ValueChanged<VoiceVisual> onChanged;

  static String _label(VoiceVisual option) => switch (option) {
    VoiceVisual.glow => 'Orb',
    VoiceVisual.wave => 'Wave',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(16);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text('Voice style', style: theme.textTheme.titleMedium),
            Row(
              spacing: 16,
              children: [
                for (final option in VoiceVisual.values)
                  Expanded(
                    child: Semantics(
                      selected: option == style,
                      button: true,
                      child: InkWell(
                        borderRadius: radius,
                        onTap: () => onChanged(option),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: radius,
                            border: Border.all(
                              color: option == style
                                  ? colors.primary
                                  : colors.outlineVariant,
                              width: option == style ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            spacing: 8,
                            children: [
                              AspectRatio(
                                aspectRatio: 1,
                                child: switch (option) {
                                  VoiceVisual.glow => const VoiceGlow(
                                    state: VoiceAgentState.speaking,
                                  ),
                                  VoiceVisual.wave => const VoiceWave(
                                    state: VoiceAgentState.speaking,
                                  ),
                                },
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: 6,
                                children: [
                                  if (option == style)
                                    Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                  Text(
                                    _label(option),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: colors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
