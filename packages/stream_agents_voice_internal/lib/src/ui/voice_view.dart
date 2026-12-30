// Sibling Flutter package bridging internal UI helpers in stream_agents_ui.

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'package:stream_agents_voice_internal/src/rtc/rtc.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_camera_preview.dart';
import 'voice_captions.dart';
import 'voice_controls_theme.dart';
import 'voice_tool_approval_card.dart';
import 'voice_tool_calls.dart';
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

/// Drop-in voice call view powered by an [VoiceController].
///
/// Displays an optional top bar, local camera preview, an animated audio-reactive voice visualizer
/// ([VoiceIndicator] in [VoiceVisual.glow] or [VoiceVisual.wave]) with live status label,
/// closed captions ([VoiceCaptions]), the live generative UI card of the agent's latest reply
/// ([ui]), the tool
/// calls of the agent's answer ([VoiceToolCalls], or [toolCallsBuilder]), pending tool approval
/// cards ([VoiceToolApprovalCard]), permission and error banners with retry, and a
/// voice call control bar ([VoiceControls]).
///
/// Each slot subscribes narrowly to the [VoiceController] listenables it renders, so high-rate
/// audio-level updates never rebuild controls, camera preview, captions, or approval cards.
class VoiceView extends StatefulWidget {
  /// Creates an [VoiceView] bound to [voice].
  const VoiceView({
    super.key,
    required this.voice,
    this.visual = VoiceVisual.glow,
    this.autoStart = false,
    this.onRequestPermission,
    this.backgroundColor,
    this.padding,
    this.topBarBuilder,
    this.showCameraPreview = true,
    this.showCaptions = true,
    this.showApprovalBanner = true,
    this.showStatusLabel = true,
    this.visualizerBuilder,
    this.captionBuilder,
    this.ui,
    this.controlsBuilder,
    this.cameraPreviewBuilder,
    this.toolCallsBuilder,
    this.approvalBuilder,
    this.errorBuilder,
    this.onClose,
  });

  /// Voice controller managing the call lifecycle, presence, captions, camera, and approvals.
  final VoiceController voice;

  /// Built-in visualizer style when [visualizerBuilder] is `null`.
  final VoiceVisual visual;

  /// Whether to automatically start [voice] once on mount when idle. Defaults to `false`.
  final bool autoStart;

  /// Optional microphone/camera permission check invoked before starting [voice].
  final Future<bool> Function()? onRequestPermission;

  /// Optional background color wrapping the voice view.
  final Color? backgroundColor;

  /// Padding around the view's content. Defaults to `spacingMd`, 16.
  final EdgeInsetsGeometry? padding;

  /// Optional top bar widget placed above the camera preview and visualizer.
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? topBarBuilder;

  /// Whether to display the local camera preview region.
  final bool showCameraPreview;

  /// Whether to display closed captions.
  final bool showCaptions;

  /// Whether to display pending tool approval cards.
  final bool showApprovalBanner;

  /// Whether to display the agent status label beneath the default visualizer.
  final bool showStatusLabel;

  /// Optional replacement for the default [VoiceIndicator].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? visualizerBuilder;

  /// Optional replacement for the default [VoiceCaptions].
  final Widget Function(BuildContext context, VoiceCaption? caption)? captionBuilder;

  /// Optional host that draws the interactive UI of [VoiceSnapshot.liveUITurn] with its
  /// renderers, as `AgentSessionView(ui:)` does in the chat. What the person
  /// does in it reaches the agent through the host's `send`.
  ///
  /// The view passes the host the live turn alone, so the host forgets the UI of every other
  /// reply: give the call a host of its own, not the chat's, and dispose it with the call's screen.
  final AIUIHost? ui;

  /// Optional replacement for the default [VoiceControls].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? controlsBuilder;

  /// Optional replacement for the default [VoiceCameraPreview].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? cameraPreviewBuilder;

  /// Optional replacement for the default [VoiceToolCalls]: the tools the agent calls for its
  /// latest answer on the call ([VoiceController.toolCalls]), as the chat's rows show them. Shown
  /// only while there is one.
  final Widget Function(BuildContext context, List<AIToolCallPart> toolCalls)? toolCallsBuilder;

  /// Optional replacement for the default [ToolApprovalCard].
  final Widget Function(
    BuildContext context,
    ToolApprovalRequest request,
    AIToolApprovalState state,
  )?
  approvalBuilder;

