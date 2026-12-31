import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart'
    show Conversation, Responding, ToolCallState, ToolCallStatus, ToolCallStep, TurnUI, Working;

import 'part_issues.dart';

/// What kind of step an [MessagePart] is, such as `ai_reasoning` or `ai_tool_call`.
extension type const MessagePartKind(String _) implements String {
  /// A round of the model's reasoning (`ai_reasoning`).
  static const reasoning = MessagePartKind('ai_reasoning');

  /// A tool the agent called (`ai_tool_call`).
  static const toolCall = MessagePartKind('ai_tool_call');

  /// The interactive UI the agent wrote for the reply (`ai_ui`).
  static const ui = MessagePartKind('ai_ui');
}

/// The format a reply's interactive UI is written in: [openUI], [a2ui], or another a renderer
/// reads.
extension type const AIUIFormat(String _) implements String {
  /// OpenUI Lang.
  static const openUI = AIUIFormat('openui');

  /// A2UI.
  static const a2ui = AIUIFormat('a2ui');
}

/// The interactive UI the agent wrote for a reply: an `AIMessage`'s [MessagePart.ui].
@immutable
final class AIUIPart {
  /// Creates an [AIUIPart].
  const AIUIPart({
    required this.format,
    required this.content,
    this.isStreaming = false,
    this.version,
  });

  /// The format it is written in, such as [AIUIFormat.openUI] or [AIUIFormat.a2ui].
  final AIUIFormat format;

  /// The UI as the agent wrote it: an OpenUI program, or A2UI messages as JSON.
  final String content;

  /// Whether the agent is still writing it.
  final bool isStreaming;

  /// The format's version, when the agent named one.
  final String? version;

  Map<String, Object?> get _fields => {
    'v': _uiSupportedVersion,
    'format': format,
    'status': isStreaming ? 'streaming' : 'complete',
    'content': content,
    'version': ?version,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIUIPart &&
          other.format == format &&
          other.content == content &&
          other.isStreaming == isStreaming &&
          other.version == version;

  @override
  int get hashCode => Object.hash(format, content, isStreaming, version);

  @override
  String toString() =>
      'AIUIPart(format: $format, version: $version, isStreaming: $isStreaming, '
      '${content.length} chars)';
}

// The custom data key a message carries its interactive UI under.
const _uiCustomDataKey = 'ai_ui';

// The newest `v` of a message's `ai_ui` this SDK reads.
const _uiSupportedVersion = 1;

/// The UI of a turn, or `null` when it names no format or has nothing in it.
///
/// Exported from `internal.dart` for the voice views.
AIUIPart? uiPartFromTurnUI(TurnUI ui) => uiPartFromCustomData({_uiCustomDataKey: ui.customData});

/// The UI a message carries in its [customData] (`ai_ui`), or `null` for none this SDK reads or
/// one with nothing in it yet. A program's text is the content as it is; JSON is the content as
/// JSON text.
AIUIPart? uiPartFromCustomData(Map<String, Object?> customData) {
  final raw = customData[_uiCustomDataKey];
  if (raw == null) return null;
  final fields = deepUnmodifiableJson(raw);
  if (fields is! Map<String, Object?>) {
    reportPartIssueOnce('ai_ui: ignored, expected an object but got ${raw.runtimeType}.');
    return null;
  }
  final format = fields['format'];
  if (format is! String || format.trim().isEmpty) {
    reportPartIssueOnce('ai_ui: ignored, it names no `format` (got "$format").');
    return null;
  }
  final value = fields['content'];
  if (value == null) return null;
  // A field newer than this SDK can lay its UI out differently.
  if (fields['v'] case final num v when v > _uiSupportedVersion) {
    reportPartIssueOnce(
      'ai_ui: ignored `v` $v, newer than the $_uiSupportedVersion this SDK reads.',
    );
    return null;
  }
  final String content;
  if (value is String) {
    content = value;
  } else {
    try {
      content = jsonEncode(value);
      // ignore: avoid_catching_errors, jsonEncode reports a value that isn't JSON this way.
    } on JsonUnsupportedObjectError {
      reportPartIssueOnce('ai_ui: ignored `content`, a ${value.runtimeType} that is not JSON.');
      return null;
    }
  }
  if (content.trim().isEmpty) return null;
  final status = fields['status'];
  final version = fields['version'];
  return AIUIPart(
    format: AIUIFormat(format),
    content: content,
    isStreaming: status is String && status.toLowerCase() == 'streaming',
    version: version is String && version.trim().isNotEmpty ? version : null,
  );
}

/// Where a round of reasoning is — the `status` of an `ai_reasoning` step.
extension type const AIReasoningStatus(String _) implements String {
  /// The model is still thinking.
  static const streaming = AIReasoningStatus('streaming');

  /// The round of reasoning has finished.
  static const completed = AIReasoningStatus('completed');
}

/// A round of the model's reasoning — the typed view of an `ai_reasoning` step.
@immutable
final class AIReasoningPart {
  /// Creates an [AIReasoningPart].
  const AIReasoningPart({
    required this.id,
    this.status = AIReasoningStatus.completed,
    this.summary,
    this.preview,
    this.durationMs,
  });

