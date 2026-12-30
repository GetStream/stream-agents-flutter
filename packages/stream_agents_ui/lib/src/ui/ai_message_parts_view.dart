import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;
import 'ai_markdown_body.dart';
import 'ai_tool_call_view.dart';
import 'ai_translations.dart';
import 'streaming_reasoning_view.dart';
import 'tool_approval_card.dart';
import 'tool_authorization_card.dart';
import 'tool_calls_panel.dart';

/// Renders the ordered [MessagePart] steps (reasoning rounds, tool calls, inline approvals, and
/// connector authorizations) of an assistant reply.
class AIMessagePartsView extends StatelessWidget {
  /// Creates an [AIMessagePartsView].
  const AIMessagePartsView({
    super.key,
    required this.parts,
    this.canAsk = true,
    this.controller,
    this.reasoningText,
    this.showToolCalls,
    this.onTapLink,
    this.onApproveTool,
    this.onDeclineTool,
    this.onAuthorizeTool,
    this.onDeclineAuthorization,
  });

  /// Ordered AI steps to render.
  final List<MessagePart> parts;

  /// Whether the tool calls in [parts] may ask the person to allow them or to sign in
  /// ([AIMessage.canAsk]). When `false`, a waiting call shows as a row, with no card.
  final bool canAsk;

  /// Optional session controller used to resolve current user id, approval/authorization states,
  /// and direct decision/authorization callbacks.
  final AgentSessionController? controller;

  /// Optional resolver returning the full live reasoning text for a reasoning step.
  final String? Function(AIReasoningPart step)? reasoningText;

  /// Whether to show a row for each tool call. Defaults to [ShowToolCalls.of].
  ///
  /// Approvals and sign-ins show even when this is `false`, since only the person can answer them.
  final bool? showToolCalls;

  /// Optional link handler for links inside reasoning traces.
  final MarkdownTapLinkCallback? onTapLink;

  /// Optional explicit approval handler overriding [controller]'s `decideTool`.
  final ValueChanged<AIToolCallPart>? onApproveTool;

  /// Optional explicit decline handler overriding [controller]'s `decideTool`.
  final ValueChanged<AIToolCallPart>? onDeclineTool;

  /// Optional explicit sign-in handler overriding [controller]'s `connectTool` and
  /// `retryToolAuthorization`.
  final ValueChanged<AIToolCallPart>? onAuthorizeTool;

  /// Optional explicit decline-authorization handler overriding [controller]'s
  /// `declineToolAuthorization`.
  final ValueChanged<AIToolCallPart>? onDeclineAuthorization;

