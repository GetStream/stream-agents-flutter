import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;

import 'voice_controls_theme.dart';

/// The colors of a call's buttons, from the [VoiceControlsTheme] over the design's.
({Color background, Color foreground, Color hangUpBackground, Color hangUpForeground})
callButtonColorsOf(BuildContext context) {
  final theme = VoiceControlsTheme.of(context);
  final colors = context.streamColorScheme;
  return (
    background: theme.backgroundColor ?? colors.backgroundSurface,
    foreground: theme.foregroundColor ?? colors.textPrimary,
    hangUpBackground: theme.endCallBackgroundColor ?? colors.accentError,
    hangUpForeground:
        theme.endCallForegroundColor ??
        switch (theme.endCallBackgroundColor) {
          // ignore: invalid_use_of_internal_member
          final background? => contrastingForeground(background),
          null => colors.textOnAccent,
        },
  );
}
