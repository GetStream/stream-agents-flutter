import 'dart:async';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../a2ui_test_app.dart';
import 'a2ui_media_fakes.dart';

const _clip = 'https://example.com/clip.mp4';
const _poster = 'https://example.com/poster.jpg';

void main() {
  testWidgets('a Video shows the poster at its posterUrl before it plays', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});

    expect(_posterUrl(tester), _poster);
  });

  testWidgets('a poster that fails to load is logged', (tester) async {
    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});
    final poster = tester.widget<Image>(find.byType(Image));
    final printed = <String>[];
    final previous = debugPrint;
    debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
    try {
      poster.errorBuilder!(tester.element(find.byType(Image)), Exception('404'), null);
    } finally {
      debugPrint = previous;
    }

    expect(printed.single, contains(_poster));
  });

  testWidgets('a Video loads nothing but the poster until the person plays it', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});
    await tester.pumpAndSettle();

    expect(platform.created, isEmpty);
  });

  testWidgets('a Video loads its video once the person taps play', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    expect(platform.created, [_clip]);
  });

  testWidgets('a Video plays once its video loads after the tap', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    expect(platform.played, [0]);
  });

  testWidgets('a Video does not play again on its own after the person pauses it', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);
    platform.reportPlaying(0, isPlaying: true);
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect(platform.played, [0]);
  });

  testWidgets('a Video keeps its poster, with a spinner, while its video loads', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    expect(
      (poster: _posterUrl(tester), spinners: find.byType(CircularProgressIndicator).evaluate().length),
      (
        poster: _poster,
        spinners: 1,
      ),
    );
  });

  testWidgets('a Video shows the player in place of its poster once the video loads', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});
    await _playAndLoad(tester, platform);

    expect(
      (players: find.byType(Chewie).evaluate().length, posters: find.byType(StreamNetworkImage).evaluate().length),
      (
        players: 1,
        posters: 0,
      ),
    );
  });

  testWidgets('a Video loads its video from the URL the media function gives', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip}, mediaUrl: _throughProxy);
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    expect(platform.created, ['https://proxy.example.com/clip.mp4']);
  });

  testWidgets('a Video loads its poster from the URL the media function gives', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster}, mediaUrl: _throughProxy);

    expect(_posterUrl(tester), 'https://proxy.example.com/poster.jpg');
  });

  testWidgets('a Video whose URL the media function refuses has no play button', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': 'file:///clip.mp4'});

    expect(find.bySemanticsLabel('Play'), findsNothing);
  });

  testWidgets('a Video whose URL the media function refuses shows that it cannot play', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': 'file:///clip.mp4'});

    expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);
  });

  testWidgets('a Video reports a URL and a poster URL that load nothing', (tester) async {
    installFakeVideoPlatform();

    final surface = await _pumpVideo(tester, video: {'url': 'clip.mp4', 'posterUrl': 'file:///poster.jpg'});

    expect(surface.errors.map((error) => error.message), [
      contains("The Video URL 'clip.mp4' is not loaded: it is not a URL with a scheme."),
      contains("The Poster URL 'file:///poster.jpg' is not loaded: the surface's media URL function refused it."),
    ]);
  });

  testWidgets('a Video whose URL has no scheme shows that it cannot play', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': 'clip.mp4'});

    expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);
  });

  testWidgets('a Video whose URL has no scheme does not call the media function', (tester) async {
    installFakeVideoPlatform();
    final asked = <Uri>[];

    await _pumpVideo(
      tester,
      video: {'url': 'clip.mp4'},
      mediaUrl: (url) {
        asked.add(url);
        return url;
      },
    );

    expect(asked, isEmpty);
  });

  testWidgets('a Video whose URL is not in the data model yet shows that it cannot play', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
    );

    expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);
  });

  testWidgets('a Video shows no poster when the media function refuses the poster URL', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': 'file:///poster.jpg'});

    expect(find.byType(StreamNetworkImage), findsNothing);
  });

  testWidgets('a Video lets its player go when it leaves the widget tree', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    await tester.pumpWidget(const SizedBox.shrink());
    await _settle(tester);

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video lets its player go when its URL changes', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
      data: {'trailer': _clip},
    );
    await _playAndLoad(tester, platform);

    await surface.apply([updateData('/trailer', 'https://example.com/other.mp4')]);
    await _settle(tester);

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video shows its play button again when its URL changes', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
      data: {'trailer': _clip},
    );
    await _playAndLoad(tester, platform);

    await surface.apply([updateData('/trailer', 'https://example.com/other.mp4')]);

    expect(find.bySemanticsLabel('Play'), findsOneWidget);
  });

  testWidgets('a Video keeps its player when only its poster changes', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': _clip,
        'posterUrl': {'@path': '/poster'},
      },
      data: {'poster': _poster},
    );
    await _playAndLoad(tester, platform);

    await surface.apply([updateData('/poster', 'https://example.com/other.jpg')]);
    await tester.pump();

    expect(
      (disposed: platform.disposed.length, players: find.byType(Chewie).evaluate().length),
      (
        disposed: 0,
        players: 1,
      ),
    );
  });

  testWidgets('a Video lets go of a player that is still loading when it leaves the widget tree', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    await _settle(tester);

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video shows its play button again when its video fails to load', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    platform.fail(0);
    await tester.pump();

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(find.bySemanticsLabel('Play'), findsOneWidget);
  });

  testWidgets('a Video lets go of its player when its video fails to load', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    platform.fail(0);
    await _settle(tester);

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video shows its play button again when its video fails while it plays', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    platform.fail(0);
    await tester.pump();
    await tester.pump();

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(
      (players: find.byType(Chewie).evaluate().length, play: find.bySemanticsLabel('Play').evaluate().length),
      (
        players: 0,
        play: 1,
      ),
    );
  });

  testWidgets('a Video loads its video again when the person taps play after a failure', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();
    platform.fail(0);
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(platform.created, [_clip, _clip]);
  });

  testWidgets('a Video that plays offers to pause it', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    platform.reportPlaying(0, isPlaying: true);
    await tester.pump();

    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
  });

  testWidgets('a Video pauses when the person taps it while it plays', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);
    platform.reportPlaying(0, isPlaying: true);
    await tester.pump();
    final pausesBefore = platform.paused.length;

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();

    expect(platform.paused.length, pausesBefore + 1);
  });

  testWidgets('a Video labels its play button with the translations around it', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip}, translations: const _DutchTranslations());

    expect(find.bySemanticsLabel('Afspelen'), findsOneWidget);
  });

  testWidgets('a Video labels its pause button with the translations around it', (tester) async {
    final platform = installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip}, translations: const _DutchTranslations());
    await tester.tap(find.bySemanticsLabel('Afspelen'));
    await tester.pump();
    platform.initialize(0);
    await tester.pump();
    await tester.pump();

    platform.reportPlaying(0, isPlaying: true);
    await tester.pump();

    expect(find.bySemanticsLabel('Pauzeren'), findsOneWidget);
  });

  testWidgets("a Video in a Modal's sheet labels its play button with the translations around the surface", (
    tester,
  ) async {
    installFakeVideoPlatform();
    await pumpSurface(
      tester,
      components: [
        {'id': 'root', 'component': 'Modal', 'trigger': 'open', 'content': 'clip'},
        {
          'id': 'open',
          'component': 'Button',
          'child': 'open_label',
          'action': {
            'event': {'name': 'open_clip'},
          },
        },
        {'id': 'open_label', 'component': 'Text', 'text': 'Watch'},
        {'id': 'clip', 'component': 'Video', 'url': _clip},
      ],
      translations: const _DutchTranslations(),
    );

    await tester.tap(find.text('Watch'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Afspelen'), findsOneWidget);
  });

  testWidgets('a Video play button is big enough to tap', (tester) async {
    installFakeVideoPlatform();
    final handle = tester.ensureSemantics();

    await _pumpVideo(tester, video: {'url': _clip});

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('a Video is 200 tall', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip});

    expect(tester.getSize(_box).height, 200.0);
  });

  testWidgets('a Video is as wide as it is given', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip}, width: 300);

    expect(tester.getSize(_box).width, 300.0);
  });

  testWidgets('a Video in a row that does not limit its width is 16 by 9', (tester) async {
    installFakeVideoPlatform();

    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'List',
          'direction': 'horizontal',
          'children': ['video'],
        },
        {'id': 'video', 'component': 'Video', 'url': _clip},
      ],
    );

    expect(tester.getSize(_box), const Size(200 * 16 / 9, 200));
  });

  testWidgets('a Video hides its poster from assistive technologies', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});

    expect(tester.widget<StreamNetworkImage>(find.byType(StreamNetworkImage)).props.excludeFromSemantics, isTrue);
  });

  testWidgets('a Video draws its play button in white over its poster', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});

    expect(tester.widget<Icon>(find.byIcon(Icons.play_circle_filled_rounded)).color, const Color(0xFFFFFFFF));
  });

  testWidgets('a Video that is paused offers to play it again', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();

    expect(find.bySemanticsLabel('Play'), findsOneWidget);
  });

  testWidgets('a Video plays again when the person taps play after pausing it', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);
    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    expect(platform.played.length, 2);
  });

  testWidgets('a Video shows how far it has played', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    platform.position = FakeVideoPlayerPlatform.videoDuration ~/ 2;
    await tester.pump(const Duration(seconds: 1));

    expect(_played(tester), 0.5);
  });

  testWidgets('a Video lets its player go when it is hidden', (tester) async {
    final platform = installFakeVideoPlatform();
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final host = AIUIHost(renderers: [const A2UIRenderer()], send: (action) async {});
    addTearDown(host.dispose);
    final document = AIUIPart(
      format: AIUIFormat.a2ui,
      version: A2UIRenderer.version,
      content: createSurface([
        {'id': 'root', 'component': 'Video', 'url': _clip},
      ]),
    );
    host.receive([
      AIMessage(id: 'reply', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
    ]);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: shown,
        builder: (context, isShown, child) => TickerMode(enabled: isShown, child: child!),
        child: surfaceApp(AIUIView(host: host, document: document, messageId: 'reply')),
      ),
    );
    await _playAndLoad(tester, platform);

    shown.value = false;
    await tester.pump();
    await _settle(tester);

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video makes one player when the person taps play twice at once', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});

    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    expect(platform.created, [_clip]);
  });

  testWidgets('a Video in a row beside text shrinks to fit the row', (tester) async {
    installFakeVideoPlatform();

    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['label', 'video'],
        },
        {'id': 'label', 'component': 'Text', 'text': 'Trailer'},
        {'id': 'video', 'component': 'Video', 'url': _clip},
      ],
    );

    expect(tester.getRect(_box).right, lessThanOrEqualTo(400.0));
  });

  testWidgets('a Video that plays can be measured without being laid out', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    final box = tester.renderObject(_box).parent! as RenderBox;

    expect(box.getDryLayout(const BoxConstraints(maxWidth: 300)), const Size(300, 200));
  });

  testWidgets('a Video shows its poster on black', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});

    expect(
      tester.widget<ColoredBox>(find.descendant(of: _box, matching: find.byType(ColoredBox)).first).color,
      const Color(0xFF000000),
    );
  });

  testWidgets('a Video draws a shadow under its play button over a poster', (tester) async {
    installFakeVideoPlatform();

    await _pumpVideo(tester, video: {'url': _clip, 'posterUrl': _poster});

    expect(tester.widget<Icon>(find.byIcon(Icons.play_circle_filled_rounded)).shadows, isNotEmpty);
  });

  testWidgets('a Video shows its play button again when it cannot start playing', (tester) async {
    final platform = installFakeVideoPlatform()..failsToPlay = true;
    await _pumpVideo(tester, video: {'url': _clip});

    await _playAndLoad(tester, platform);

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(
      (players: find.byType(Chewie).evaluate().length, play: find.bySemanticsLabel('Play').evaluate().length),
      (
        players: 0,
        play: 1,
      ),
    );
  });

  testWidgets('a Video shows its play button again when it cannot play again after a pause', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);
    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    platform.failsToPlay = true;

    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();
    await tester.pump();

    // The failure is reported, which a test of its own covers.
    tester.takeException();

    expect(find.byType(Chewie), findsNothing);
  });

  testWidgets('a Video lets its player go when a screen is pushed over it', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    unawaited(_navigator(tester).push(MaterialPageRoute<void>(builder: (context) => const SizedBox.shrink())));
    await tester.pumpAndSettle();
    await _settle(tester);

    expect(platform.disposed, [0]);
  });

  testWidgets('a Video does not play on its own when the screen over it is popped', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);
    final navigator = _navigator(tester);
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (context) => const SizedBox.shrink())));
    await tester.pumpAndSettle();

    navigator.pop();
    await tester.pumpAndSettle();

    expect(
      (
        created: platform.created.length,
        played: platform.played.length,
        play: find.bySemanticsLabel('Play').evaluate().length,
      ),
      (created: 1, played: 1, play: 1),
    );
  });

  testWidgets('a Video plays on under a bottom sheet', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await _playAndLoad(tester, platform);

    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.byType(Chewie)),
        builder: (context) => const SizedBox(height: 100),
      ),
    );
    await tester.pumpAndSettle();
    await _settle(tester);

    expect(
      (disposed: platform.disposed.length, players: find.byType(Chewie).evaluate().length),
      (disposed: 0, players: 1),
    );
  });

  testWidgets('a Video does not play a video that loads after its URL changed', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
      data: {'trailer': _clip},
    );
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    await surface.apply([updateData('/trailer', 'https://example.com/other.mp4')]);
    platform.initialize(0);
    await tester.pump();
    await tester.pump();
    await _settle(tester);

    expect(
      (
        played: platform.played.length,
        disposed: platform.disposed.length,
        players: find.byType(Chewie).evaluate().length,
        play: find.bySemanticsLabel('Play').evaluate().length,
      ),
      (played: 0, disposed: 1, players: 0, play: 1),
    );
  });

  testWidgets('a Video keeps playing when its surface rebuilds with the same URL', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
      data: {'trailer': _clip},
    );
    await _playAndLoad(tester, platform);

    await surface.apply([updateData('/trailer', _clip)]);
    await tester.pump();
    await _settle(tester);

    expect(
      (
        created: platform.created.length,
        played: platform.played.length,
        disposed: platform.disposed.length,
        players: find.byType(Chewie).evaluate().length,
      ),
      (created: 1, played: 1, disposed: 0, players: 1),
    );
  });

  testWidgets('a Video reports a video that fails to load', (tester) async {
    final platform = installFakeVideoPlatform();
    await _pumpVideo(tester, video: {'url': _clip});
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();

    platform.fail(0);
    await tester.pump();

    expect(tester.takeException(), isA<PlatformException>());
  });

  testWidgets('a Video reports a video that cannot start playing', (tester) async {
    final platform = installFakeVideoPlatform()..failsToPlay = true;
    await _pumpVideo(tester, video: {'url': _clip});

    await _playAndLoad(tester, platform);

    expect(tester.takeException(), isA<PlatformException>());
  });

  testWidgets('a Video does not report the failure of a player it let go of', (tester) async {
    final platform = installFakeVideoPlatform();
    final surface = await _pumpVideo(
      tester,
      video: {
        'url': {'@path': '/trailer'},
      },
      data: {'trailer': _clip},
    );
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();
    await surface.apply([updateData('/trailer', 'https://example.com/other.mp4')]);

    platform.fail(0);
    await tester.pump();
    await _settle(tester);

    expect(tester.takeException(), isNull);
  });
}

