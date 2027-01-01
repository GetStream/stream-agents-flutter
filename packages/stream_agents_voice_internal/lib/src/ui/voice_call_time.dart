import 'dart:async';

import 'package:flutter/widgets.dart';

/// How long a call has lasted, such as `00:42`, or `01:00:42` from an hour.
String formatCallTime(Duration time) {
  String two(int value) => '$value'.padLeft(2, '0');
  final seconds = time.isNegative ? 0 : time.inSeconds;
  return [
    if (seconds >= 3600) two(seconds ~/ 3600),
    two(seconds ~/ 60 % 60),
    two(seconds % 60),
  ].join(':');
}

/// Says how long the call has lasted since [startedAt], and rebuilds alone as each second passes.
class VoiceCallTime extends StatefulWidget {
  /// Creates a [VoiceCallTime].
  const VoiceCallTime({
    super.key,
    required this.startedAt,
    required this.textOf,
    this.style,
    this.textAlign,
  });

  /// When the call was joined.
  final DateTime startedAt;

  /// The text for how long the call has lasted, such as `00:42`.
  final String Function(String time) textOf;

  /// Style of the text.
  final TextStyle? style;

  /// How the text is aligned.
  final TextAlign? textAlign;

  @override
  State<VoiceCallTime> createState() => _VoiceCallTimeState();
}

class _VoiceCallTimeState extends State<VoiceCallTime> {
  static const _second = Duration(seconds: 1);

  Timer? _timer;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(VoiceCallTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startedAt != oldWidget.startedAt) _measure();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _measure() {
    _elapsed = DateTime.now().difference(widget.startedAt);
    _timer?.cancel();
    _timer = Timer(
      _second - Duration(microseconds: _elapsed.inMicroseconds % _second.inMicroseconds),
      () => setState(_measure),
    );
  }

  @override
  Widget build(BuildContext context) => Text(
    widget.textOf(formatCallTime(_elapsed)),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: widget.textAlign,
    style: widget.style,
  );
}
