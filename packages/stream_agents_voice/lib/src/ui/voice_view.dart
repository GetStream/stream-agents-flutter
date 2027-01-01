// Sibling Flutter package bridging internal UI helpers in stream_agents_ui.

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_caption_line.dart';
import 'voice_captions.dart';
import 'voice_controls.dart';
import 'voice_indicator.dart';
import 'voice_stage.dart';
import 'voice_top_bar.dart';
import 'voice_translations.dart';
import 'voice_waiting_caption.dart';

/// Drop-in voice call view powered by an [VoiceController].
///
/// Displays, from top to bottom:
///
/// - who the call is with and how long it has lasted ([title], or [topBarBuilder]);
/// - the local camera preview, an animated audio-reactive voice visualizer ([VoiceIndicator] in
///   [VoiceVisual.glow] or [VoiceVisual.wave]), the live generative UI card of the agent's latest
///   reply ([ui]), the tool calls of the agent's answer ([VoiceToolCalls], or [toolCallsBuilder]),
///   pending tool approval cards ([VoiceToolApprovalCard]), and why the call failed;
/// - what is being said, or else what the call is doing ([VoiceCaptions]);
/// - that something waits in the chat ([VoiceWaitingCaption]), with [onOpenChat] and no [ui];
/// - the call's buttons ([VoiceControls]).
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
    this.title,
    this.topBarBuilder,
    this.showCamera = false,
    this.showCameraPreview = true,
    this.showCaptions = true,
    this.showApprovalBanner = true,
    this.showStatusLabel = false,
    this.visualizerBuilder,
    this.captionBuilder,
    this.waitingCaptionBuilder,
    this.ui,
    this.controlsBuilder,
    this.cameraPreviewBuilder,
    this.toolCallsBuilder,
    this.approvalBuilder,
    this.errorBuilder,
    this.onOpenChat,
    this.onHangUp,
    @Deprecated('Use onHangUp instead.') this.onClose,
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

  /// Padding around the view's content. Defaults to `spacingMd`, 16, with none above the default
  /// header, which has room of its own.
  final EdgeInsetsGeometry? padding;

  /// Who the call is with, in the default header. Defaults to [VoiceTranslations.assistant].
  ///
  /// Ignored when there is a [topBarBuilder].
  final String? title;

  /// Optional replacement for the default header, which shows [title] and how long the call has
  /// lasted. Return an empty widget for no header at all.
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? topBarBuilder;

  /// Whether the call's buttons include one that turns the camera on and off. Defaults to `false`.
  final bool showCamera;

  /// Whether to display the local camera preview region.
  final bool showCameraPreview;

  /// Whether to display what is being said and what the call is doing.
  final bool showCaptions;

  /// Whether to display pending tool approval cards.
  final bool showApprovalBanner;

  /// Whether to display the agent status label beneath the default visualizer. Defaults to `false`,
  /// since the captions say it.
  final bool showStatusLabel;

  /// Optional replacement for the default [VoiceIndicator].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? visualizerBuilder;

  /// Optional replacement for the default [VoiceCaptions].
  final Widget Function(BuildContext context, VoiceCaption? caption)? captionBuilder;

  /// Optional replacement for the default [VoiceWaitingCaption]. It shows when that would: while
  /// something waits in the chat, with [onOpenChat], no [ui], and room for it.
  final Widget Function(BuildContext context, VoiceWaitingCaptionProps props)?
  waitingCaptionBuilder;

  /// Optional host that draws the interactive UI of [VoiceSnapshot.liveUITurn] with its
  /// renderers, as `AgentSessionView(ui:)` does in the chat. What the person
  /// does in it reaches the agent through the host's `send`.
  ///
  /// The view passes the host the live turn alone, so the host forgets the UI of every other
  /// reply: give the call a host of its own, not the chat's, and dispose it with the call's screen.
  ///
  /// It takes the place of the [VoiceWaitingCaption].
  final AIUIHost? ui;

  /// Optional replacement for the default [VoiceControls]. It starts the call too, and again after
  /// one that failed.
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? controlsBuilder;

  /// Optional replacement for the default [VoiceCameraPreview]. It is built while the camera is off
  /// too, and shows nothing then by returning an empty widget.
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? cameraPreviewBuilder;

  /// Optional replacement for the default [VoiceToolCalls]: the tools the agent calls for its
  /// latest answer on the call ([VoiceController.toolCalls]). Shown only while there is one.
  final Widget Function(BuildContext context, List<AIToolCallPart> toolCalls)? toolCallsBuilder;

  /// Optional replacement for the default [VoiceToolApprovalCard].
  final Widget Function(
    BuildContext context,
    ToolApprovalRequest request,
    AIToolApprovalState state,
  )?
  approvalBuilder;

  /// Optional replacement for the default error texts, shown when [VoiceSnapshot.failure] or
  /// [VoiceSnapshot.cameraFailure] is non-null. `retry` starts the call again for the first, and
  /// turns the camera on again for the second.
  final Widget Function(BuildContext context, AgentsException error, VoidCallback retry)?
  errorBuilder;

  /// Opens the chat, while the call goes on. The call's buttons include the chat's only when this
  /// is given.
  ///
  /// While something waits there ([VoiceController.hasWaitingInChat]), that button has a dot, and
  /// a [VoiceWaitingCaption] says so unless there is a [ui] or the text is large for the screen.
  final VoidCallback? onOpenChat;

  /// What the button that ends the call does in place of leaving it with [VoiceController.hangUp].
  ///
  /// The button declines a tool's pending question first, with or without it.
  final VoidCallback? onHangUp;

  /// What the button that ends the call does, unless there is an [onHangUp]. With it, a close
  /// button shows while there is no call.
  @Deprecated('Use onHangUp instead.')
  final VoidCallback? onClose;

  @override
  State<VoiceView> createState() => _VoiceViewState();
}