  /// Reads an `ai_reasoning` payload leniently without throwing on missing or wrong-typed fields.
  factory AIReasoningPart.fromJson(Map<String, Object?> json, {required String id}) {
    final fields = _PartFields(json);
    return AIReasoningPart(
      id: id,
      status: switch (fields.string('status')) {
        final status? => AIReasoningStatus(status),
        null => AIReasoningStatus.completed,
      },
      summary: fields.string('summary'),
      preview: fields.string('preview'),
      durationMs: fields.count('duration_ms'),
    );
  }

  /// The step's stable identity.
  final String id;

  /// Where the round is. Defaults to [AIReasoningStatus.completed].
  final AIReasoningStatus status;

  /// A one-line summary of the reasoning once done.
  final String? summary;

  /// A capped excerpt: the latest thoughts while streaming, or the opening once done.
  final String? preview;

  /// How long the round took, in milliseconds.
  final int? durationMs;

  /// [durationMs] as a [Duration].
  Duration? get duration => durationMs == null ? null : Duration(milliseconds: durationMs!);

  /// Whether the model is still thinking.
  bool get isStreaming => status == AIReasoningStatus.streaming;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIReasoningPart &&
          other.id == id &&
          other.status == status &&
          other.summary == summary &&
          other.preview == preview &&
          other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(id, status, summary, preview, durationMs);

  @override
  String toString() =>
      'AIReasoningPart(id: $id, status: $status, summary: $summary, durationMs: $durationMs)';
}

/// Lifecycle status of an `ai_tool_call` step.
extension type const AIToolCallStatus(String _) implements String {
  /// The call is running.
  static const running = AIToolCallStatus('running');

  /// Waiting for the targeted user to allow or decline the call.
  static const awaitingApproval = AIToolCallStatus('awaiting_approval');

  /// Waiting for the targeted user to sign in at an external provider.
  static const awaitingAuthorization = AIToolCallStatus('awaiting_authorization');

  /// Waiting for the targeted client device to execute the tool.
  static const awaitingClient = AIToolCallStatus('awaiting_client');

  /// The call finished and produced a result.
  static const completed = AIToolCallStatus('completed');

  /// The call ran and failed.
  static const failed = AIToolCallStatus('failed');

  /// The call was stopped or declined before finishing.
  static const cancelled = AIToolCallStatus('cancelled');

  /// Whether the call is still under way: running, waiting for the person or their device, or in a
  /// status this SDK does not know.
  bool get isRunning => !isFinished;

  /// Whether the call is over: completed, failed or cancelled.
  bool get isFinished => this == completed || this == failed || this == cancelled;

  /// Whether the call waits for the person to allow it or to sign in.
  bool get requiresUserAction => this == awaitingApproval || this == awaitingAuthorization;
}

/// How a person answered a tool approval request (`allowed` or `declined`).
extension type const AIToolApprovalDecision(String _) implements String {
  /// The user allowed the tool call to proceed.
  static const allowed = AIToolApprovalDecision('allowed');

  /// The user declined the tool call.
  static const declined = AIToolApprovalDecision('declined');
}

/// Submission state of an interactive tool approval card.
@immutable
sealed class AIToolApprovalState {
  /// Creates an [AIToolApprovalState].
  const AIToolApprovalState();
}

/// Waiting for the user to choose allow or decline.
final class AIToolApprovalIdle extends AIToolApprovalState {
  /// Creates an [AIToolApprovalIdle] state.
  const AIToolApprovalIdle();

  @override
  bool operator ==(Object other) => other is AIToolApprovalIdle;

  @override
  int get hashCode => 0x101;
}

/// The user's [decision] is currently being sent to the agent.
final class AIToolApprovalSending extends AIToolApprovalState {
  /// Creates an [AIToolApprovalSending] state for [decision].
  const AIToolApprovalSending(this.decision);

  /// The decision currently in flight.
  final AIToolApprovalDecision decision;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AIToolApprovalSending && other.decision == decision;

  @override
  int get hashCode => Object.hash(0x102, decision);
}

/// The user's [decision] was accepted by the agent.
final class AIToolApprovalSent extends AIToolApprovalState {
  /// Creates an [AIToolApprovalSent] state for [decision].
  const AIToolApprovalSent(this.decision);

  /// The decision that was sent.
  final AIToolApprovalDecision decision;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AIToolApprovalSent && other.decision == decision;

  @override
  int get hashCode => Object.hash(0x103, decision);
}

/// Sending the user's [decision] failed with [error]; the user can retry.
final class AIToolApprovalFailed extends AIToolApprovalState {
  /// Creates an [AIToolApprovalFailed] state for [decision] and [error].
  const AIToolApprovalFailed(this.decision, this.error);

  /// The decision that failed to send.
  final AIToolApprovalDecision decision;

  /// The error thrown while sending.
  final Object error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIToolApprovalFailed && other.decision == decision && other.error == error;

