// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/fixtures.dart';
import '../support/preview_host.dart';

WidgetbookFolder buildVoiceFolder() => WidgetbookFolder(
  name: '05 · Voice & Shaders',
  children: [
    _buildVoiceIndicatorComponent(),
    _buildVoiceGlowComponent(),
    _buildVoiceWaveComponent(),
    _buildVoiceControlsComponent(),
    _buildVoiceCallBarComponent(),
    _buildVoiceCallStatusComponent(),
    _buildCaptionViewComponent(),
    _buildVoiceWaitingCaptionComponent(),
    _buildVoiceApprovalBannerComponent(),
    _buildCameraPreviewComponent(),
  ],
);

enum _ShaderPalettePreset { themeDefault, streamBlue, sunsetCoral, emeraldAurora }

List<Color>? _resolvePalette(_ShaderPalettePreset preset) => switch (preset) {
  _ShaderPalettePreset.themeDefault => null,
  _ShaderPalettePreset.streamBlue => const [
    Color(0xFF005FFF),
    Color(0xFF4586FF),
    Color(0xFFA5C5FF),
  ],
  _ShaderPalettePreset.sunsetCoral => const [
    Color(0xFFEA580C),
    Color(0xFFF43F5E),
    Color(0xFFF59E0B),
  ],
  _ShaderPalettePreset.emeraldAurora => const [
    Color(0xFF059669),
    Color(0xFF14B8A6),
    Color(0xFF38BDF8),
  ],
};

