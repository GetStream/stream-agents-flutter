import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_camera_preview.dart';
import 'voice_text_style.dart';
import 'voice_tool_approval_card.dart';
import 'voice_tool_calls.dart';
import 'voice_translations.dart';

/// The middle of [VoiceView]: what the camera shows, the [visualizer], and under it the agent's UI,
/// its tools, a tool's question and what went wrong.
///
/// What the camera shows stays at the top, smaller on a low stage while there is something under
/// the [visualizer]. The rest is centered in the room under it: the [visualizer] shrinks to what
/// the rest leaves, and with more than fits, the rest scrolls and shows its end, where a question's
/// buttons are.
class VoiceStage extends StatelessWidget {
  /// Creates the [VoiceStage] of [voice].
  const VoiceStage({
    super.key,
    required this.voice,
    required this.visualizer,
    required this.onRetry,
    this.clearance = 0,
    this.ui,
    this.showCameraPreview = true,
    this.showApproval = true,
    this.isPermissionDenied = false,
    this.cameraPreviewBuilder,
    this.toolCallsBuilder,
    this.approvalBuilder,
    this.errorBuilder,
  });

  /// The call.
  final VoiceController voice;

  /// What shows the agent, such as a `VoiceIndicator`.
  final Widget visualizer;

  /// Starts the call again, for [errorBuilder] when the call failed.
  final VoidCallback onRetry;

  /// Room kept free at the bottom, which a long caption grows into.
  final double clearance;

  /// Draws the UI of the agent's latest reply.
  final AIUIHost? ui;

  /// Whether what the camera shows is on the stage.
  final bool showCameraPreview;

  /// Whether a tool's question is on the stage.
  final bool showApproval;

  /// Whether the person refused the microphone.
  final bool isPermissionDenied;

  /// Replaces the [VoiceCameraPreview].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? cameraPreviewBuilder;

  /// Replaces the [VoiceToolCalls].
  final Widget Function(BuildContext context, List<AIToolCallPart> toolCalls)? toolCallsBuilder;

  /// Replaces the [VoiceToolApprovalCard].
  final Widget Function(
    BuildContext context,
    ToolApprovalRequest request,
    AIToolApprovalState state,
  )?
  approvalBuilder;

  /// Replaces the texts that say why the call failed and why the camera is off.
  final Widget Function(BuildContext context, AgentsException error, VoidCallback retry)?
  errorBuilder;

  Widget _camera(BuildContext context) {
    final gap = context.streamSpacing.xl;
    if (cameraPreviewBuilder case final build?) {
      return VoiceBuilder(
        controller: voice,
        builder: (context, snapshot, _) => Padding(
          padding: EdgeInsets.only(bottom: snapshot.isCameraEnabled ? gap : 0),
          child: build(context, snapshot),
        ),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([voice.isCameraEnabled, voice.call]),
      builder: (context, _) {
        final isShown = voice.isCameraEnabled.value && voice.call.value != null;
        if (!isShown) return const SizedBox.shrink();
        return Container(
          height: 220,
          width: double.infinity,
          margin: EdgeInsets.only(bottom: gap),
          child: VoiceCameraPreview(voice: voice),
        );
      },
    );
  }

  Widget? _liveUI() {
    final host = ui;
    final turn = voice.liveUITurn.value;
    final turnUI = turn?.ui;
    if (host == null || turn == null || turnUI == null) return null;
    final document = uiPartFromTurnUI(turnUI);
    if (document == null) return null;
    final view = AIUIView(host: host, document: document, messageId: turn.id);
    if (!view.canShow) return null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: SingleChildScrollView(child: view),
    );
  }

  Widget? _toolCalls(BuildContext context) {
    final toolCalls = voice.toolCalls.value;
    if (toolCalls.isEmpty) return null;
    return toolCallsBuilder?.call(context, toolCalls) ?? VoiceToolCalls(toolCalls: toolCalls);
  }

  Widget? _approval(BuildContext context) {
    final request = voice.pendingApproval.value;
    if (!showApproval || request == null) return null;
    return approvalBuilder?.call(context, request, voice.approvalState.value) ??
        VoiceToolApprovalCard(voice: voice);
  }

  Widget? _error(BuildContext context) {
    final translations = VoiceTranslations.of(context);
    final String message;
    if (isPermissionDenied) {
      message = translations.microphonePermissionRequired;
    } else if (voice.failure.value case final failure?) {
      if (errorBuilder case final build?) return build(context, failure, onRetry);
      message = voiceFailureMessage(failure, translations);
    } else {
      return null;
    }
    return _errorText(context, message);
  }

  /// Why the camera is off, while the call goes on.
  Widget? _cameraError(BuildContext context) {
    final failure = voice.cameraFailure.value;
    if (failure == null) return null;
    if (errorBuilder case final build?) {
      return build(context, failure, () => unawaited(voice.setCameraEnabled(true)));
    }
    return _errorText(context, voiceFailureMessage(failure, VoiceTranslations.of(context)));
  }

  Widget _errorText(BuildContext context, String message) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: context.streamTextTheme.metadataDefault.inColor(context.streamColorScheme.accentError),
    ),
  );

  /// Room what the camera shows leaves for the details, enough for a question's buttons.
  static const _detailsRoom = 232.0;

  /// How tall a `VoiceIndicator` is laid out.
  static const _visualizer = 200.0;

  /// Room under which the [visualizer] is hidden rather than drawn as a dot.
  static const _leastVisualizer = 48.0;

  @override
  Widget build(BuildContext context) {
    final spacing = context.streamSpacing;
    return LayoutBuilder(
      builder: (context, stage) => ListenableBuilder(
        listenable: Listenable.merge([
          voice.liveUITurn,
          voice.toolCalls,
          voice.pendingApproval,
          voice.approvalState,
          voice.failure,
          voice.cameraFailure,
        ]),
        builder: (context, _) {
          final details = [
            ?_liveUI(),
            ?_toolCalls(context),
            ?_approval(context),
            ?_error(context),
            ?_cameraError(context),
          ];
          return Column(
            children: [
              if (showCameraPreview)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: details.isEmpty
                        ? stage.maxHeight
                        : math.max(0, stage.maxHeight - _detailsRoom),
                  ),
                  child: _camera(context),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) {
                    // Of a low room, most is for what is in it.
                    final padding = math.min(spacing.md + clearance, room.maxHeight / 5);
                    // The rest only centers the visualizer, which takes it when short of room.
                    final top = details.isEmpty ? padding : math.min(spacing.md, padding);
                    return Container(
                      constraints: BoxConstraints(
                        minWidth: room.hasBoundedWidth ? room.maxWidth : 0,
                      ),
                      padding: EdgeInsets.only(top: top, bottom: padding),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: LayoutBuilder(
                              // Scaled down rather than laid out smaller, which an app's own
                              // visualizer may not allow for.
                              builder: (context, left) => Visibility(
                                visible: details.isEmpty || left.maxHeight >= _leastVisualizer,
                                maintainState: true,
                                maintainAnimation: true,
                                maintainSize: true,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    top: (left.maxHeight - _visualizer).clamp(0, padding - top),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: room.maxWidth,
                                        maxHeight: room.maxHeight - 2 * padding,
                                      ),
                                      child: visualizer,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (details.isNotEmpty)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: room.maxHeight - top - padding,
                              ),
                              child: SingleChildScrollView(
                                reverse: true,
                                padding: EdgeInsets.only(top: spacing.xl),
                                child: Column(spacing: spacing.sm, children: details),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
