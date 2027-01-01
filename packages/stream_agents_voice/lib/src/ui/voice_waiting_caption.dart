// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/internal.dart' show isMotionReduced;
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice/src/state/state.dart';

import 'voice_text_style.dart';
import 'voice_translations.dart';

/// Says on a call that the agent put something in the chat, and opens it when tapped.
class VoiceWaitingCaption extends StatelessWidget {
  /// Creates a [VoiceWaitingCaption].
  const VoiceWaitingCaption({super.key, required this.onTap});

  /// Creates a [VoiceWaitingCaption] from what [VoiceView.waitingCaptionBuilder] is given.
  VoiceWaitingCaption.fromProps(VoiceWaitingCaptionProps props, {Key? key})
    : this(key: key, onTap: props.onTap);

  /// Opens the chat.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final icons = context.streamIcons;
    final spacing = context.streamSpacing;
    final translations = VoiceTranslations.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        liveRegion: true,
        onTapHint: translations.openChat,
        child: Material(
          color: colors.backgroundSurfaceSubtle,
          borderRadius: BorderRadius.all(context.streamRadius.xl),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
                child: Row(
                  spacing: spacing.xs,
                  children: [
                    Icon(icons.messageBubbleFill, size: 20, color: colors.accentPrimary),
                    Expanded(
                      child: Text(
                        translations.waitingInChat,
                        style: context.streamTextTheme.bodyEmphasis.inColor(colors.textPrimary),
                      ),
                    ),
                    Icon(icons.chevronRight, size: 20, color: colors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What [VoiceView.waitingCaptionBuilder] builds from.
///
/// [VoiceWaitingCaption.fromProps] takes it as it is.
@immutable
final class VoiceWaitingCaptionProps {
  /// Creates a [VoiceWaitingCaptionProps].
  const VoiceWaitingCaptionProps({required this.onTap});

  /// Tells the call that the person sees the chat ([VoiceController.chatOpened]), then opens it.
  final VoidCallback onTap;
}

/// The [VoiceWaitingCaption] of [voice]'s call while something waits in its chat, and no room
/// otherwise.
class VoiceWaitingLine extends StatelessWidget {
  /// Creates a [VoiceWaitingLine].
  const VoiceWaitingLine({super.key, required this.voice, required this.onOpenChat, this.builder});

  /// The call.
  final VoiceController voice;

  /// Opens the chat.
  final VoidCallback onOpenChat;

  /// Replaces the [VoiceWaitingCaption].
  final Widget Function(BuildContext context, VoiceWaitingCaptionProps props)? builder;

  VoiceWaitingCaptionProps get _props => VoiceWaitingCaptionProps(onTap: _open);

  void _open() {
    voice.chatOpened();
    onOpenChat();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: voice.hasWaitingInChat,
    builder: (context, isShown, _) => IgnorePointer(
      ignoring: !isShown,
      child: ExcludeSemantics(
        excluding: !isShown,
        child: ExcludeFocus(
          excluding: !isShown,
          child: TweenAnimationBuilder(
            tween: Tween<double>(end: isShown ? 1 : 0),
            duration: isMotionReduced(context) ? Duration.zero : const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            builder: (context, extent, _) => !isShown && extent == 0
                ? const SizedBox.shrink()
                : ClipRect(
                    clipBehavior: extent == 1 ? Clip.none : Clip.hardEdge,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      heightFactor: extent,
                      child: Opacity(
                        opacity: extent,
                        child: Padding(
                          padding: EdgeInsets.only(top: context.streamSpacing.xs),
                          child:
                              builder?.call(context, _props) ??
                              VoiceWaitingCaption.fromProps(_props),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}