  @override
  int get hashCode => Object.hash(0x104, decision, error);
}

/// What a tool call asks the user before running, and how they answered.
@immutable
final class AIToolApproval {
  /// Creates an [AIToolApproval].
  const AIToolApproval({
    this.title,
    this.message,
    this.reason,
    this.allowTitle,
    this.declineTitle,
    this.decision,
  });

  /// Reads an `approval` JSON object leniently.
  factory AIToolApproval.fromJson(Map<String, Object?> json) {
    final fields = _PartFields(json);
    return AIToolApproval(
      title: fields.string('title'),
      message: fields.string('message'),
      reason: fields.string('reason'),
      allowTitle: fields.string('allow_title'),
      declineTitle: fields.string('decline_title'),
      decision: switch (fields.string('decision')) {
        final decision? => AIToolApprovalDecision(decision),
        null => null,
      },
    );
  }

  /// Heading question shown on the card, e.g. `"Share your location?"`.
  final String? title;

  /// Optional explanation of what allowing the tool does.
  final String? message;

  /// Optional agent-supplied rationale for invoking the tool.
  final String? reason;

  /// Optional custom label for the allow button.
  final String? allowTitle;

  /// Optional custom label for the decline button.
  final String? declineTitle;

  /// Recorded user decision once answered, or `null` while pending.
  final AIToolApprovalDecision? decision;

  /// Whether the user allowed the call.
  bool get isAllowed => decision == AIToolApprovalDecision.allowed;

  /// Whether the user declined the call.
  bool get isDeclined => decision == AIToolApprovalDecision.declined;

  /// Whether the user has already answered.
  bool get isAnswered => decision != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIToolApproval &&
          other.title == title &&
          other.message == message &&
          other.reason == reason &&
          other.allowTitle == allowTitle &&
          other.declineTitle == declineTitle &&
          other.decision == decision;

  @override
  int get hashCode => Object.hash(title, message, reason, allowTitle, declineTitle, decision);

  @override
  String toString() => 'AIToolApproval(title: $title, decision: $decision)';
}

/// How a connector sign-in ended, absent while still waiting.
extension type const AIToolAuthorizationStatus(String _) implements String {
  /// The user connected their account.
  static const connected = AIToolAuthorizationStatus('connected');

  /// The user declined to sign in.
  static const declined = AIToolAuthorizationStatus('declined');

  /// The sign-in link expired before completion.
  static const expired = AIToolAuthorizationStatus('expired');

  /// The sign-in flow failed without connecting.
  static const failed = AIToolAuthorizationStatus('failed');
}

/// Submission state of an interactive tool authorization card.
@immutable
sealed class AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationState].
  const AIToolAuthorizationState();
}

/// Waiting for the user to tap Connect or Not now.
final class AIToolAuthorizationIdle extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationIdle] state.
  const AIToolAuthorizationIdle();

  @override
  bool operator ==(Object other) => other is AIToolAuthorizationIdle;

  @override
  int get hashCode => 0x201;
}

/// The browser/OAuth sign-in flow is currently open.
final class AIToolAuthorizationConnecting extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationConnecting] state.
  const AIToolAuthorizationConnecting();

  @override
  bool operator ==(Object other) => other is AIToolAuthorizationConnecting;

  @override
  int get hashCode => 0x202;
}

/// The user connected their account successfully.
final class AIToolAuthorizationConnected extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationConnected] state.
  const AIToolAuthorizationConnected();

  @override
  bool operator ==(Object other) => other is AIToolAuthorizationConnected;

  @override
  int get hashCode => 0x203;
}

/// The user's decline request is currently in flight.
final class AIToolAuthorizationDeclining extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationDeclining] state.
  const AIToolAuthorizationDeclining();

  @override
  bool operator ==(Object other) => other is AIToolAuthorizationDeclining;

  @override
  int get hashCode => 0x204;
}

/// The user declined the sign-in request.
final class AIToolAuthorizationDeclined extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationDeclined] state.
  const AIToolAuthorizationDeclined();

  @override
  bool operator ==(Object other) => other is AIToolAuthorizationDeclined;

  @override
  int get hashCode => 0x205;
}

/// Connecting or declining failed with [error].
final class AIToolAuthorizationFailed extends AIToolAuthorizationState {
  /// Creates an [AIToolAuthorizationFailed] state with [error].
  const AIToolAuthorizationFailed(this.error);

  /// The failure reported by the sign-in or decline callback.
  final Object error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AIToolAuthorizationFailed && other.error == error;

  @override
  int get hashCode => Object.hash(0x206, error);
}

/// A sign-in a tool call waits for (such as "Connect Gmail") and how it ended.
@immutable
final class AIToolAuthorization {
  /// Creates an [AIToolAuthorization].
  const AIToolAuthorization({
    this.provider = '',
    this.providerName,
    required this.title,
    this.message,
    required this.url,
    this.handoffToken,
    this.expiresAt,
    this.status,
  });

