import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'voice_translations.dart';

/// The tool calls of the agent's latest answer, displayed inside [VoiceView] as the chat's
/// [ToolCallsPanel] shows them: each call's status, title and detail, with a timer that ticks
/// while the agent works on it and its duration once it ended. A question the agent asked aloud
/// ([AIToolCallPart.isAskedAloud]) says to answer it. A few rows show at once, and more scroll, so
/// the indicator and the captions stay where they are. Shows nothing for no calls, and shows them
/// whatever an enclosing [ShowToolCalls] says, since that is the chat's.
class VoiceToolCalls extends StatelessWidget {
  /// Creates a [VoiceToolCalls] showing [toolCalls].
  const VoiceToolCalls({super.key, required this.toolCalls});

  /// The calls to show, such as [VoiceController.toolCalls].
  final List<AIToolCallPart> toolCalls;

  @override
  Widget build(BuildContext context) {
    if (toolCalls.isEmpty) return const SizedBox.shrink();
    final sayYesOrNo = VoiceTranslations.of(context).sayYesOrNo;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 132),
      child: SingleChildScrollView(
        child: ToolCallsPanel(
          toolCalls: [
            for (final call in toolCalls)
              if (call.isAskedAloud) call.copyWith(summary: sayYesOrNo) else call,
          ],
          showToolCalls: true,
          padding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
