import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart' show StandardMessageCodec;
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice_internal/src/rtc/rtc.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_builder.dart';
import 'voice_captions_theme.dart';
import 'voice_controls_theme.dart';
import 'voice_translations.dart';

/// Displays the local camera preview for an active [VoiceController] call, or for the call of a
/// [VoiceSession] with [VoiceCameraPreview.fromSession].
class VoiceCameraPreview extends StatelessWidget {
  /// Creates an [VoiceCameraPreview] bound to [voice].
  const VoiceCameraPreview({
    super.key,
    required VoiceController this.voice,
    this.borderRadius,
    this.fit,
    this.placeholder,
    this.overlayBuilder,
    this.showFlipButton = true,
  }) : session = null;

  /// Creates a [VoiceCameraPreview] of the camera of [session], for an app that has no
  /// [VoiceController].
  ///
  /// It has no `overlayBuilder`, whose [VoiceSnapshot] only a controller gives: put the preview in
  /// a [Stack] instead.
  const VoiceCameraPreview.fromSession(
    VoiceSession this.session, {
    super.key,
    this.borderRadius,
    this.fit,
    this.placeholder,
    this.showFlipButton = true,
  }) : voice = null,
       overlayBuilder = null;

  /// The voice controller whose local video feed is displayed, or null for a preview made with
  /// [VoiceCameraPreview.fromSession].
  final VoiceController? voice;

  /// The voice session whose local video feed is displayed, or null for a preview bound to
  /// [voice].
  final VoiceSession? session;

  /// Corner radius clipping applied around the preview surface. Defaults to `16`.
  final BorderRadiusGeometry? borderRadius;

  /// How the camera's picture fits within the preview bounds. Defaults to [BoxFit.cover].
  ///
  /// iOS has [BoxFit.cover], [BoxFit.contain] and [BoxFit.fill], and takes the nearest of them for
  /// another.
  final BoxFit? fit;

  /// Widget shown before the call is joined, and while the camera is off or coming on.
  final Widget? placeholder;

  /// Optional custom overlay placed above the live video feed inside a [Stack].
  final Widget Function(BuildContext context, VoiceSnapshot snapshot)? overlayBuilder;

  /// Whether to show a default flip-camera button overlay when [overlayBuilder] is `null`.
  final bool showFlipButton;

  @override
  Widget build(BuildContext context) {
    final resolvedRadius = borderRadius ?? BorderRadius.circular(16);
    final colors = context.streamColorScheme;

    Widget buildFeed(
      BuildContext context, {
      required bool isCameraEnabled,
      required VoiceSession? session,
      required Widget? overlay,
    }) {
      if (!isCameraEnabled || session == null) {
        return placeholder ?? const SizedBox.shrink();
      }
      return Semantics(
        label: VoiceTranslations.of(context).cameraPreview,
        child: ClipRRect(
          borderRadius: resolvedRadius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _CameraPicture(
                session: session,
                fit: fit ?? BoxFit.cover,
                placeholder:
                    placeholder ??
                    ColoredBox(
                      color:
                          VoiceControlsTheme.of(context).backgroundColor ??
                          colors.backgroundSurface,
                    ),
              ),
              ?overlay,
            ],
          ),
        ),
      );
    }

    final voice = this.voice;
    if (overlayBuilder case final buildOverlay? when voice != null) {
      return VoiceBuilder(
        controller: voice,
        builder: (context, snapshot, _) => buildFeed(
          context,
          isCameraEnabled: snapshot.isCameraEnabled,
          session: voice.voiceSession,
          overlay: buildOverlay(context, snapshot),
        ),
      );
    }

    final session = this.session;
    final defaultOverlay = showFlipButton
        ? Positioned(
            top: 8,
            right: 8,
            child: Material(
              color:
                  VoiceCaptionsTheme.of(context).backgroundColor ??
                  colors.backgroundOverlayDarkStrong,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: IconButton(
                tooltip: VoiceTranslations.of(context).switchCamera,
                icon: Icon(
                  context.streamIcons.cameraFlipFill,
                  color: colors.textOnAccent,
                  size: 20,
                ),
                onPressed: () => unawaited(voice?.switchCamera() ?? session?.switchCamera()),
              ),
            ),
          )
        : null;

    if (voice == null) {
      return _CameraOfSession(
        session: session!,
        builder: (context, isCameraEnabled) => buildFeed(
          context,
          isCameraEnabled: isCameraEnabled,
          session: session,
          overlay: defaultOverlay,
        ),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([voice.isCameraEnabled, voice.call]),
      builder: (context, _) => buildFeed(
        context,
        isCameraEnabled: voice.isCameraEnabled.value,
        session: voice.voiceSession,
        overlay: defaultOverlay,
      ),
    );
  }
}

/// Builds again as the camera of [session] goes on and off.
class _CameraOfSession extends StatefulWidget {
  const _CameraOfSession({required this.session, required this.builder});

  final VoiceSession session;
  final Widget Function(BuildContext context, bool isCameraEnabled) builder;

  @override
  State<_CameraOfSession> createState() => _CameraOfSessionState();
}

class _CameraOfSessionState extends State<_CameraOfSession> {
  late bool _isCameraEnabled;
  late StreamSubscription<bool> _changes;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(_CameraOfSession oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      unawaited(_changes.cancel());
      _follow();
    }
  }

  void _follow() {
    final isCameraEnabled = widget.session.isCameraEnabled;
    _isCameraEnabled = isCameraEnabled.value;
    _changes = isCameraEnabled.stream.listen((next) {
      if (next != _isCameraEnabled) {
        setState(() => _isCameraEnabled = next);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _isCameraEnabled);
}

/// What the camera of [session] shows, upright.
class _CameraPicture extends StatelessWidget {
  const _CameraPicture({required this.session, required this.fit, required this.placeholder});

  final VoiceSession session;
  final BoxFit fit;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: session.cameraPreview,
      builder: (context, preview, _) {
        if (preview == null) {
          return placeholder;
        }
        final texture = preview.texture;
        if (texture == null) {
          // It takes how it fits once, when it is made.
          return UiKitView(
            key: ValueKey(fit),
            viewType: preview.viewType,
            creationParams: fit.name,
            creationParamsCodec: const StandardMessageCodec(),
            hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          );
        }
        return ClipRect(
          child: FittedBox(
            fit: fit,
            clipBehavior: Clip.hardEdge,
            child: Transform.flip(
              flipX: preview.mirrored,
              child: RotatedBox(
                quarterTurns: preview.turns,
                child: SizedBox.fromSize(
                  size: preview.size,
                  child: Texture(textureId: texture),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
