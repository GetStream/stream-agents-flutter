import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import 'composer_attach_button.dart';
import 'composer_dictation_button.dart';
import 'composer_send_button.dart';
import 'message_composer.dart';

/// Builds the widget in one of [MessageComposer]'s slots from what the composer hands it.
///
/// It runs again whenever the composer's controller changes, so it can read `props.controller`
/// directly. That includes every keystroke, so keep it light: build widgets, and leave work such
/// as loading data to them. Return `null` to leave the slot empty.
typedef MessageComposerSlotBuilder<T extends MessageComposerComponentProps> =
    Widget? Function(BuildContext context, T props);

/// What a [MessageComposer] hands the widgets in its slots: its controller and the actions behind
/// its own buttons, so a slot's widget can read the composer and act on it as the default ones do.
///
/// The default widgets take these as they are, such as `MessageComposerAttachButton.fromProps` and
/// [MessageComposerSendButton].
class MessageComposerComponentProps {
  /// Creates a [MessageComposerComponentProps].
  const MessageComposerComponentProps({
    required this.controller,
    required this.onSendPressed,
    required this.onStopPressed,
    this.onPickAttachments,
    required this.dictation,
    this.focusNode,
    this.isEnabled = true,
    this.allowSendWhileGenerating = false,
  });

  /// The composer's text, photos and chosen chat option, and whether the agent is replying.
  final MessageComposerController controller;

  /// Sends what the composer holds and clears it. It doesn't check [canSend].
  final VoidCallback onSendPressed;

  /// Stops the reply the agent is writing.
  final VoidCallback onStopPressed;

  /// Picks the photos for the attach menu's Photos item in place of the system photo picker.
  final AIAttachmentPicker? onPickAttachments;

  /// The focus node of the composer's text field.
  final FocusNode? focusNode;

  /// The composer's dictation, which [MessageComposerDictationButton] starts and stops.
  final DictationController dictation;

  /// Whether the composer takes input, such as while its session can send.
  final bool isEnabled;

  /// Whether a message can be sent while the agent is replying, in which case the composer shows
  /// no stop button. The attach menu stays closed while the agent replies either way.
  final bool allowSendWhileGenerating;

  /// Whether the send button does something: the composer is enabled, the agent isn't replying,
  /// unless [allowSendWhileGenerating], and the composer holds text or a photo or is dictating.
  /// Sending while dictating stops the dictation, then sends what was heard, if anything.
  bool get canSend =>
      isEnabled &&
      (controller.hasContent || dictation.isDictating) &&
      (!controller.isGenerating || allowSendWhileGenerating);
}

/// What a [MessageComposer] hands the widget before its field.
class MessageComposerLeadingProps extends MessageComposerComponentProps {
  const MessageComposerLeadingProps._({
    required super.controller,
    required super.onSendPressed,
    required super.onStopPressed,
    required super.onPickAttachments,
    required super.focusNode,
    required super.dictation,
    required super.isEnabled,
    required super.allowSendWhileGenerating,
  });

  /// Creates a [MessageComposerLeadingProps] from [props].
  factory MessageComposerLeadingProps.from(MessageComposerComponentProps props) =>
      MessageComposerLeadingProps._(
        controller: props.controller,
        onSendPressed: props.onSendPressed,
        onStopPressed: props.onStopPressed,
        onPickAttachments: props.onPickAttachments,
        focusNode: props.focusNode,
        dictation: props.dictation,
        isEnabled: props.isEnabled,
        allowSendWhileGenerating: props.allowSendWhileGenerating,
      );
}

/// What a [MessageComposer] hands the widget after its field.
class MessageComposerTrailingProps extends MessageComposerComponentProps {
  const MessageComposerTrailingProps._({
    required super.controller,
    required super.onSendPressed,
    required super.onStopPressed,
    required super.onPickAttachments,
    required super.focusNode,
    required super.dictation,
    required super.isEnabled,
    required super.allowSendWhileGenerating,
  });

  /// Creates a [MessageComposerTrailingProps] from [props].
  factory MessageComposerTrailingProps.from(MessageComposerComponentProps props) =>
      MessageComposerTrailingProps._(
        controller: props.controller,
        onSendPressed: props.onSendPressed,
        onStopPressed: props.onStopPressed,
        onPickAttachments: props.onPickAttachments,
        focusNode: props.focusNode,
        dictation: props.dictation,
        isEnabled: props.isEnabled,
        allowSendWhileGenerating: props.allowSendWhileGenerating,
      );
}

/// What a [MessageComposer] hands the widget at the start of its field.
class MessageComposerInputLeadingProps extends MessageComposerComponentProps {
  const MessageComposerInputLeadingProps._({
    required super.controller,
    required super.onSendPressed,
    required super.onStopPressed,
    required super.onPickAttachments,
    required super.focusNode,
    required super.dictation,
    required super.isEnabled,
    required super.allowSendWhileGenerating,
  });

  /// Creates a [MessageComposerInputLeadingProps] from [props].
  factory MessageComposerInputLeadingProps.from(MessageComposerComponentProps props) =>
      MessageComposerInputLeadingProps._(
        controller: props.controller,
        onSendPressed: props.onSendPressed,
        onStopPressed: props.onStopPressed,
        onPickAttachments: props.onPickAttachments,
        focusNode: props.focusNode,
        dictation: props.dictation,
        isEnabled: props.isEnabled,
        allowSendWhileGenerating: props.allowSendWhileGenerating,
      );
}

/// What a [MessageComposer] hands the widget at the end of its field.
class MessageComposerInputTrailingProps extends MessageComposerComponentProps {
  const MessageComposerInputTrailingProps._({
    required super.controller,
    required super.onSendPressed,
    required super.onStopPressed,
    required super.onPickAttachments,
    required super.focusNode,
    required super.dictation,
    required super.isEnabled,
    required super.allowSendWhileGenerating,
  });

  /// Creates a [MessageComposerInputTrailingProps] from [props].
  factory MessageComposerInputTrailingProps.from(MessageComposerComponentProps props) =>
      MessageComposerInputTrailingProps._(
        controller: props.controller,
        onSendPressed: props.onSendPressed,
        onStopPressed: props.onStopPressed,
        onPickAttachments: props.onPickAttachments,
        focusNode: props.focusNode,
        dictation: props.dictation,
        isEnabled: props.isEnabled,
        allowSendWhileGenerating: props.allowSendWhileGenerating,
      );
}