  /// Optional replacement for the default error banners, shown when [VoiceSnapshot.failure] or
  /// [VoiceSnapshot.cameraFailure] is non-null. `retry` starts the call again for the first, and
  /// turns the camera on again for the second.
  final Widget Function(BuildContext context, AgentsException error, VoidCallback retry)?
  errorBuilder;

  /// Callback invoked when the user taps the end/leave call button. Defaults to `voice.leave()`.
  final VoidCallback? onClose;

  @override
  State<VoiceView> createState() => _VoiceViewState();
}

class _VoiceViewState extends State<VoiceView> {
  var _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    widget.voice.liveUITurn.addListener(_passTurnToUI);
    _passTurnToUI();
    if (widget.autoStart) {
      _scheduleAutoStart();
    }
  }

  @override
  void didUpdateWidget(VoiceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = !identical(oldWidget.voice, widget.voice);
    if (controllerChanged) {
      oldWidget.voice.liveUITurn.removeListener(_passTurnToUI);
      widget.voice.liveUITurn.addListener(_passTurnToUI);
    }
    if (controllerChanged || !identical(oldWidget.ui, widget.ui)) _passTurnToUI();
    if (controllerChanged && _permissionDenied) {
      _permissionDenied = false;
    }
    if (widget.autoStart && (!oldWidget.autoStart || controllerChanged)) {
      _scheduleAutoStart();
    }
  }

  @override
  void dispose() {
    widget.voice.liveUITurn.removeListener(_passTurnToUI);
    super.dispose();
  }

  void _passTurnToUI() {
    final host = widget.ui;
    if (host == null) return;
    final turn = widget.voice.liveUITurn.value;
    final document = switch (turn?.ui) {
      final ui? => uiPartFromTurnUI(ui),
      null => null,
    };
    host.receive([
      if (turn != null && document != null)
        AIMessage(
          id: turn.id,
          role: MessageRole.assistant,
          text: '',
          parts: [MessagePart.ui(document)],
        ),
    ]);
  }

  void _scheduleAutoStart() {
    if (widget.voice.isJoined.value || widget.voice.isStarting.value) return;
    scheduleMicrotask(() {
      if (mounted) {
        unawaited(_handleStart(onlyIfIdle: true));
      }
    });
  }

  Future<void> _handleStart({bool? camera, CameraFacing? facing, bool onlyIfIdle = false}) async {
    if (!mounted) return;
    final voice = widget.voice;
    if (onlyIfIdle && (voice.isJoined.value || voice.isStarting.value)) {
      return;
    }

    final requestPermission = widget.onRequestPermission;
    if (requestPermission != null) {
      final granted = await requestPermission();
      if (!mounted) return;
      if (!granted) {
        if (!_permissionDenied) {
          setState(() => _permissionDenied = true);
        }
        return;
      }
    }

    if (_permissionDenied && mounted) {
      setState(() => _permissionDenied = false);
    }

    await voice.start(
      camera: camera ?? voice.isCameraEnabled.value,
      facing: facing ?? voice.cameraFacing.value,
    );
  }

  void _retry() => unawaited(
    _handleStart(
      camera: widget.voice.isCameraEnabled.value,
      facing: widget.voice.cameraFacing.value,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final colors = context.streamColorScheme;
    final padding = widget.padding ?? EdgeInsets.all(context.streamSpacing.md);

    final Widget? cameraWidget;
    if (!widget.showCameraPreview) {
      cameraWidget = null;
    } else if (widget.cameraPreviewBuilder case final buildCamera?) {
      cameraWidget = VoiceBuilder(
        controller: voice,
        builder: (context, snapshot, _) => buildCamera(context, snapshot),
      );
    } else {
      cameraWidget = ListenableBuilder(
        listenable: Listenable.merge([voice.isCameraEnabled, voice.call]),
        builder: (context, _) {
          final active = voice.isCameraEnabled.value && voice.call.value != null;
          if (!active) return const SizedBox.shrink();
          return SizedBox(
            height: 220,
            width: double.infinity,
            child: VoiceCameraPreview(voice: voice),
          );
        },
      );
    }

    final Widget visualizer = widget.visualizerBuilder != null
        ? VoiceBuilder(
            controller: voice,
            builder: (context, snapshot, _) => widget.visualizerBuilder!(context, snapshot),
          )
        : ListenableBuilder(
            listenable: Listenable.merge([voice.presence, voice.isJoined]),
            builder: (context, _) {
              final presence = voice.presence.value;
              return VoiceIndicator(
                state: presence.agentState,
                visual: widget.visual,
                audioLevel: presence.audioLevel,
                statusLabel: voiceStatusLabel(
                  presence,
                  VoiceTranslations.of(context),
                  isJoined: voice.isJoined.value,
                ),
                showStatusLabel: widget.showStatusLabel,
              );
            },
          );

    final content = SafeArea(
      child: Padding(
        padding: padding,
        child: Column(
          spacing: 16,
          children: [
            if (widget.topBarBuilder case final buildTopBar?)
              VoiceBuilder(
                controller: voice,
                builder: (context, snapshot, _) => buildTopBar(context, snapshot),
              ),
            ?cameraWidget,
            Expanded(child: Center(child: visualizer)),
            if (widget.showCaptions)
              if (widget.captionBuilder case final buildCaption?)
                ValueListenableBuilder<VoiceCaption?>(
                  valueListenable: voice.caption,
                  builder: (context, caption, _) => buildCaption(context, caption),
                )
              else
                VoiceCaptions.controller(voice),
            if (widget.ui case final host?)
              ValueListenableBuilder<Turn?>(
                valueListenable: voice.liveUITurn,
                builder: (context, turn, _) {
                  final turnUI = turn?.ui;
                  if (turn == null || turnUI == null) return const SizedBox.shrink();
                  final document = uiPartFromTurnUI(turnUI);
                  if (document == null) return const SizedBox.shrink();
                  final view = AIUIView(host: host, document: document, messageId: turn.id);
                  if (!view.canShow) return const SizedBox.shrink();
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: SingleChildScrollView(child: view),
                  );
                },
              ),
            ValueListenableBuilder<List<AIToolCallPart>>(
              valueListenable: voice.toolCalls,
              builder: (context, toolCalls, _) {
                if (toolCalls.isEmpty) return const SizedBox.shrink();
                return widget.toolCallsBuilder?.call(context, toolCalls) ??
                    VoiceToolCalls(toolCalls: toolCalls);
              },
            ),
            if (widget.showApprovalBanner)
              if (widget.approvalBuilder case final buildApproval?)
                ListenableBuilder(
                  listenable: Listenable.merge([voice.pendingApproval, voice.approvalState]),
                  builder: (context, _) {
                    final request = voice.pendingApproval.value;
                    if (request == null) return const SizedBox.shrink();
                    return buildApproval(context, request, voice.approvalState.value);
                  },
                )
              else
                VoiceToolApprovalCard(voice: voice),
            if (_permissionDenied)
              AIStatusBanner(
                icon: context.streamIcons.voiceOffFill,
                message: VoiceTranslations.of(context).microphonePermissionRequired,
                actionLabel: VoiceTranslations.of(context).retry,
                isError: false,
                padding: EdgeInsets.zero,
                onAction: _retry,
              ),
            ValueListenableBuilder<AgentsException?>(
              valueListenable: voice.failure,
              builder: (context, failure, _) {
                if (failure == null) return const SizedBox.shrink();
                return widget.errorBuilder?.call(context, failure, _retry) ??
                    AIStatusBanner(
                      icon: context.streamIcons.exclamationCircle,
                      message: voiceFailureMessage(failure, VoiceTranslations.of(context)),
                      actionLabel: VoiceTranslations.of(context).retry,
                      padding: EdgeInsets.zero,
                      onAction: _retry,
                    );
              },
            ),
            ValueListenableBuilder<AgentsException?>(
              valueListenable: voice.cameraFailure,
              builder: (context, failure, _) {
                if (failure == null) return const SizedBox.shrink();
                void turnOn() => unawaited(voice.setCameraEnabled(true));
                return widget.errorBuilder?.call(context, failure, turnOn) ??
                    AIStatusBanner(
                      icon: context.streamIcons.videoOffFill,
                      message: voiceFailureMessage(failure, VoiceTranslations.of(context)),
                      actionLabel: VoiceTranslations.of(context).retry,
                      isError: false,
                      padding: EdgeInsets.zero,
                      onAction: turnOn,
                      onDismiss: () => unawaited(voice.setCameraEnabled(false)),
                    );
              },
            ),
            if (widget.controlsBuilder case final buildControls?)
              VoiceBuilder(
                controller: voice,
                builder: (context, snapshot, _) => buildControls(context, snapshot),
              )
            else
              VoiceControls(
                voice: voice,
                onStart: _retry,
                onClose: widget.onClose ?? () => unawaited(voice.leave()),
              ),
          ],
        ),
      ),
    );

    final effectiveBg = widget.backgroundColor ?? colors.backgroundApp;
    return ColoredBox(color: effectiveBg, child: content);
  }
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

