// Sibling Flutter package bridging internal hooks in stream_agents_ui.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'voice_translations.dart';

/// The tool calls of the agent's latest answer, displayed inside [VoiceView] in the rows of the
/// chat's [ToolCallsPanel]: each call's status, title and detail, with a timer that ticks while the
/// agent works on it and its duration once it ended. A call that waits for the person says what it
/// waits for, or to say yes or no when the agent asked aloud ([AIToolCallPart.isAskedAloud]). A few
/// rows show at once, and more scroll, so that they leave room for the indicator. Shows nothing for
/// no calls, and shows them whatever an enclosing [ShowToolCalls] says, since that is the chat's.
class VoiceToolCalls extends StatelessWidget {
  /// Creates a [VoiceToolCalls] showing [toolCalls].
  const VoiceToolCalls({super.key, required this.toolCalls});

  /// The calls to show, such as [VoiceController.toolCalls].
  final List<AIToolCallPart> toolCalls;

  @override
  Widget build(BuildContext context) {
    if (toolCalls.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 132),
      child: SingleChildScrollView(
        child: ToolCallsPanel.onCall(
          toolCalls: toolCalls,
          askedAloudText: VoiceTranslations.of(context).sayYesOrNo,
        ),
      ),
    );
  }
}
