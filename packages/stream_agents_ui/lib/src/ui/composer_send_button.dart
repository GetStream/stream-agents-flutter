// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'composer_controls.dart';
import 'composer_theme.dart';
import 'contrast.dart';
import 'message_composer_props.dart';

/// The send button at the end of [MessageComposer]'s field, which turns into a stop button while
/// the agent replies.
///
/// It shows only when it does something: send once the composer holds text or a photo, stop
/// while the agent replies, and nothing otherwise. Its colors come from [ComposerThemeData].
class MessageComposerSendButton extends StatelessWidget {
  /// Creates a [MessageComposerSendButton] for the composer [props] describe.
  const MessageComposerSendButton({super.key, required this.props});

  /// The composer the button sends from and stops.
  final MessageComposerComponentProps props;

  @override
  Widget build(BuildContext context) {
    final theme = ComposerTheme.of(context);
    final colors = context.streamColorScheme;
    final background = theme.sendButtonBackgroundColor ?? colors.accentPrimary;
    final foreground =
        theme.sendButtonIconColor ??
        switch (theme.sendButtonBackgroundColor) {
          final custom? => contrastingForeground(custom),
          null => colors.textOnAccent,
        };

    return ListenableBuilder(
      listenable: props.controller,
      builder: (context, _) {
        final controller = props.controller;
        final isGenerating = controller.isGenerating && !props.allowSendWhileGenerating;
        final canSend =
            props.isEnabled &&
            controller.hasContent &&
            (!controller.isGenerating || props.allowSendWhileGenerating);
        return ComposerActionButton(
          isGenerating: isGenerating,
          canSend: canSend,
          color: background,
          foregroundColor: foreground,
          onSend: props.onSendPressed,
          onStop: props.onStopPressed,
        );
      },
    );
  }
}