/// Standalone circular voice call controls bar bound to an [VoiceController].
class VoiceControls extends StatelessWidget {
  /// Creates an [VoiceControls] bar bound to [voice].
  const VoiceControls({
    super.key,
    required this.voice,
    this.snapshot,
    this.onStart,
    this.onClose,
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

  /// Optional callback invoked when the end call button is tapped.
  final VoidCallback? onClose;

  /// Whether to render a prominent start button when idle. Defaults to `false`.
  final bool showStartWhenIdle;

  /// Whether to include the camera toggle and lens-switch buttons. Defaults to `true`.
  final bool showCamera;

  /// Label for the idle start button. Defaults to [VoiceTranslations.talk].
  final String? startLabel;

  Widget _buildControls(
    BuildContext context, {
    required bool isJoined,
    required bool isStarting,
    required bool isMuted,
    required bool isCameraEnabled,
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

    if (showStartWhenIdle && !isJoined && !isStarting) {
      final handleStart = onStart ?? () => unawaited(voice.start());
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: spacing,
        children: [
          Semantics(
            button: true,
            label: startLabel ?? VoiceTranslations.of(context).talk,
            child: FilledButton.icon(
              onPressed: handleStart,
              icon: Icon(icons.voiceFill, size: 22),
              label: Text(startLabel ?? VoiceTranslations.of(context).talk),
              style: FilledButton.styleFrom(
                backgroundColor: activeBg,
                foregroundColor: activeFg,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              ),
            ),
          ),
          if (onClose case final closeCallback?)
            _ControlButton(
              icon: icons.xmark,
              tooltip: VoiceTranslations.of(context).close,
              backgroundColor: defaultBg,
              foregroundColor: defaultFg,
              onPressed: closeCallback,
            ),
        ],
      );
    }

    final handleClose = onClose ?? () => unawaited(voice.leave());
    final translations = VoiceTranslations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: spacing,
      children: [
        _ControlButton(
          icon: isMuted ? icons.voiceOffFill : icons.voiceFill,
          tooltip: isMuted ? translations.unmute : translations.mute,
          backgroundColor: isMuted ? endBg : defaultBg,
          foregroundColor: isMuted ? endFg : defaultFg,
          isSelected: isMuted,
          onPressed: () => unawaited(voice.toggleMute()),
        ),
        if (showCamera)
          _ControlButton(
            icon: isCameraEnabled ? icons.videoFill : icons.videoOffFill,
            tooltip: isCameraEnabled ? translations.turnCameraOff : translations.turnCameraOn,
            backgroundColor: isCameraEnabled ? activeBg : defaultBg,
            foregroundColor: isCameraEnabled ? activeFg : defaultFg,
            isSelected: isCameraEnabled,
            onPressed: () => unawaited(voice.toggleCamera()),
          ),
        if (showCamera && isCameraEnabled)
          _ControlButton(
            icon: icons.cameraFlipFill,
            tooltip: translations.switchCamera,
            backgroundColor: defaultBg,
            foregroundColor: defaultFg,
            onPressed: () => unawaited(voice.switchCamera()),
          ),
        _ControlButton(
          icon: icons.phoneDownFill,
          tooltip: translations.hangUp,
          backgroundColor: endBg,
          foregroundColor: endFg,
          onPressed: handleClose,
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
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        voice.isJoined,
        voice.isStarting,
        voice.isMuted,
        voice.isCameraEnabled,
      ]),
      builder: (context, _) => _buildControls(
        context,
        isJoined: voice.isJoined.value,
        isStarting: voice.isStarting.value,
        isMuted: voice.isMuted.value,
        isCameraEnabled: voice.isCameraEnabled.value,
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    this.isSelected = false,
  });

  final IconData icon;
  final String tooltip;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: tooltip,
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          tooltip: tooltip,
          iconSize: 26,
          padding: const EdgeInsets.all(14),
          color: foregroundColor,
          icon: Icon(icon),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
