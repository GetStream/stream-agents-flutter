import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:stream_agents_voice_internal/src/rtc/rtc.dart';
import 'package:stream_agents_voice_internal/src/state/state.dart';

import 'voice_captions_theme.dart';
import 'voice_text_style.dart';
import 'voice_translations.dart';

/// What the captions' band of a call says.
@immutable
class VoiceCaptionLine {
  /// Creates a line that says [text].
  const VoiceCaptionLine(this.text, {this.isUser, this.isSecondary = false});

  /// What [voice]'s call says now, or null when it says nothing: that it connects, the words being
  /// said, that the microphone is off, or else what the agent is doing.
  ///
  /// The words come before the microphone, since an answer under way goes on while it is off.
  static VoiceCaptionLine? of(VoiceController voice, VoiceTranslations translations) {
    final presence = voice.presence.value;
    if (presence.agentState == VoiceAgentState.connecting) {
      return VoiceCaptionLine(translations.callConnecting);
    }
    if (voice.caption.value case final caption?
        when caption.isVisible && caption.text.trim().isNotEmpty) {
      return VoiceCaptionLine(caption.text.trim(), isUser: caption.isUser);
    }
    if (!voice.isJoined.value || presence.isOver) return null;
    if (voice.isMuted.value) {
      return VoiceCaptionLine(translations.youAreMuted, isSecondary: true);
    }
    return switch (presence.agentState) {
      VoiceAgentState.idle => VoiceCaptionLine(translations.ready),
      VoiceAgentState.listening => VoiceCaptionLine(translations.callListening),
      VoiceAgentState.thinking when presence.activeSkills.isNotEmpty => VoiceCaptionLine(
        translations.callWorkingOn(presence.activeSkills),
      ),
      VoiceAgentState.thinking => VoiceCaptionLine(translations.callThinking),
      // The words follow the voice at once.
      VoiceAgentState.speaking || VoiceAgentState.connecting => null,
    };
  }

  /// The words.
  final String text;

  /// Whether the person said [text] rather than the agent, or null when nobody did.
  final bool? isUser;

  /// Whether [text] is shown dimmed.
  final bool isSecondary;

  @override
  bool operator ==(Object other) =>
      other is VoiceCaptionLine &&
      other.text == text &&
      other.isUser == isUser &&
      other.isSecondary == isSecondary;

  @override
  int get hashCode => Object.hash(text, isUser, isSecondary);

  /// Style of the captions: the app's own ([override], then the theme's) over the default.
  static TextStyle styleOf(BuildContext context, {TextStyle? override, bool isSecondary = false}) {
    final colors = context.streamColorScheme;
    return context.streamTextTheme.bodyDefault
        .inColor(isSecondary ? colors.textSecondary : colors.textPrimary)
        .merge(VoiceCaptionsTheme.of(context).textStyle)
        .merge(override);
  }

  /// How tall one line of [style] is at the person's text size.
  static double heightOf(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final height = painter.preferredLineHeight;
    painter.dispose();
    return height;
  }
}