WidgetbookComponent _buildVoiceIndicatorComponent() => WidgetbookComponent(
  name: 'VoiceIndicator',
  useCases: [
    WidgetbookUseCase(
      name: 'Interactive Indicator',
      builder: (context) {
        final state = context.knobs.object.dropdown<VoiceAgentState>(
          label: 'Agent State',
          options: VoiceAgentState.values,
          initialOption: VoiceAgentState.speaking,
          labelBuilder: (value) => value.name,
        );
        final style = context.knobs.object.segmented<VoiceVisual>(
          label: 'Style',
          options: VoiceVisual.values,
          initialOption: VoiceVisual.glow,
          labelBuilder: (value) => value.name,
        );
        final showStatusLabel = context.knobs.boolean(
          label: 'Show Status Label',
          initialValue: true,
        );
        final audioLevel = context.knobs.doubleOrNull.slider(
          label: 'Audio Level',
          min: 0,
          max: 1,
          initialValue: 0.55,
          precision: 2,
        );
        final size = context.knobs.double.slider(
          label: 'Size (px)',
          min: 140,
          max: 360,
          initialValue: 260,
        );
        final statusLabel = switch (state) {
          VoiceAgentState.idle => 'Ready',
          VoiceAgentState.connecting => 'Connecting…',
          VoiceAgentState.listening => 'Listening',
          VoiceAgentState.thinking => 'Thinking',
          VoiceAgentState.speaking => 'Speaking',
        };
        return WidgetbookSurface(
          child: VoiceIndicator(
            state: state,
            visual: style,
            audioLevel: audioLevel,
            statusLabel: statusLabel,
            showStatusLabel: showStatusLabel,
            size: size,
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceGlowComponent() => WidgetbookComponent(
  name: 'VoiceGlow (GLSL)',
  useCases: [
    WidgetbookUseCase(
      name: 'Shader Playground (Tap / Hover for Ripples)',
      builder: (context) {
        final state = context.knobs.object.dropdown<VoiceAgentState>(
          label: 'Agent State',
          options: VoiceAgentState.values,
          initialOption: VoiceAgentState.speaking,
          labelBuilder: (value) => value.name,
        );
        final expressivity = context.knobs.double.slider(
          label: 'Expressivity',
          min: 0,
          max: 2,
          initialValue: 1,
          precision: 2,
        );
        final audioLevel = context.knobs.doubleOrNull.slider(
          label: 'Audio Level (null = synthetic)',
          min: 0,
          max: 1,
          initialValue: null,
          defaultToNull: true,
          precision: 2,
        );
        final palette = context.knobs.object.dropdown<_ShaderPalettePreset>(
          label: 'Color Palette',
          options: _ShaderPalettePreset.values,
          initialOption: _ShaderPalettePreset.themeDefault,
          labelBuilder: (value) => value.name,
        );
        return WidgetbookSurface(
          child: SizedBox.square(
            dimension: 280,
            child: VoiceGlow(
              state: state,
              expressivity: expressivity,
              audioLevel: audioLevel,
              colors: _resolvePalette(palette),
            ),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceWaveComponent() => WidgetbookComponent(
  name: 'VoiceWave (GLSL)',
  useCases: [
    WidgetbookUseCase(
      name: 'Shader Playground (Tap / Hover for Ripples)',
      builder: (context) {
        final state = context.knobs.object.dropdown<VoiceAgentState>(
          label: 'Agent State',
          options: VoiceAgentState.values,
          initialOption: VoiceAgentState.speaking,
          labelBuilder: (value) => value.name,
        );
        final expressivity = context.knobs.double.slider(
          label: 'Expressivity',
          min: 0,
          max: 2,
          initialValue: 1,
          precision: 2,
        );
        final audioLevel = context.knobs.doubleOrNull.slider(
          label: 'Audio Level (null = synthetic)',
          min: 0,
          max: 1,
          initialValue: null,
          defaultToNull: true,
          precision: 2,
        );
        final palette = context.knobs.object.dropdown<_ShaderPalettePreset>(
          label: 'Color Palette',
          options: _ShaderPalettePreset.values,
          initialOption: _ShaderPalettePreset.themeDefault,
          labelBuilder: (value) => value.name,
        );
        return WidgetbookSurface(
          child: SizedBox(
            width: 320,
            height: 220,
            child: VoiceWave(
              state: state,
              expressivity: expressivity,
              audioLevel: audioLevel,
              colors: _resolvePalette(palette),
            ),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceControlsComponent() => WidgetbookComponent(
  name: 'VoiceControls',
  useCases: [
    WidgetbookUseCase(
      name: 'Active Call Controls (Interactive)',
      builder: (context) {
        final isMuted = context.knobs.boolean(label: 'Initial Muted');
        final isCameraEnabled = context.knobs.boolean(label: 'Initial Camera Enabled');
        final showCamera = context.knobs.boolean(label: 'Show Camera Button');
        final showChat = context.knobs.boolean(label: 'Show Chat Button', initialValue: true);
        final isJoined = context.knobs.boolean(label: 'Joined', initialValue: true);
        final hasWaitingInChat = context.knobs.boolean(label: 'Waiting in Chat');
        final config = (
          isMuted: isMuted,
          isCameraEnabled: isCameraEnabled,
          isJoined: isJoined,
          hasWaitingInChat: hasWaitingInChat,
        );

        return WidgetbookSurface(
          child: PreviewControllerHost<VoiceController, Object>(
            config: config,
            create: (_) => VoiceController.preview(
              isJoined: isJoined,
              isStarting: !isJoined,
              isMuted: isMuted,
              isCameraEnabled: isCameraEnabled,
              hasWaitingInChat: hasWaitingInChat,
            ),
            builder: (context, voice) => VoiceControls(
              voice: voice,
              showCamera: showCamera,
              onOpenChat: showChat ? () => showPreviewAction(context, 'Open chat tapped') : null,
              onHangUp: () => showPreviewAction(context, 'Hang up tapped'),
            ),
          ),
        );
      },
    ),
    WidgetbookUseCase(
      name: 'Idle Start CTA (showStartWhenIdle)',
      builder: (context) {
        final startLabel = context.knobs.stringOrNull(label: 'Start Label');
        final hasFailed = context.knobs.boolean(label: 'After a Failed Call');
        return WidgetbookSurface(
          child: PreviewControllerHost<VoiceController, bool>(
            config: hasFailed,
            create: (_) => VoiceController.preview(
              failure: hasFailed ? const TransportException('Connection lost') : null,
            ),
            builder: (context, voice) =>
                VoiceControls(voice: voice, showStartWhenIdle: true, startLabel: startLabel),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceCallBarComponent() => WidgetbookComponent(
  name: 'VoiceCallBar',
  useCases: [
    WidgetbookUseCase(
      name: 'Over a chat (Interactive)',
      builder: (context) {
        final isConnecting = context.knobs.boolean(label: 'Connecting', initialValue: false);
        final isVisible = context.knobs.boolean(label: 'Visible', initialValue: true);
        return WidgetbookSurface(
          child: PreviewControllerHost<VoiceController, bool>(
            config: isConnecting,
            create: (_) => VoiceController.preview(
              isStarting: isConnecting,
              isJoined: !isConnecting,
              callStartedAt: isConnecting
                  ? null
                  : DateTime.now().subtract(const Duration(seconds: 42)),
            ),
            builder: (context, voice) => VoiceCallBar(
              voice: voice,
              isVisible: isVisible,
              onOpenCall: () => showPreviewAction(context, 'Bar tapped'),
            ),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceCallStatusComponent() => WidgetbookComponent(
  name: 'VoiceCallStatusView',
  useCases: [
    WidgetbookUseCase(
      name: 'A Finished Call',
      builder: (context) {
        final outcome = context.knobs.object.segmented<VoiceCallOutcome>(
          label: 'Outcome',
          options: VoiceCallOutcome.values,
          initialOption: VoiceCallOutcome.ended,
          labelBuilder: (value) => value.name,
        );
        return WidgetbookSurface(
          child: VoiceCallStatusView(
            call: VoiceCallRecord(
              id: 'call',
              outcome: outcome,
              duration: const Duration(minutes: 4, seconds: 32),
              endedAt: DateTime(2026),
            ),
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildCaptionViewComponent() => WidgetbookComponent(
  name: 'VoiceCaptions',
  useCases: [
    WidgetbookUseCase(
      name: 'Interactive Captions',
      builder: (context) {
        final isUser = context.knobs.boolean(label: 'User Speaking');
        final showSpeaker = context.knobs.boolean(label: 'Show Speaker Label');
        final isVisible = context.knobs.boolean(label: 'Visible', initialValue: true);
        final longText = context.knobs.boolean(label: 'Long Transcript (Scrolls)');
        final maxLines = context.knobs.int.slider(
          label: 'Max Lines',
          min: 1,
          max: 4,
          initialValue: 4,
          divisions: 3,
        );
        final text = longText
            ? 'I ordered two ceramic mugs last Tuesday and one of them arrived cracked in the box, '
                  'could you check whether a replacement can ship out tomorrow morning before noon? '
                  'If that is not possible, a refund for the broken one works for me too.'
            : 'Your order A-1042 is out for delivery and should arrive before 5:00 PM today.';

        return WidgetbookSurface(
          maxWidth: 360,
          child: VoiceCaptions(
            caption: VoiceCaption(text: text, isUser: isUser, isVisible: isVisible),
            maxLines: maxLines,
            showSpeaker: showSpeaker,
          ),
        );
      },
    ),
  ],
);

WidgetbookComponent _buildVoiceWaitingCaptionComponent() => WidgetbookComponent(
  name: 'VoiceWaitingCaption',
  useCases: [
    WidgetbookUseCase(
      name: 'Something in the Chat',
      builder: (context) => WidgetbookSurface(
        maxWidth: 360,
        child: VoiceWaitingCaption(onTap: () => showPreviewAction(context, 'Line tapped')),
      ),
    ),
  ],
);

WidgetbookComponent _buildVoiceApprovalBannerComponent() => WidgetbookComponent(
  name: 'VoiceToolApprovalCard',
  useCases: [
    WidgetbookUseCase(
      name: 'Pending Voice Tool Approval (Interactive)',
      builder: (context) => WidgetbookSurface(
        child: PreviewControllerHost<VoiceController, String>(
          config: 'voice-approval-banner',
          create: (_) =>
              VoiceController.preview(isJoined: true, pendingApproval: previewToolApprovalRequest),
          builder: (context, voice) => Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              VoiceToolApprovalCard(voice: voice),
              ValueListenableBuilder<ToolApprovalRequest?>(
                valueListenable: voice.pendingApproval,
                builder: (context, pending, _) => pending == null
                    ? Text(
                        'Approval answered (banner dismissed). Toggle theme or re-select use case '
                        'to reset.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.streamColorScheme.textSecondary),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    ),
  ],
);

WidgetbookComponent _buildCameraPreviewComponent() => WidgetbookComponent(
  name: 'VoiceCameraPreview',
  useCases: [
    WidgetbookUseCase(
      name: 'Placeholder Fallback (Preview Mode)',
      builder: (context) {
        final colors = context.streamColorScheme;
        return WidgetbookSurface(
          child: PreviewControllerHost<VoiceController, String>(
            config: 'camera-placeholder',
            create: (_) => VoiceController.preview(isJoined: true, isCameraEnabled: false),
            builder: (context, voice) => SizedBox(
              height: 220,
              width: double.infinity,
              child: VoiceCameraPreview(
                voice: voice,
                placeholder: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.backgroundSurfaceSubtle,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.borderDefault),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        Icon(Icons.videocam_off_outlined, size: 32, color: colors.textSecondary),
                        Text(
                          'Camera off / no active WebRTC call',
                          style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'See 01 · Screens → VoiceView for interactive mock camera layout.',
                          style: TextStyle(color: colors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  ],
);