// The navigator the surface shows in.
NavigatorState _navigator(WidgetTester tester) => Navigator.of(tester.element(_box));

// The box a Video draws in, with the corners of fields.
final _box = find.byWidgetPredicate(
  (widget) => widget is ClipRRect && widget.borderRadius == BorderRadius.circular(StreamTheme.light().radius.xl.x),
);

// How much of the bar under a Video that plays is filled in the accent color.
double? _played(WidgetTester tester) {
  final played = find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == lightColors.accentPrimary);
  final bar = find.ancestor(of: played, matching: find.byType(FractionallySizedBox)).first;
  return tester.widget<FractionallySizedBox>(bar).widthFactor;
}

// Shows a surface whose root is a Video with the properties [video].
Future<TestSurface> _pumpVideo(
  WidgetTester tester, {
  required Map<String, Object?> video,
  Map<String, Object?> data = const {},
  A2UIMediaUrl mediaUrl = A2UIRenderer.webUrl,
  double width = 400,
  A2UITranslations? translations,
}) {
  return pumpSurface(
    tester,
    components: [
      {'id': 'root', 'component': 'Video', ...video},
    ],
    data: data,
    mediaUrl: mediaUrl,
    width: width,
    translations: translations,
  );
}

// Taps play and lets the video load.
Future<void> _playAndLoad(WidgetTester tester, FakeVideoPlayerPlatform platform) async {
  await tester.tap(find.bySemanticsLabel('Play'));
  await tester.pump();
  platform.initialize(0);
  await tester.pump();
  await tester.pump();
}

// Lets the video plugin finish what it was asked, such as letting a player
// go, which it does outside the test's clock.
Future<void> _settle(WidgetTester tester) => tester.runAsync(pumpEventQueue);

// The URL [url] has on a proxy host.
Uri _throughProxy(Uri url) => url.replace(host: 'proxy.example.com');

// The URL the poster loads from.
String _posterUrl(WidgetTester tester) {
  return tester.widget<StreamNetworkImage>(find.byType(StreamNetworkImage)).props.url;
}

class _DutchTranslations implements A2UITranslations {
  const _DutchTranslations();

  @override
  String get playMedia => 'Afspelen';

  @override
  String get pauseMedia => 'Pauzeren';
}
