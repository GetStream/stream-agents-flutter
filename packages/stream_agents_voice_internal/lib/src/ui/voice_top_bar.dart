import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_call_time.dart';
import 'voice_text_style.dart';
import 'voice_translations.dart';

/// The top of [VoiceView]: who the call is with, and under it how long the call has lasted, or that
/// it is still connecting.
class VoiceTopBar extends StatelessWidget {
  /// Creates a [VoiceTopBar] for [voice].
  const VoiceTopBar({super.key, required this.voice, this.title});

  /// The call.
  final VoiceController voice;

  /// Who the call is with. Defaults to [VoiceTranslations.assistant].
  final String? title;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final text = context.streamTextTheme;
    final spacing = context.streamSpacing;
    final translations = VoiceTranslations.of(context);
    final subtitleStyle = text.captionDefault
        .inColor(colors.textSecondary)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    Widget line(String value, TextStyle style) => Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );

    // The design sets the two lines closer on Android, in a header as tall.
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: spacing.sm + (isAndroid ? spacing.xxs : spacing.xxxs),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: isAndroid ? spacing.none : spacing.xxs,
        children: [
          Semantics(
            header: true,
            child: line(
              title ?? translations.assistant,
              text.headingSm.inColor(colors.textPrimary),
            ),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([voice.isStarting, voice.isJoined, voice.callStartedAt]),
            builder: (context, _) {
              if (voice.isJoined.value) {
                if (voice.callStartedAt.value case final startedAt?) {
                  return VoiceCallTime(
                    startedAt: startedAt,
                    textOf: translations.voiceChatLasting,
                    style: subtitleStyle,
                    textAlign: TextAlign.center,
                  );
                }
              } else if (voice.isStarting.value) {
                return line(translations.callConnecting, subtitleStyle);
              }
              return line(translations.voiceChat, subtitleStyle);
            },
          ),
        ],
      ),
    );
  }
}
