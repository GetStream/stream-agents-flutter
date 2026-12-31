import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:stream_agents_ui/internal.dart' show StreamButton, StreamButtonThemeStyle;
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice_internal/src/rtc/rtc.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'call_button_colors.dart';
import 'voice_call_time.dart';
import 'voice_controls_theme.dart';
import 'voice_hang_up.dart';
import 'voice_indicator.dart';
import 'voice_text_style.dart';
import 'voice_translations.dart';

/// The call while the person is in the chat: how long it has lasted, mute and hang up. A tap on it
/// goes back to the call's screen.
///
/// It shows while the call of [voice] connects or is on, and takes no room otherwise. Put it over
/// the conversation, such as in `AgentSessionView.topBarBuilder`, and hide it with [isVisible]
/// while the call's screen is open:
///
/// ```dart
/// AgentSessionView(
///   controller: session,
///   topBarBuilder: (context, snapshot) => VoiceCallBar(
///     voice: session.voice,
///     isVisible: !isCallScreenOpen,
///     onOpenCall: openCallScreen,
///   ),
/// )
/// ```
///
/// Its hang-up button declines a tool's pending question, then leaves the call. Its buttons take the
/// colors of the [VoiceControlsTheme].
class VoiceCallBar extends StatefulWidget {
  /// Creates a [VoiceCallBar] for the call of [voice].
  const VoiceCallBar({
    super.key,
    required this.voice,
    this.isVisible = true,
    required this.onOpenCall,
    this.margin,
  });

  /// The call.
  final VoiceController voice;

  /// Whether the bar shows while there is a call: `false` while the call's screen is open. Defaults
  /// to `true`.
  final bool isVisible;

  /// Called when the bar is tapped, to show the call's screen again.
  final VoidCallback onOpenCall;

  /// The room around the bar, which opens and closes with it. Defaults to 16 on either side.
  final EdgeInsetsGeometry? margin;

  @override
  State<VoiceCallBar> createState() => _VoiceCallBarState();
}

