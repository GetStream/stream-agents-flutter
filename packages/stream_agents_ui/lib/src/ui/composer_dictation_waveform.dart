import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_core_flutter/core.dart';

/// What [MessageComposer] shows in place of its text while it dictates: how loud the microphone
/// is, as 2 wide bars that come in at the trailing edge and move toward the leading one. Where
/// nothing has been heard yet, each bar is a dot.
@internal
class ComposerDictationWaveform extends StatefulWidget {
  /// Creates a [ComposerDictationWaveform] of [level].
  const ComposerDictationWaveform({super.key, required this.level});

  /// How loud the microphone is, from `0` to `1`.
  final ValueListenable<double> level;

  @override
  State<ComposerDictationWaveform> createState() => _ComposerDictationWaveformState();
}

class _ComposerDictationWaveformState extends State<ComposerDictationWaveform>
    with SingleTickerProviderStateMixin {
  static const _barWidth = 2.0;
  static const _barSpacing = 2.0;
  // How much time one bar stands for.
  static const _barDuration = Duration(milliseconds: 50);
  // Enough bars for the widest field.
  static const _kept = 512;

  // The oldest level first: the waveform draws the last of them at its trailing edge.
  var _levels = const <double>[];
  late final Ticker _ticker;
  Duration _lastBar = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (elapsed - _lastBar < _barDuration) return;
    _lastBar = elapsed;
    // A new list each time, as the waveform repaints when its list changes.
    setState(
      () =>
          _levels = [..._levels.skip(math.max(0, _levels.length - _kept + 1)), widget.level.value],
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 24,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final count = ((width + _barSpacing) / (_barWidth + _barSpacing)).floor();
            if (count < 2) return const SizedBox.shrink();
            return StreamAudioWaveform(
              waveform: _levels,
              limit: count,
              color: context.streamColorScheme.textTertiary,
              minBarHeight: _barWidth,
              // So each bar is _barWidth wide, whatever the width.
              spacingRatio: 1 - count * _barWidth / width,
            );
          },
        ),
      ),
    );
  }
}
