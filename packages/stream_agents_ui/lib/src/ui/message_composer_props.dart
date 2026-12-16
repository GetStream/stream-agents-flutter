import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import 'composer_attach_button.dart';
import 'composer_dictation_button.dart';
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
/// The default widgets take these as they are, such as [MessageComposerAttachButton.fromProps].
final class MessageComposerComponentProps {
  /// Creates a [MessageComposerComponentProps].
  const MessageComposerComponentProps({
    required this.controller,
    required this.onSendPressed,
    required this.onStopPressed,
    required this.focusNode,
    required this.dictation,
    this.onPickAttachments,
    this.enabled = true,
    this.allowSendWhileGenerating = false,
  });

  // The one place that copies the fields, so a field added later reaches every slot's props.
  MessageComposerComponentProps._from(MessageComposerComponentProps props)
    : controller = props.controller,
      onSendPressed = props.onSendPressed,
      onStopPressed = props.onStopPressed,
      focusNode = props.focusNode,
      dictation = props.dictation,
      onPickAttachments = props.onPickAttachments,
      enabled = props.enabled,
      allowSendWhileGenerating = props.allowSendWhileGenerating;

  /// The composer's text, photos and chosen chat option, and whether the agent is replying.
  final MessageComposerController controller;

  /// Sends what the composer holds and clears it, when [canSend].
  final VoidCallback onSendPressed;

  /// Stops the reply the agent is writing.
  final VoidCallback onStopPressed;

  /// The focus node of the composer's text field.
  final FocusNode focusNode;

  /// The composer's dictation, which [MessageComposerDictationButton] starts and stops.
  final DictationController dictation;

  /// Picks the photos for the attach menu's Photos item in place of the system photo picker.
  final AIAttachmentPicker? onPickAttachments;

  /// Whether the composer takes input, such as while its session can send.
  final bool enabled;

  /// Whether a message can be sent while the agent is replying, in which case the composer shows
  /// no stop button. The attach menu stays closed while the agent replies either way.
  final bool allowSendWhileGenerating;

  /// Whether the send button does something: the composer is enabled, the agent isn't replying,
  /// unless [allowSendWhileGenerating], it isn't transcribing a dictation, and it holds text or a
  /// photo or is dictating. Sending while dictating stops the dictation, waits for the last of
  /// what was heard, then sends it with the rest.
  bool get canSend =>
      enabled &&
      dictation.status != DictationStatus.transcribing &&
      (controller.hasContent || dictation.isDictating) &&
      (!controller.isGenerating || allowSendWhileGenerating);
}

/// What a [MessageComposer] hands the widget at the start of its field.
final class MessageComposerLeadingProps extends MessageComposerComponentProps {
  /// Creates a [MessageComposerLeadingProps] from [props].
  MessageComposerLeadingProps.from(super.props) : super._from();
}

/// What a [MessageComposer] hands the widget after its text, before the send button's place.
final class MessageComposerInputTrailingProps extends MessageComposerComponentProps {
  /// Creates a [MessageComposerInputTrailingProps] from [props].
  MessageComposerInputTrailingProps.from(super.props) : super._from();
}

/// What a [MessageComposer] hands the widget in its send button's place.
final class MessageComposerTrailingProps extends MessageComposerComponentProps {
  /// Creates a [MessageComposerTrailingProps] from [props].
  MessageComposerTrailingProps.from(super.props) : super._from();
}