class _VoiceViewState extends State<VoiceView> {
  var _permissionDenied = false;

  // Whose call waits for the answer to [VoiceView.onRequestPermission], so that starting it again
  // meanwhile does not ask twice.
  VoiceController? _asking;

  @override
  void initState() {
    super.initState();
    _follow(widget.voice);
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
      _unfollow(oldWidget.voice);
      _follow(widget.voice);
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
    _unfollow(widget.voice);
    super.dispose();
  }

  void _follow(VoiceController voice) {
    voice.liveUITurn.addListener(_passTurnToUI);
    voice.isStarting.addListener(_forgetRefusal);
    voice.isJoined.addListener(_forgetRefusal);
  }

  void _unfollow(VoiceController voice) {
    voice.liveUITurn.removeListener(_passTurnToUI);
    voice.isStarting.removeListener(_forgetRefusal);
    voice.isJoined.removeListener(_forgetRefusal);
  }

  // The app can start the call itself, such as once it is back from the system's settings.
  void _forgetRefusal() {
    final isActive = widget.voice.isStarting.value || widget.voice.isJoined.value;
    if (isActive && _permissionDenied) setState(() => _permissionDenied = false);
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
      if (identical(_asking, voice)) return;
      _asking = voice;
      final bool granted;
      try {
        granted = await requestPermission();
      } finally {
        if (identical(_asking, voice)) _asking = null;
      }
      if (!mounted || !identical(voice, widget.voice)) return;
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

  void _start() => unawaited(
    _handleStart(
      camera: widget.voice.isCameraEnabled.value,
      facing: widget.voice.cameraFacing.value,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final md = context.streamSpacing.md;
    final padding =
        widget.padding ?? EdgeInsets.fromLTRB(md, widget.topBarBuilder == null ? 0 : md, md, md);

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

    final hasDefaultCaptions = widget.showCaptions && widget.captionBuilder == null;
    final lineHeight = VoiceCaptionLine.heightOf(context, VoiceCaptionLine.styleOf(context));

    final content = SafeArea(
      child: Padding(
        padding: padding,
        child: Column(
          children: [
            if (widget.topBarBuilder case final buildTopBar?)
              VoiceBuilder(
                controller: voice,
                builder: (context, snapshot, _) => buildTopBar(context, snapshot),
              )
            else
              VoiceTopBar(voice: voice, title: widget.title),
            Expanded(
              child: LayoutBuilder(
                builder: (context, room) => Column(
                  children: [
                    Expanded(
                      child: VoiceStage(
                        voice: voice,
                        visualizer: visualizer,
                        onRetry: _start,
                        // The captions keep the room of two lines, and grow to four.
                        clearance: hasDefaultCaptions ? 2 * lineHeight : 0,
                        ui: widget.ui,
                        showCameraPreview: widget.showCameraPreview,
                        showApproval: widget.showApprovalBanner,
                        isPermissionDenied: _permissionDenied,
                        cameraPreviewBuilder: widget.cameraPreviewBuilder,
                        toolCallsBuilder: widget.toolCallsBuilder,
                        approvalBuilder: widget.approvalBuilder,
                        errorBuilder: widget.errorBuilder,
                      ),
                    ),
                    if (hasDefaultCaptions)
                      VoiceCaptions.controller(voice)
                    else if (widget.captionBuilder case final buildCaption?
                        when widget.showCaptions)
                      ValueListenableBuilder<VoiceCaption?>(
                        valueListenable: voice.caption,
                        builder: (context, caption, _) => buildCaption(context, caption),
                      ),
                    // Not where it would take the room of a tool's question or of the buttons. The
                    // dot on the chat button says it too.
                    if (widget.onOpenChat case final openChat?
                        when widget.ui == null && room.maxHeight >= 10 * lineHeight)
                      VoiceWaitingLine(
                        voice: voice,
                        onOpenChat: openChat,
                        builder: widget.waitingCaptionBuilder,
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(height: md),
            if (widget.controlsBuilder case final buildControls?)
              VoiceBuilder(
                controller: voice,
                builder: (context, snapshot, _) => buildControls(context, snapshot),
              )
            else
              VoiceControls(
                voice: voice,
                showStartWhenIdle: true,
                showCamera: widget.showCamera,
                onStart: _start,
                onOpenChat: widget.onOpenChat,
                onHangUp: widget.onHangUp,
                // ignore: deprecated_member_use_from_same_package
                onClose: widget.onClose,
              ),
          ],
        ),
      ),
    );

    final effectiveBg = widget.backgroundColor ?? context.streamColorScheme.backgroundApp;
    return ColoredBox(color: effectiveBg, child: content);
  }
}