  @override
  Widget build(BuildContext context) {
    if (parts.isEmpty) return const SizedBox.shrink();

    final effectiveShowToolCalls = showToolCalls ?? ShowToolCalls.of(context);
    final userId = controller?.currentUserId;
    final children = <Widget>[];
    final seenIds = <String, int>{};

    for (final part in parts) {
      final count = (seenIds[part.id] ?? 0) + 1;
      seenIds[part.id] = count;
      final partKey = ValueKey<String>(count == 1 ? part.id : '${part.id}#$count');

      if (part.reasoning case final reasoning?) {
        children.add(
          StreamingReasoningView.part(
            reasoning,
            key: partKey,
            text: reasoningText?.call(reasoning),
            onTapLink: onTapLink,
          ),
        );
        continue;
      }

      if (part.toolCall case final call?) {
        if (canAsk && call.isAwaitingApproval(userId: userId)) {
          Widget buildApproval(AIToolApprovalState state) => ToolApprovalCard(
            approval: call.approval ?? const AIToolApproval(),
            toolName: _toolName(context, call),
            state: state,
            onApprove: () {
              if (onApproveTool case final cb?) {
                cb(call);
              } else if (controller case final ctrl?) {
                unawaited(ctrl.decideTool(call.id, allowed: true));
              }
            },
            onDecline: () {
              if (onDeclineTool case final cb?) {
                cb(call);
              } else if (controller case final ctrl?) {
                unawaited(ctrl.decideTool(call.id, allowed: false));
              }
            },
          );

          children.add(
            _ToolCallWithCard(
              key: partKey,
              call: call,
              controller: controller,
              showRow: effectiveShowToolCalls,
              card: controller != null
                  ? ValueListenableBuilder<Map<String, AIToolApprovalState>>(
                      valueListenable: controller!.toolApprovalStates,
                      builder: (_, states, _) =>
                          buildApproval(states[call.id] ?? const AIToolApprovalIdle()),
                    )
                  : buildApproval(const AIToolApprovalIdle()),
            ),
          );
          continue;
        }

        if (canAsk && call.isAwaitingAuthorization(userId: userId) && call.authorization != null) {
          final canConnect = onAuthorizeTool != null || (controller?.hasSignInHandler ?? false);
          final canDecline = onDeclineAuthorization != null || controller != null;
          Widget buildAuthorization(AIToolAuthorizationState state) => ToolAuthorizationCard(
            authorization: call.authorization!,
            state: state,
            onConnect: !canConnect
                ? null
                : () {
                    if (onAuthorizeTool case final cb?) {
                      cb(call);
                    } else if (controller case final ctrl?) {
                      unawaited(ctrl.connectTool(call.id, '${call.authorization!.launchUrl}'));
                    }
                  },
            onDecline: !canDecline
                ? null
                : () {
                    if (onDeclineAuthorization case final cb?) {
                      cb(call);
                    } else if (controller case final ctrl?) {
                      unawaited(ctrl.declineToolAuthorization(call.id));
                    }
                  },
          );

          children.add(
            _ToolCallWithCard(
              key: partKey,
              call: call,
              controller: controller,
              showRow: effectiveShowToolCalls,
              card: controller != null
                  ? ValueListenableBuilder<Map<String, AIToolAuthorizationState>>(
                      valueListenable: controller!.toolAuthorizationStates,
                      builder: (_, states, _) =>
                          buildAuthorization(states[call.id] ?? const AIToolAuthorizationIdle()),
                    )
                  : buildAuthorization(const AIToolAuthorizationIdle()),
            ),
          );
          continue;
        }

        final canRetryAuth =
            canAsk &&
            call.canRetryAuthorization(userId: userId) &&
            (onAuthorizeTool != null || (controller?.hasSignInHandler ?? false));
        if (effectiveShowToolCalls || canRetryAuth) {
          children.add(
            AIToolCallView(
              key: partKey,
              call: call,
              onRetryAuthorization: !canRetryAuth
                  ? null
                  : (retryCall) {
                      if (onAuthorizeTool case final cb?) {
                        cb(retryCall);
                      } else if (controller case final ctrl?) {
                        unawaited(ctrl.retryToolAuthorization(retryCall));
                      }
                    },
            ),
          );
        }
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: context.streamSpacing.md,
      children: children,
    );
  }
}

/// A [call] that waits for the person: its row, unless [showRow] is `false`, above the approval or
/// sign-in [card] that answers it.
class _ToolCallWithCard extends StatelessWidget {
  const _ToolCallWithCard({
    super.key,
    required this.call,
    required this.controller,
    required this.showRow,
    required this.card,
  });

  final AIToolCallPart call;
  final AgentSessionController? controller;
  final bool showRow;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: context.streamSpacing.xs,
      children: [
        if (showRow) _WaitingToolCallView(call: call, controller: controller),
        card,
      ],
    );
  }
}

/// The row of a [call] that waits for the person, with the time they have left to answer.
///
/// Only the router's own report of the call tells that time
/// ([AgentSessionController.activeToolCalls]), not the conversation's history.
class _WaitingToolCallView extends StatelessWidget {
  const _WaitingToolCallView({required this.call, required this.controller});

  final AIToolCallPart call;
  final AgentSessionController? controller;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller == null) return AIToolCallView(call: call);
    return ValueListenableBuilder<List<AIToolCallPart>>(
      valueListenable: controller.activeToolCalls,
      builder: (context, activeToolCalls, _) {
        final active = activeToolCalls.where((active) => active.id == call.id).firstOrNull;
        return AIToolCallView(
          call: call.copyWith(startedAt: active?.startedAt, timeout: active?.timeout),
        );
      },
    );
  }
}

/// What [call] is called on its approval card: the agent's title, or the tool's name in the app's
/// language, or `null` for neither.
String? _toolName(BuildContext context, AIToolCallPart call) {
  final name = call.displayTitleText ?? AITranslations.of(context).toolName(call.name).trim();
  return name.isEmpty ? null : name;
}