class _VoiceCallBarState extends State<VoiceCallBar> with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: _isShown ? 1 : 0,
  );

  // Fast at first, so that a tap on hang up is answered at once.
  late final Animation<double> _extent = _shown.drive(CurveTween(curve: Curves.easeInCubic));

  late final _presence = ValueNotifier(widget.voice.presence.value);

  // What the bar goes on showing as it closes, once the call is over.
  late ({DateTime? startedAt, bool isMuted}) _call = _callNow;

  bool get _isShown =>
      widget.isVisible && (widget.voice.isStarting.value || widget.voice.isJoined.value);

  ({DateTime? startedAt, bool isMuted}) get _callNow =>
      (startedAt: widget.voice.callStartedAt.value, isMuted: widget.voice.isMuted.value);

  @override
  void initState() {
    super.initState();
    _follow(widget.voice);
  }

  @override
  void didUpdateWidget(VoiceCallBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.voice, widget.voice)) {
      _unfollow(oldWidget.voice);
      _follow(widget.voice);
      _presence.value = widget.voice.presence.value;
    }
    _update();
  }

  @override
  void dispose() {
    _unfollow(widget.voice);
    _shown.dispose();
    _presence.dispose();
    super.dispose();
  }

  void _follow(VoiceController voice) {
    voice.isStarting.addListener(_onCallChanged);
    voice.isJoined.addListener(_onCallChanged);
    voice.callStartedAt.addListener(_onCallChanged);
    voice.isMuted.addListener(_onCallChanged);
    voice.presence.addListener(_onPresenceChanged);
  }

  void _unfollow(VoiceController voice) {
    voice.isStarting.removeListener(_onCallChanged);
    voice.isJoined.removeListener(_onCallChanged);
    voice.callStartedAt.removeListener(_onCallChanged);
    voice.isMuted.removeListener(_onCallChanged);
    voice.presence.removeListener(_onPresenceChanged);
  }

  // A screen that hangs up as it is disposed changes the call while the tree is locked.
  void _unlocked(VoidCallback change) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) change();
      });
    } else {
      change();
    }
  }

  void _onCallChanged() => _unlocked(() => setState(_update));

  void _onPresenceChanged() => _unlocked(() => _presence.value = widget.voice.presence.value);

  void _update() {
    if (_isShown) {
      _call = _callNow;
      _shown.value = 1;
    } else if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _shown.value = 0;
    } else {
      _shown.reverse();
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _extent,
    builder: (context, bar) => _shown.isDismissed
        ? const SizedBox(width: double.infinity)
        : ClipRect(
            clipBehavior: _shown.isCompleted ? Clip.none : Clip.hardEdge,
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: _extent.value,
              child: Opacity(opacity: _extent.value, child: bar),
            ),
          ),
    child: ExcludeSemantics(
      excluding: !_isShown,
      child: IgnorePointer(ignoring: !_isShown, child: _buildBar(context)),
    ),
  );

  Widget _buildBar(BuildContext context) {
    final voice = widget.voice;
    final colors = context.streamColorScheme;
    final spacing = context.streamSpacing;
    final translations = VoiceTranslations.of(context);
    final buttons = callButtonColorsOf(context);
    final (:startedAt, :isMuted) = _call;

    final icons = context.streamIcons;
    return Padding(
      padding: widget.margin ?? EdgeInsets.symmetric(horizontal: spacing.md),
      child: Material(
        color: colors.backgroundSurfaceSubtle,
        borderRadius: BorderRadius.all(context.streamRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.all(spacing.xxs),
          child: Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    button: true,
                    onTapHint: translations.returnToCall,
                    child: InkWell(
                      onTap: widget.onOpenCall,
                      borderRadius: BorderRadius.all(context.streamRadius.lg),
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(start: spacing.xs),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            spacing: spacing.sm,
                            children: [
                              ExcludeSemantics(child: _Glow(presence: _presence)),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      translations.inVoiceCall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.streamTextTheme.captionEmphasis.inColor(
                                        colors.textPrimary,
                                      ),
                                    ),
                                    _CallStatus(startedAt: startedAt, isMuted: isMuted),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _BarButton(
                icon: isMuted ? icons.voiceOffFill : icons.voiceFill,
                tooltip: isMuted ? translations.unmute : translations.mute,
                backgroundColor: isMuted ? colors.backgroundInverse : buttons.background,
                foregroundColor: isMuted ? colors.textOnInverse : buttons.foreground,
                isSelected: isMuted,
                onPressed: () => unawaited(voice.toggleMute()),
              ),
              _BarButton(
                icon: icons.phoneDownFill,
                tooltip: translations.hangUp,
                backgroundColor: buttons.hangUpBackground,
                foregroundColor: buttons.hangUpForeground,
                onPressed: () => hangUpCall(voice),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the bar's buttons, 40 wide in a tap target of 48.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    this.isSelected,
  });

  final IconData icon;
  final String tooltip;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;
  final bool? isSelected;

  @override
  Widget build(BuildContext context) => StreamButton.icon(
    icon: Icon(icon),
    style: .secondary,
    tooltip: tooltip,
    isSelected: isSelected,
    onPressed: onPressed,
    themeStyle: StreamButtonThemeStyle(
      backgroundColor: WidgetStatePropertyAll(backgroundColor),
      foregroundColor: WidgetStatePropertyAll(foregroundColor),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
  );
}

/// The call's glow at the size of the bar, moving with whoever talks.
class _Glow extends StatelessWidget {
  const _Glow({required this.presence});

  final ValueListenable<VoicePresence> presence;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: presence,
    builder: (context, presence, _) => VoiceIndicator(
      state: presence.agentState,
      audioLevel: presence.audioLevel,
      showStatusLabel: false,
      // Laid out in 40, clear of the canvas around it.
      size: 64,
    ),
  );
}

/// How long the call has lasted and whether it is muted, or that it is still connecting.
class _CallStatus extends StatelessWidget {
  const _CallStatus({required this.startedAt, required this.isMuted});

  final DateTime? startedAt;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final translations = VoiceTranslations.of(context);
    final style = context.streamTextTheme.metadataDefault
        .inColor(context.streamColorScheme.textSecondary)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return switch (startedAt) {
      final startedAt? => VoiceCallTime(
        startedAt: startedAt,
        textOf: (time) => isMuted ? translations.mutedLasting(time) : time,
        style: style,
      ),
      null => Text(
        translations.callConnecting,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    };
  }
}