  /// Reads an `authorization` JSON object leniently, returning `null` when missing a title or
  /// valid HTTPS (or loopback HTTP) URL.
  static AIToolAuthorization? fromJson(Map<String, Object?> json) {
    final fields = _PartFields(json);
    final title = fields.string('title');
    final url = switch (fields.string('url')) {
      final raw? => Uri.tryParse(raw),
      null => null,
    };
    if (title == null || title.trim().isEmpty || url == null || !_isWebPage(url)) {
      return null;
    }
    return AIToolAuthorization(
      provider: fields.string('provider') ?? '',
      providerName: fields.string('provider_name'),
      title: title,
      message: fields.string('message'),
      url: url,
      handoffToken: fields.string('handoff_token'),
      expiresAt: fields.date('expires_at'),
      status: switch (fields.string('status')) {
        final status? => AIToolAuthorizationStatus(status),
        null => null,
      },
    );
  }

  static final _loopbackIp = RegExp(r'^127(\.\d{1,3}){3}$');

  static bool _isWebPage(Uri url) => switch (url.scheme) {
    'https' => url.host.isNotEmpty,
    'http' => _isLoopback(url.host),
    _ => false,
  };

  static bool _isLoopback(String host) =>
      host == 'localhost' || host == '::1' || _loopbackIp.hasMatch(host);

  /// Machine identifier of the provider, e.g. `gmail`.
  final String provider;

  /// Human-readable provider name, e.g. `Gmail`.
  final String? providerName;

  /// Prompt heading, e.g. `Connect Gmail`.
  final String title;

  /// Optional explanation shown beneath [title].
  final String? message;

  /// Sign-in page URL (`https`, or loopback `http`).
  final Uri url;

  /// Optional one-time handoff token appended in the URL fragment by [launchUrl].
  final String? handoffToken;

  /// Optional UTC expiry timestamp for the sign-in request.
  final DateTime? expiresAt;

  /// Terminal outcome once settled, or `null` while pending.
  final AIToolAuthorizationStatus? status;

  /// Whether this sign-in attempt failed or expired and can be retried.
  bool get canRetry =>
      status == AIToolAuthorizationStatus.expired || status == AIToolAuthorizationStatus.failed;

  /// The full sign-in URL to launch, embedding `#handoff_token=...` when [handoffToken] is set.
  Uri get launchUrl {
    final token = handoffToken;
    if (token == null) return url;
    return Uri.parse('${url.removeFragment()}#handoff_token=${_encodeFragmentValue(token)}');
  }

