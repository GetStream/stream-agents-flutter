import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'voice_tool_call_row.dart';

/// The tool calls of the agent's latest answer, displayed inside [VoiceView]: each call's status,
/// title and detail, with a timer that ticks while the agent works on it and its duration once it
/// ended. A call that waits for the person says what it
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
    final spacing = context.streamSpacing;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 132),
      child: SingleChildScrollView(
        child: DecoratedBox(
          decoration: ToolCallDefaults(context).containerDecoration,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: spacing.xs,
              children: [
                for (final call in toolCalls) VoiceToolCallRow(key: ValueKey(call.id), call: call),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
