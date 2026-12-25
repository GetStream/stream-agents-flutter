import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../a2ui_test_app.dart';
import 'a2ui_media_fakes.dart';

// The line along the bottom of a playing video that shows how far it has
// played and loaded.
void main() {
  testWidgets('the progress line fills the share that has played with the accent', (tester) async {
    final platform = await _pumpPlaying(tester);

    platform.position = FakeVideoPlayerPlatform.videoDuration ~/ 4;
    await tester.pump(const Duration(seconds: 1));

    expect(tester.getSize(_bar(lightColors.accentPrimary)).width, tester.getSize(_line()).width / 4);
  });

  testWidgets('the progress line fills the share that has loaded', (tester) async {
    final platform = await _pumpPlaying(tester);

    platform.load(FakeVideoPlayerPlatform.videoDuration ~/ 2);
    await tester.pump();
    await tester.pump();

    expect(
      tester.getSize(_bar(lightColors.textSecondary.withValues(alpha: 0.4))).width,
      tester.getSize(_line()).width / 2,
    );
  });

  testWidgets('taps pass through the progress line', (tester) async {
    final platform = await _pumpPlaying(tester);

    final pauses = platform.paused.length;

    await tester.tapAt(tester.getCenter(_line()));
    await tester.pump();

    expect(platform.paused.length, pauses + 1);
  });

  testWidgets('assistive technologies skip the progress line', (tester) async {
    await _pumpPlaying(tester);

    expect(
      find.ancestor(
        of: _line(),
        matching: find.byWidgetPredicate((widget) => widget is ExcludeSemantics && widget.excluding),
      ),
      findsOneWidget,
    );
  });
}

// Shows a video 400 wide that plays, and returns the video plugin.
Future<_LoadingVideoPlatform> _pumpPlaying(WidgetTester tester) async {
  final platform = _LoadingVideoPlatform();
  final previous = VideoPlayerPlatform.instance;
  VideoPlayerPlatform.instance = platform;
  addTearDown(() => VideoPlayerPlatform.instance = previous);
  await pumpSurface(
    tester,
    components: [
      {'id': 'root', 'component': 'Video', 'url': 'https://example.com/clip.mp4'},
    ],
  );
  await tester.tap(find.bySemanticsLabel('Play'));
  await tester.pump();
  platform.initialize(0);
  await tester.pump();
  platform.reportPlaying(0, isPlaying: true);
  await tester.pump();
  return platform;
}

// The whole progress line, in the border color.
Finder _line() => _bar(lightColors.borderDefault);

// The part of the progress line drawn in [color].
Finder _bar(Color color) => find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == color);

// The video plugin, which also reports how much of a video has loaded.
class _LoadingVideoPlatform extends FakeVideoPlayerPlatform {
  final _loads = StreamController<VideoEvent>.broadcast();

  // Reports that every video has loaded up to [end].
  void load(Duration end) => _loads.add(
    VideoEvent(
      eventType: VideoEventType.bufferingUpdate,
      buffered: [DurationRange(Duration.zero, end)],
    ),
  );

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final events = StreamController<VideoEvent>();
    super.videoEventsFor(playerId).listen(events.add, onError: events.addError, onDone: events.close);
    _loads.stream.listen(events.add);
    return events.stream;
  }
}
