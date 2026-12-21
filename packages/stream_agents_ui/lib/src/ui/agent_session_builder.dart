import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

/// Immutable point-in-time snapshot of an [AgentSessionController].
@immutable
final class AgentSessionSnapshot {
  /// Creates an [AgentSessionSnapshot].
  const AgentSessionSnapshot({
    required this.status,
    required this.messages,
    this.connection = const SessionConnectionReady(),
    @Deprecated('Use connection instead.') this.isOpening = false,
    @Deprecated("Use the controller's session?.isConnected.") this.isConnected = false,
    @Deprecated("Use the controller's session?.isConnected and session?.failure.")
    this.isReconnecting = false,
    @Deprecated('A question can be asked until the controller is closed.') this.canSend = true,
    @Deprecated("Use the controller's session?.id.") this.activeSessionId,
    @Deprecated('Use status, connection, or the session failure.') this.error,
    required this.pendingApprovals,
    this.pendingMessage,
    @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
    this.activity,
    this.hasOlderMessages = false,
    this.isLoadingOlderMessages = false,
    this.isOffline = false,
    this.activeToolCalls = const [],
    this.toolCallStartTimes = const {},
  });

  /// Captures the current state of [controller].
  factory AgentSessionSnapshot.fromController(AgentSessionController controller) =>
      AgentSessionSnapshot(
        status: controller.status.value,
        messages: controller.messages.value,
        pendingMessage: controller.pendingMessage.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        activity: controller.activity.value,
        hasOlderMessages: controller.hasOlderMessages.value,
        isLoadingOlderMessages: controller.isLoadingOlderMessages.value,
        connection: controller.connection.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        isOpening: controller.isOpening.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        isConnected: controller.isConnected.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        isReconnecting: controller.isReconnecting.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        canSend: controller.canSend,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        activeSessionId: controller.activeSessionId.value,
        // ignore: deprecated_member_use_from_same_package, filled while it is kept.
        error: controller.error.value,
        pendingApprovals: controller.pendingApprovals.value,
        isOffline: controller.isOffline.value,
        activeToolCalls: controller.activeToolCalls.value,
        toolCallStartTimes: controller.toolCallStartTimes.value,
      );

  /// What the agent is doing about the latest question.
  final ThinkingStatus status;

  /// Current conversation messages, oldest first.
  final List<AIMessage> messages;

  /// Optimistic user message waiting for the server/channel echo, or `null`.
  final AIPendingMessage? pendingMessage;

  /// Live activity reported by the agent while answering a turn, or `null`.
  @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
  final AIAgentActivity? activity;

  /// Whether older messages can be fetched via `loadOlderMessages`.
  final bool hasOlderMessages;

  /// Whether older messages are currently being loaded.
  final bool isLoadingOlderMessages;

  /// Where opening the session is ([AgentSessionController.connection]).
  final SessionConnectionState connection;

  /// Whether the session or its channel history is currently opening.
  @Deprecated('Use connection instead.')
  final bool isOpening;

  /// Whether the underlying session socket is connected.
  @Deprecated("Use the controller's session?.isConnected.")
  final bool isConnected;

  /// Whether the session socket dropped and is reconnecting.
  @Deprecated("Use the controller's session?.isConnected and session?.failure.")
  final bool isReconnecting;

  /// Whether the user can currently send a message.
  @Deprecated('A question can be asked until the controller is closed.')
  final bool canSend;

  /// Active session identifier, or `null` for an unused lazy session.
  @Deprecated("Use the controller's session?.id.")
  final String? activeSessionId;

  /// Current unified session error, or `null` when healthy.
  @Deprecated('Use status, connection, or the session failure.')
  final AgentsException? error;

  /// Tool approval requests currently waiting for a decision on this session.
  final List<ToolApprovalRequest> pendingApprovals;

  /// Whether the session currently reports an offline or unreachable network state.
  final bool isOffline;

  /// The tool calls of the answer the agent is working on ([AgentSessionController.activeToolCalls]).
  final List<AIToolCallPart> activeToolCalls;

  /// When those calls began ([AgentSessionController.toolCallStartTimes]).
  final Map<String, DateTime> toolCallStartTimes;

  /// Whether the conversation shows anything: a message, or a question waiting to be sent
  /// ([AgentSessionController.hasMessages]).
  bool get hasMessages => messages.isNotEmpty || pendingMessage != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AgentSessionSnapshot &&
          other.status == status &&
          listEquals(other.messages, messages) &&
          other.pendingMessage == pendingMessage &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.activity == activity &&
          other.hasOlderMessages == hasOlderMessages &&
          other.isLoadingOlderMessages == isLoadingOlderMessages &&
          other.connection == connection &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.isOpening == isOpening &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.isConnected == isConnected &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.isReconnecting == isReconnecting &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.canSend == canSend &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.activeSessionId == activeSessionId &&
          // ignore: deprecated_member_use_from_same_package, compared while it is kept.
          other.error == error &&
          listEquals(other.pendingApprovals, pendingApprovals) &&
          other.isOffline == isOffline &&
          listEquals(other.activeToolCalls, activeToolCalls) &&
          mapEquals(other.toolCallStartTimes, toolCallStartTimes);

  @override
  int get hashCode => Object.hash(
    status,
    Object.hashAll(messages),
    pendingMessage,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    activity,
    hasOlderMessages,
    isLoadingOlderMessages,
    connection,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    isOpening,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    isConnected,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    isReconnecting,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    canSend,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    activeSessionId,
    // ignore: deprecated_member_use_from_same_package, hashed while it is kept.
    error,
    Object.hashAll(pendingApprovals),
    isOffline,
    Object.hashAll(activeToolCalls),
    Object.hashAllUnordered(
      toolCallStartTimes.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );
}

/// Headless builder widget that observes an [AgentSessionController].
///
/// Rebuilds whenever [controller] notifies listeners, supplying an immutable [AgentSessionSnapshot]
/// to [builder]. Automatically re-subscribes if [controller] is replaced and detaches on disposal.
class AgentSessionBuilder extends StatefulWidget {
  /// Creates an [AgentSessionBuilder].
  const AgentSessionBuilder({
    super.key,
    required this.controller,
    required this.builder,
    this.child,
  });

  /// The session controller to observe.
  final AgentSessionController controller;

  /// Called with the latest [AgentSessionSnapshot] and optional static [child].
  final Widget Function(BuildContext context, AgentSessionSnapshot snapshot, Widget? child) builder;

  /// Optional static subtree passed through to [builder] unchanged across rebuilds.
  final Widget? child;

  @override
  State<AgentSessionBuilder> createState() => _AISessionBuilderState();
}

class _AISessionBuilderState extends State<AgentSessionBuilder> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleChanged);
  }

  @override
  void didUpdateWidget(AgentSessionBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_handleChanged);
      widget.controller.addListener(_handleChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleChanged);
    super.dispose();
  }

  void _handleChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, AgentSessionSnapshot.fromController(widget.controller), widget.child);
}
