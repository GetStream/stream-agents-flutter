// Sibling Flutter package bridging internal UI helpers in stream_agents_ui.

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_camera_preview.dart';
import 'voice_captions.dart';
import 'voice_controls.dart';
import 'voice_indicator.dart';
import 'voice_tool_approval_card.dart';
import 'voice_tool_calls.dart';
import 'voice_translations.dart';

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

  /// Optional replacement for the default error banner when [VoiceSnapshot.failure] is non-null.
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
        listenable: Listenable.merge([voice.isCameraEnabled, voice.call, voice.localParticipant]),
        builder: (context, _) {
          final active =
              voice.isCameraEnabled.value &&
              voice.call.value != null &&
              voice.localParticipant.value != null;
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
