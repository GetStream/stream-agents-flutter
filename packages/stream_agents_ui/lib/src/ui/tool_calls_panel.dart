import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_tool_call_view.dart';
import 'ai_translations.dart';

/// Inherited scope controlling whether the widgets below it show the tools the agent calls. Defaults
/// to `true` when no [ShowToolCalls] ancestor is present.
///
/// Approvals and sign-ins show even when this is `false`, since only the person can answer them.
class ShowToolCalls extends InheritedWidget {
  /// Creates an [ShowToolCalls] scope around [child].
  const ShowToolCalls({super.key, required this.showToolCalls, required super.child});

  /// Whether descendant tool-call panels should render.
  final bool showToolCalls;

  /// Returns the nearest [showToolCalls] value, defaulting to `true` when absent.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShowToolCalls>()?.showToolCalls ?? true;

  @override
  bool updateShouldNotify(ShowToolCalls oldWidget) => showToolCalls != oldWidget.showToolCalls;
}

/// Compact rounded card displaying live and completed agent tool calls with elapsed durations.
///
/// Renders [SizedBox.shrink] when [toolCalls] is empty or when visibility is disabled via
/// [showToolCalls] or an enclosing [ShowToolCalls] scope.
class ToolCallsPanel extends StatefulWidget {
  /// Creates a [ToolCallsPanel].
  const ToolCallsPanel({
    super.key,
    required this.toolCalls,
    this.showToolCalls,
    this.clock,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    this.onRetryAuthorization,
  }) : _askedAloudText = null;

  /// Creates the [ToolCallsPanel] of a voice call, where a call the agent asked about aloud says
  /// [askedAloudText].
  @internal
  const ToolCallsPanel.onCall({
    super.key,
    required this.toolCalls,
    required String this._askedAloudText,
    this.padding = EdgeInsets.zero,
  }) : showToolCalls = true,
       clock = null,
       onRetryAuthorization = null;

  /// Tool calls to display in order.
  final List<AIToolCallPart> toolCalls;

  /// Optional visibility override. When `null`, inherits from [ShowToolCalls.of].
  final bool? showToolCalls;

  /// Optional clock returning the current timestamp for deterministic duration rendering in tests.
  final DateTime Function()? clock;

  /// Outer padding around the panel card.
  final EdgeInsetsGeometry padding;

  /// Optional callback invoked when the user taps "Try again" on an expired or failed connector
  /// sign-in.
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  final String? _askedAloudText;

  @override
  State<ToolCallsPanel> createState() => _ToolCallsPanelState();
}

class _ToolCallsPanelState extends State<ToolCallsPanel> {
  Timer? _ticker;
  final _tick = ValueNotifier<int>(0);
  var _effectiveShow = true;
  var _tickerEnabled = true;

  bool get _hasTickingCall => widget.toolCalls.any(_isTicking);

  static bool _isTicking(AIToolCallPart call) =>
      call.isRunning && call.startedAt != null && !call.requiresUserAction;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _effectiveShow = widget.showToolCalls ?? ShowToolCalls.of(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncTicker();
  }

  @override
  void didUpdateWidget(ToolCallsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _effectiveShow = widget.showToolCalls ?? ShowToolCalls.of(context);
    _syncTicker();
  }

  @override
  void dispose() {
    _stopTicker();
    _tick.dispose();
    super.dispose();
  }

  void _syncTicker() {
    if (_effectiveShow && _tickerEnabled && _hasTickingCall) {
      _ticker ??= Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) _tick.value++;
      });
    } else {
      _stopTicker();
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveShow = widget.showToolCalls ?? ShowToolCalls.of(context);
    if (!effectiveShow || widget.toolCalls.isEmpty) {
      return const SizedBox.shrink();
    }

    final clock = widget.clock ?? DateTime.now;
    final spacing = context.streamSpacing;

    return Padding(
      padding: widget.padding,
      child: DecoratedBox(
        decoration: ToolCallDefaults(context).containerDecoration,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: spacing.xs,
            children: [
              for (final call in widget.toolCalls)
                _ToolCallRow(
                  key: ValueKey<String>(call.id),
                  call: call,
                  clock: clock,
                  tick: _isTicking(call) ? _tick : null,
                  askedAloudText: widget._askedAloudText,
                  onRetryAuthorization: widget.onRetryAuthorization,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolCallRow extends StatelessWidget {
  const _ToolCallRow({
    super.key,
    required this.call,
    required this.clock,
    required this.tick,
    required this.askedAloudText,
    required this.onRetryAuthorization,
  });

  final AIToolCallPart call;
  final DateTime Function() clock;
  final ValueNotifier<int>? tick;
  final String? askedAloudText;
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  @override
  Widget build(BuildContext context) {
    final elapsedStyle = ToolCallDefaults.durationStyleOf(context);
    Widget buildElapsed() => Text(
      AITranslations.of(context).toolCallDuration(call.elapsedAt(clock()), running: call.isRunning),
      style: elapsedStyle,
    );

    final showDuration = !call.isDeclined && (call.isRunning || call.duration != null);

    return ToolCallRowContent(
      call: call,
      expandTitle: true,
      clock: clock,
      askedAloudText: askedAloudText,
      durationWidget: !showDuration
          ? null
          : tick != null
          ? ValueListenableBuilder<int>(
              valueListenable: tick!,
              builder: (_, _, _) => buildElapsed(),
            )
          : buildElapsed(),
      onRetryAuthorization: onRetryAuthorization,
    );
  }
}