  static String _encodeFragmentValue(String value) {
    final encoded = StringBuffer();
    for (final byte in utf8.encode(value)) {
      if (_isFragmentSafe(byte)) {
        encoded.writeCharCode(byte);
      } else {
        encoded.write('%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return encoded.toString();
  }

  static bool _isFragmentSafe(int byte) =>
      (byte >= 0x30 && byte <= 0x39) ||
      (byte >= 0x41 && byte <= 0x5A) ||
      (byte >= 0x61 && byte <= 0x7A) ||
      r"!$'()*,-./:;?@_~".codeUnits.contains(byte);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIToolAuthorization &&
          other.provider == provider &&
          other.providerName == providerName &&
          other.title == title &&
          other.message == message &&
          other.url == url &&
          other.handoffToken == handoffToken &&
          other.expiresAt == expiresAt &&
          other.status == status;

  @override
  int get hashCode =>
      Object.hash(provider, providerName, title, message, url, handoffToken, expiresAt, status);

  @override
  String toString() => 'AIToolAuthorization(provider: $provider, title: $title, status: $status)';
}

/// When the router stops waiting for a tool call, for a countdown such as "25s left".
@immutable
final class AIToolCallDeadline {
  /// Creates the deadline of a call that began at [startedAt] and may take [timeout].
  AIToolCallDeadline({required DateTime startedAt, required Duration timeout})
    : date = startedAt.add(timeout);

  /// When the router fails the call unless it was answered.
  final DateTime date;

  /// The whole seconds left at [now], rounded up so that the last one is 1, or `null` once none are
  /// left. Also `null` while more is left than the longest timeout the router can be sent, which is
  /// no time to count down.
  int? secondsLeftAt(DateTime now) {
    final left = date.difference(now);
    if (left <= Duration.zero || left > _longest) return null;
    return (left.inMicroseconds / Duration.microsecondsPerSecond).ceil();
  }

  static const _longest = Duration(milliseconds: 0x7FFFFFFF);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AIToolCallDeadline && other.date == date;

  @override
  int get hashCode => date.hashCode;

  @override
  String toString() => 'AIToolCallDeadline(date: $date)';
}

/// A tool the agent called — the typed view of an `ai_tool_call` step.
@immutable
final class AIToolCallPart {
  /// Creates an [AIToolCallPart].
  const AIToolCallPart({
    required this.id,
    required this.name,
    this.displayTitle,
    this.status = AIToolCallStatus.running,
    this.targetUserId,
    this.summary,
    this.progress,
    this.durationMs,
    this.startedAt,
    this.timeout,
    this.approval,
    this.authorization,
    this.hasPayloadId = true,
    this.isAskedAloud = false,
  }) : assert(durationMs == null || durationMs >= 0, 'durationMs must not be negative');

  /// Reads an `ai_tool_call` payload leniently without throwing on missing or wrong-typed fields.
  factory AIToolCallPart.fromJson(Map<String, Object?> json, {required String id}) {
    final fields = _PartFields(json);
    return AIToolCallPart(
      id: id,
      name: fields.string('name') ?? '',
      displayTitle: fields.string('display_title'),
      status: switch (fields.string('status')) {
        final status? => AIToolCallStatus(status),
        null => AIToolCallStatus.running,
      },
      targetUserId: fields.string('target_user_id'),
      summary: fields.string('summary'),
      durationMs: fields.count('duration_ms'),
      startedAt: fields.date('started_at'),
      approval: switch (fields.object('approval')) {
        final approval? => AIToolApproval.fromJson(approval),
        null => null,
      },
      authorization: switch (fields.object('authorization')) {
        final authorization? => AIToolAuthorization.fromJson(authorization),
        null => null,
      },
      hasPayloadId: fields.string('id') != null,
    );
  }

  /// The call's identity.
  final String id;

  /// Whether [id] came from the agent's payload rather than a positional fallback.
  final bool hasPayloadId;

  /// Raw tool name, e.g. `get_weather`.
  final String name;

  /// Human-readable description of what the call is doing.
  final String? displayTitle;

  /// Current lifecycle status.
  final AIToolCallStatus status;

  /// User targeted by an approval, authorization, or client tool call.
  final String? targetUserId;

  /// Short outcome or progress summary.
  final String? summary;

  /// What the call says it is doing while it runs, such as `Fetching forecast...`, as the agent
  /// reported it on the session's socket ([latestAnswer]).
  final String? progress;

  /// Elapsed or final duration in milliseconds.
  final int? durationMs;

  /// Timestamp when the tool call was first observed starting, if known.
  final DateTime? startedAt;

  /// How long the router waits for the call, from [startedAt], before it fails it: the tool's own
  /// [AgentTool.timeout].
  ///
  /// Null for a tool that sets none, even when the session has a [SessionOptions.toolTimeout],
  /// which the router does not report. Null too in a call of `AIMessage.parts`, for a tool this
  /// device does not answer, such as a connector's, and on a voice call, where the time starts
  /// once the person said yes.
  final Duration? timeout;

  /// Approval details when the call asks the user first.
  final AIToolApproval? approval;

  /// Authorization details when the call requires connector sign-in.
  final AIToolAuthorization? authorization;

  /// Whether the agent asked the call's question out loud, on a voice call, and the person answers
  /// it by voice: no card or button does. Set on the calls of `VoiceController.toolCalls`.
  final bool isAskedAloud;

  /// [durationMs] as a [Duration].
  Duration? get duration => durationMs == null ? null : Duration(milliseconds: durationMs!);

  /// Non-blank [displayTitle], trimmed, or `null`.
  String? get displayTitleText {
    final title = displayTitle?.trim();
    return title == null || title.isEmpty ? null : title;
  }

  /// Non-blank [summary], or `null`.
  String? get summaryText {
    final summary = this.summary;
    return summary == null || summary.trim().isEmpty ? null : summary;
  }

  /// Non-blank [progress], trimmed, or `null`.
  String? get progressText {
    final progress = this.progress?.trim();
    return progress == null || progress.isEmpty ? null : progress;
  }

  /// Whether the call is still under way: running, waiting for the person or their device, or in a
  /// status this SDK does not know.
  bool get isRunning => status.isRunning;

  /// Computes the elapsed duration at [now].
  Duration elapsedAt(DateTime now) {
    final recorded = duration;
    final floor = recorded != null && !recorded.isNegative ? recorded : Duration.zero;
    if (!isRunning) {
      return floor;
    }
    final started = startedAt;
    if (started == null) {
      return floor;
    }
    final live = now.difference(started);
    return live > floor ? live : floor;
  }

  /// When the router stops waiting for the person's answer, for a call that waits for one and whose
  /// [startedAt] and [timeout] are known.
  AIToolCallDeadline? get deadline {
    final (startedAt, timeout) = (this.startedAt, this.timeout);
    if (!status.requiresUserAction || startedAt == null || timeout == null) return null;
    if (timeout <= Duration.zero) return null;
    return AIToolCallDeadline(startedAt: startedAt, timeout: timeout);
  }

  /// Whether the user declined the call or its authorization.
  bool get isDeclined =>
      (approval?.isDeclined ?? false) ||
      authorization?.status == AIToolAuthorizationStatus.declined;

  /// Whether this call is awaiting approval from [userId] (or anyone if `targetUserId` is unset).
  bool isAwaitingApproval({String? userId}) =>
      hasPayloadId &&
      status == AIToolCallStatus.awaitingApproval &&
      !(approval?.isAnswered ?? false) &&
      (targetUserId == null || targetUserId!.isEmpty || userId == null || targetUserId == userId);

  /// Whether this call is awaiting authorization from [userId] (or anyone if `targetUserId` is
  /// unset).
  bool isAwaitingAuthorization({String? userId}) =>
      hasPayloadId &&
      status == AIToolCallStatus.awaitingAuthorization &&
      authorization != null &&
      (authorization!.status == null || authorization!.canRetry) &&
      (targetUserId == null || targetUserId!.isEmpty || userId == null || targetUserId == userId);

  /// Whether [userId] (or anyone if `targetUserId` is unset) can retry an expired or failed
  /// connector authorization on this call.
  bool canRetryAuthorization({String? userId}) =>
      _authorizationFailed &&
      (targetUserId == null || targetUserId!.isEmpty || userId == null || targetUserId == userId);

  // Summaries of a call whose sign-in failed or expired, when the sign-in has no status.
  static const _authorizationFailedSummaries = {
    'The sign-in did not go through',
    'The sign-in expired',
  };

  bool get _authorizationFailed {
    final authorization = this.authorization;
    if (authorization == null) return false;
    if (status != AIToolCallStatus.failed && status != AIToolCallStatus.cancelled) return false;
    if (authorization.status == null) return _authorizationFailedSummaries.contains(summary);
    return authorization.canRetry;
  }

  /// The calls of the agent's latest answer in [conversation], every turn of it since the person
  /// last spoke, while the agent works on them: all of them until it starts to talk, then those
  /// [shown] keeps, and none once the answer is done. What the chat and the voice screen show.
  ///
  /// The turns in [excluding] are left out, such as those said before a call. A call first seen
  /// here is taken to have begun as long ago as it has run, on this device's clock ([now], by
  /// default the current time), which is written to [startedAt]: pass the same modifiable map
  /// each time.
  static List<AIToolCallPart> latestAnswer(
    Conversation conversation, {
    required Map<String, DateTime> startedAt,
    Set<String> excluding = const {},
    DateTime? now,
  }) {
    final turns = [
      for (final turn in conversation.turns)
        if (!excluding.contains(turn.id)) turn,
    ];
    var first = turns.length;
    while (first > 0 && turns[first - 1].speaker.isAgent) {
      first -= 1;
    }
    final answer = turns.sublist(first);
    final steps = [
      for (final turn in answer)
        for (final step in turn.steps)
          if (step is ToolCallStep) step,
    ];
    final at = now ?? DateTime.now();
    for (final step in steps) {
      final ran = step.call.duration.isNegative ? Duration.zero : step.call.duration;
      startedAt.putIfAbsent(step.id, () => at.subtract(ran));
    }
    final state = conversation.state;
    final isActive = state is Responding || state is Working || answer.any((turn) => !turn.isDone);
    if (!isActive || steps.isEmpty) return const [];
    final calls = shown([
      for (final step in steps) _live(step.call, startedAt: startedAt[step.id]),
    ], saying: answer.map((turn) => turn.text).join());
    return calls.isEmpty ? const [] : List<AIToolCallPart>.unmodifiable(calls);
  }

  /// The calls in [calls] that still show once the agent has said [saying]: all of them while it
  /// has said nothing (the list given), then only those running or waiting on the person
  /// ([isRunning]), and sign-ins they can retry, and with [keepingFailures] those that failed,
  /// which say what went wrong. The agent has moved on from the rest once it talks.
  static List<AIToolCallPart> shown(
    List<AIToolCallPart> calls, {
    required String saying,
    bool keepingFailures = false,
  }) {
    if (saying.trim().isEmpty) return calls;
    return [
      for (final call in calls)
        if (call.isRunning ||
            call.canRetryAuthorization() ||
            (keepingFailures && call.status == AIToolCallStatus.failed))
          call,
    ];
  }

  /// A call as the session's socket last reported it, while the agent works on an answer.
  static AIToolCallPart _live(ToolCallState call, {required DateTime? startedAt}) {
    final status = switch (call.status) {
      ToolCallStatus.inProgress => AIToolCallStatus.running,
      ToolCallStatus.waiting => AIToolCallStatus.awaitingApproval,
      ToolCallStatus.success => AIToolCallStatus.completed,
      ToolCallStatus.failed => AIToolCallStatus.failed,
      ToolCallStatus.cancelled => AIToolCallStatus.cancelled,
      final raw when raw == 'awaiting_approval' => AIToolCallStatus.awaitingApproval,
      final raw when raw == 'awaiting_authorization' || raw == 'awaiting_auth' =>
        AIToolCallStatus.awaitingAuthorization,
      final raw when raw == 'awaiting_client' => AIToolCallStatus.awaitingClient,
      _ => AIToolCallStatus.running,
    };
    final failed = call.status == ToolCallStatus.failed || call.status == ToolCallStatus.cancelled;
    return AIToolCallPart(
      id: call.id,
      name: call.tool,
      displayTitle: call.displayTitle.trim().isNotEmpty ? call.displayTitle : null,
      status: status,
      summary: failed && call.error.trim().isNotEmpty ? call.error : null,
      progress: !call.status.isFinished && call.progress.trim().isNotEmpty ? call.progress : null,
      startedAt: startedAt,
      durationMs: call.duration > Duration.zero
          ? call.duration.inMilliseconds
          : call.status.isFinished
          ? 0
          : null,
    );
  }

  /// Returns a copy of this [AIToolCallPart] with the given fields replaced.
  AIToolCallPart copyWith({
    String? id,
    String? name,
    String? displayTitle,
    AIToolCallStatus? status,
    String? targetUserId,
    String? summary,
    String? progress,
    int? durationMs,
    DateTime? startedAt,
    Duration? timeout,
    AIToolApproval? approval,
    AIToolAuthorization? authorization,
    bool? hasPayloadId,
    bool? isAskedAloud,
  }) => AIToolCallPart(
    id: id ?? this.id,
    name: name ?? this.name,
    displayTitle: displayTitle ?? this.displayTitle,
    status: status ?? this.status,
    targetUserId: targetUserId ?? this.targetUserId,
    summary: summary ?? this.summary,
    progress: progress ?? this.progress,
    durationMs: durationMs ?? this.durationMs,
    startedAt: startedAt ?? this.startedAt,
    timeout: timeout ?? this.timeout,
    approval: approval ?? this.approval,
    authorization: authorization ?? this.authorization,
    hasPayloadId: hasPayloadId ?? this.hasPayloadId,
    isAskedAloud: isAskedAloud ?? this.isAskedAloud,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIToolCallPart &&
          other.id == id &&
          other.hasPayloadId == hasPayloadId &&
          other.name == name &&
          other.displayTitle == displayTitle &&
          other.status == status &&
          other.targetUserId == targetUserId &&
          other.summary == summary &&
          other.progress == progress &&
          other.durationMs == durationMs &&
          other.startedAt == startedAt &&
          other.timeout == timeout &&
          other.approval == approval &&
          other.authorization == authorization &&
          other.isAskedAloud == isAskedAloud;

  @override
  int get hashCode => Object.hash(
    id,
    hasPayloadId,
    name,
    displayTitle,
    status,
    targetUserId,
    summary,
    progress,
    durationMs,
    startedAt,
    timeout,
    approval,
    authorization,
    isAskedAloud,
  );

  @override
  String toString() => 'AIToolCallPart(id: $id, name: $name, status: $status)';
}

/// Formats a tool call [duration] for compact UI display.
String formatToolCallDuration(Duration duration, {bool isRunning = false}) {
  final totalMs = duration.isNegative ? 0 : duration.inMilliseconds;
  if (totalMs >= 60000) {
    final minutes = totalMs ~/ 60000;
    final seconds = (totalMs % 60000) ~/ 1000;
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }
  if (!isRunning && totalMs < 100) {
    return '${totalMs}ms';
  }
  final tenths = isRunning ? totalMs ~/ 100 : (totalMs / 100).round();
  if (tenths >= 600) {
    final minutes = tenths ~/ 600;
    final seconds = (tenths % 600) ~/ 10;
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }
  return '${tenths ~/ 10}.${tenths % 10}s';
}

/// One step an agent took while replying, such as a round of reasoning or a tool call.
@immutable
final class MessagePart {
  /// Creates an [MessagePart], decoding [reasoning] or [toolCall] when supported.
  factory MessagePart({
    required String id,
    required MessagePartKind kind,
    int version = supportedVersion,
    Map<String, Object?> payload = const {},
  }) {
    final copy = deepUnmodifiableJson(payload)! as Map<String, Object?>;
    final readable = version >= 1 && version <= supportedVersion;
    return MessagePart._(
      id: id,
      kind: kind,
      version: version,
      payload: copy,
      reasoning: readable && kind == MessagePartKind.reasoning
          ? AIReasoningPart.fromJson(copy, id: id)
          : null,
      toolCall: readable && kind == MessagePartKind.toolCall
          ? AIToolCallPart.fromJson(copy, id: id)
          : null,
      ui: readable && kind == MessagePartKind.ui
          ? uiPartFromCustomData({_uiCustomDataKey: copy})
          : null,
    );
  }

  /// The part of a reply that holds the interactive UI the agent wrote, [ui].
  factory MessagePart.ui(AIUIPart ui) => MessagePart._(
    id: 'ui-${ui.format}',
    kind: MessagePartKind.ui,
    version: _uiSupportedVersion,
    payload: deepUnmodifiableJson(ui._fields)! as Map<String, Object?>,
    reasoning: null,
    toolCall: null,
    ui: ui,
  );

  const MessagePart._({
    required this.id,
    required this.kind,
    required this.version,
    required this.payload,
    required this.reasoning,
    required this.toolCall,
    required this.ui,
  });

  /// Attachment type prefix used by AI step attachments.
  static const typePrefix = 'ai_';

  /// Newest step schema version understood by this package.
  static const supportedVersion = 1;

  /// Decodes one step attachment, or returns `null` when [type] does not start with [typePrefix]
  /// or is [MessagePartKind.ui].
  static MessagePart? tryParse(String type, Map<String, Object?> payload, {int position = 0}) {
    // A reply's interactive UI comes from its custom data, never from an attachment.
    if (!type.startsWith(typePrefix) || type == MessagePartKind.ui) return null;
    final payloadId = _PartFields(payload).string('id');
    final id = payloadId ?? '$type-$position';
    return MessagePart(
      id: id,
      kind: MessagePartKind(type),
      version: _readVersion(payload),
      payload: payload,
    );
  }

  /// Decodes all AI step attachments in order, skipping non-AI attachments.
  static List<MessagePart> parseAll(
    Iterable<({String type, Map<String, Object?> payload})> attachments,
  ) {
    final parts = <MessagePart>[];
    for (final attachment in attachments) {
      if (tryParse(attachment.type, attachment.payload, position: parts.length) case final part?) {
        parts.add(part);
      }
    }
    return parts.isEmpty ? const [] : List<MessagePart>.unmodifiable(parts);
  }

  static int _readVersion(Map<String, Object?> payload) {
    final value = payload['v'];
    if (value == null) return supportedVersion;
    final version = switch (value) {
      final int v => v,
      final double v when v.isFinite && v == v.roundToDouble() => v.toInt(),
      final String v => int.tryParse(v) ?? 0,
      _ => 0,
    };
    return version >= 1 ? version : 0;
  }

  /// Stable step identifier.
  final String id;

  /// Step kind (`ai_reasoning`, `ai_tool_call`, `ai_ui`, or a custom kind).
  final MessagePartKind kind;

  /// Step format version (`v`).
  final int version;

  /// Deeply unmodifiable raw payload map.
  final Map<String, Object?> payload;

  /// Typed reasoning view when [kind] is [MessagePartKind.reasoning] and version is supported.
  final AIReasoningPart? reasoning;

  /// Typed tool-call view when [kind] is [MessagePartKind.toolCall] and version is supported.
  final AIToolCallPart? toolCall;

  /// Typed interactive UI view when [kind] is [MessagePartKind.ui] and version is supported.
  final AIUIPart? ui;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessagePart &&
          other.id == id &&
          other.kind == kind &&
          other.version == version &&
          deepJsonEquals(other.payload, payload);

  @override
  int get hashCode => Object.hash(id, kind, version, deepJsonHash(payload));

  @override
  String toString() => 'MessagePart(id: $id, kind: $kind, version: $version)';
}

/// Lenient reader for step JSON fields.
final class _PartFields {
  const _PartFields(this._json);

  final Map<String, Object?> _json;

  String? string(String key) {
    final value = _json[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  int? count(String key) {
    final value = _json[key];
    final parsed = switch (value) {
      final int v => v,
      final double v when v.isFinite && v == v.roundToDouble() => v.toInt(),
      final String v => int.tryParse(v),
      _ => null,
    };
    return parsed != null && parsed >= 0 ? parsed : null;
  }

  DateTime? date(String key) {
    final raw = string(key);
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  Map<String, Object?>? object(String key) {
    var value = _json[key];
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    if (value is! Map<Object?, Object?>) return null;
    return deepUnmodifiableJson(value)! as Map<String, Object?>;
  }
}

/// Returns a deeply unmodifiable JSON-compatible copy of [value].
Object? deepUnmodifiableJson(Object? value) {
  if (value is Map<Object?, Object?>) {
    return Map<String, Object?>.unmodifiable({
      for (final MapEntry(:key, :value) in value.entries)
        if (key is String) key: deepUnmodifiableJson(value),
    });
  }
  if (value is List<Object?>) {
    return List<Object?>.unmodifiable([for (final item in value) deepUnmodifiableJson(item)]);
  }
  return value;
}

/// Returns a mutable deep copy of a JSON-compatible [value].
Object? deepCopyJson(Object? value) {
  if (value is Map<Object?, Object?>) {
    return <String, Object?>{
      for (final MapEntry(:key, :value) in value.entries)
        if (key is String) key: deepCopyJson(value),
    };
  }
  if (value is List<Object?>) {
    return <Object?>[for (final item in value) deepCopyJson(item)];
  }
  return value;
}

/// Deep structural equality for JSON-compatible maps, lists, and primitives.
bool deepJsonEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map<Object?, Object?> && b is Map<Object?, Object?>) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (!b.containsKey(key) || !deepJsonEquals(value, b[key])) return false;
    }
    return true;
  }
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!deepJsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Order-independent map / order-dependent list deep hash for JSON-compatible values.
int deepJsonHash(Object? value) {
  if (value is Map<Object?, Object?>) {
    return Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in value.entries)
        Object.hash(deepJsonHash(key), deepJsonHash(value)),
    ]);
  }
  if (value is List<Object?>) {
    return Object.hashAll([for (final item in value) deepJsonHash(item)]);
  }
  return value.hashCode;
}
