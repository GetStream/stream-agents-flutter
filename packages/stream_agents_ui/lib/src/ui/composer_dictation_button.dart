import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart';

import 'ai_translations.dart';
import 'composer_theme.dart';
import 'message_composer.dart';
import 'message_composer_props.dart';

/// The microphone button that dictates into [MessageComposer]'s text with the device's speech
/// recognizer, and stops the dictation while it runs.
///
/// [MessageComposer] shows one in its field, before the send button. To put it elsewhere, build
/// one in a slot and set [MessageComposer.enableVoiceDictation] to `false` so the field shows
/// none:
///
/// ```dart
/// MessageComposer(
///   session: session,
///   enableVoiceDictation: false,
///   trailingBuilder: (context, props) => MessageComposerDictationButton.fromProps(props),
/// )
/// ```
///
/// It recognizes the device's language, or its [locale]'s, and stops after a pause of
/// [silenceTimeout]. To set either, build it in a slot with them, and set
/// [MessageComposer.enableVoiceDictation] to `false`.
///
/// The first dictation asks for the microphone and speech recognition. The app declares why in
/// `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` on iOS and macOS, and
/// `RECORD_AUDIO` on Android.
class MessageComposerDictationButton extends StatelessWidget {
  /// Creates a [MessageComposerDictationButton] that starts and stops [dictation].
  const MessageComposerDictationButton({
    super.key,
    required this.dictation,
    this.enabled = true,
    this.locale,
    this.silenceTimeout,
  });

  /// Creates a [MessageComposerDictationButton] for the composer [props] describe, as
  /// [MessageComposer] does for its field.
  MessageComposerDictationButton.fromProps(
    MessageComposerComponentProps props, {
    Key? key,
    Locale? locale,
    Duration? silenceTimeout,
  }) : this(
         key: key,
         dictation: props.dictation,
         enabled: props.isEnabled,
         locale: locale,
         silenceTimeout: silenceTimeout,
       );

  /// The dictation the button starts and stops.
  final DictationController dictation;

  /// Whether the button starts a dictation. It always stops a running one.
  final bool enabled;

  /// The language to recognize, or `null` for the device's.
  final Locale? locale;

  /// How long a pause in what is heard ends the dictation, or `null` for the platform's default:
  /// three seconds on iOS and macOS, and the recognizer's own end of speech on Android.
  final Duration? silenceTimeout;

  @override
  Widget build(BuildContext context) {
    final translations = AITranslations.of(context);
    final colors = context.streamColorScheme;
    final iconColor = ComposerTheme.of(context).iconColor ?? colors.textPrimary;
    return ListenableBuilder(
      listenable: dictation,
      builder: (context, _) {
        if (dictation.isDictating) {
          return StreamButton.icon(
            icon: Icon(context.streamIcons.recordingStopFill),
            style: .secondary,
            size: .small,
            tooltip: translations.stopDictation,
            onPressed: () => unawaited(dictation.stop()),
          );
        }
        final canStart = enabled && dictation.isAvailable && !dictation.isStarting;
        return StreamButton.icon(
          icon: Icon(context.streamIcons.voice),
          style: .secondary,
          type: .ghost,
          size: .small,
          tooltip: translations.startDictation,
          onPressed: canStart
              ? () => unawaited(dictation.start(locale: locale, silenceTimeout: silenceTimeout))
              : null,
          themeStyle: StreamButtonThemeStyle(
            foregroundColor: .resolveWith(
              (states) => states.contains(WidgetState.disabled) ? colors.textDisabled : iconColor,
            ),
          ),
        );
      },
    );
  }
}
