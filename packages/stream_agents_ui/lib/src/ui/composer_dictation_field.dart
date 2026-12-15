import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart';

import 'ai_translations.dart';
import 'message_composer.dart';

/// What [MessageComposer]'s field shows while it dictates, following the Agent SDK design: a
/// button that cancels the dictation in place of the `+` button, a waveform of the microphone in
/// place of the text, then [dictationButton] and [trailing], the field's own end buttons.
///
/// While the last of what was heard comes, it shows that it transcribes in place of the waveform,
/// and no [dictationButton], as there is nothing left to stop.
@internal
class ComposerDictationField extends StatelessWidget {
  /// Creates a [ComposerDictationField] for [dictation].
  const ComposerDictationField({
    super.key,
    required this.dictation,
    this.dictationButton,
    this.trailing,
  });

  /// The dictation the field shows.
  final DictationController dictation;

  /// The field's dictation button, which stops the dictation, if it shows one.
  final Widget? dictationButton;

  /// The widget at the end of the field, such as the send button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final transcribing = dictation.status == DictationStatus.transcribing;
    final dictationButton = transcribing ? null : this.dictationButton;
    final hasEnd = dictationButton != null || trailing != null;
    // The waveform keeps 20 from the cancel button's circle and 12 from the circles after it,
    // whose 48 cells already keep 8.
    return Row(
      children: [
        StreamButton.icon(
          icon: Icon(context.streamIcons.xmark),
          style: .secondary,
          size: .small,
          tooltip: AITranslations.of(context).cancelDictation,
          onPressed: () => unawaited(dictation.cancel()),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: transcribing ? const _Transcribing() : _DictationWaveform(level: dictation.level),
        ),
        SizedBox(width: hasEnd ? 4 : 16),
        ?dictationButton,
        ?trailing,
      ],
    );
  }
}

class _Transcribing extends StatelessWidget {
  const _Transcribing();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // On the field's own fill, as the spinner's disc would stand out from it in dark mode.
        StreamLoadingSpinner(size: .md, backgroundColor: const Color(0x00000000)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            AITranslations.of(context).transcribing,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.streamTextTheme.bodyDefault.copyWith(
              color: context.streamColorScheme.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

// How loud the microphone is, as 2 wide bars that come in at the trailing edge and move toward
// the leading one. Where nothing has been heard yet, each bar is a dot.
class _DictationWaveform extends StatefulWidget {
  const _DictationWaveform({required this.level});

  final ValueListenable<double> level;

  @override
  State<_DictationWaveform> createState() => _DictationWaveformState();
}

class _DictationWaveformState extends State<_DictationWaveform>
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
