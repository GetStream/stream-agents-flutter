// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

Finder networkImage(String url) => find.byWidgetPredicate(
  (widget) =>
      widget is Image && widget.image is NetworkImage && (widget.image as NetworkImage).url == url,
);

void main() {
  group('AIMarkdownImageLoading', () {
    final taps = <String?>[];
    setUp(taps.clear);

    Future<void> pumpReply(
      WidgetTester tester,
      String reply, [
      AIMarkdownImageLoading loading = AIMarkdownImageLoading.never,
    ]) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AIMarkdownBody(
            data: reply,
            imageLoading: loading,
            onTapLink: (_, href, _) => taps.add(href),
          ),
        ),
      ),
    );

    testWidgets('loads no image by default, and shows a link to its address instead', (
      tester,
    ) async {
      await pumpReply(tester, '![a chart](https://images.example.com/chart.png)');

      expect(find.byType(Image), findsNothing);
      await tester.tap(find.text('Image: a chart', findRichText: true));
      expect(taps, ['https://images.example.com/chart.png']);
    });

    testWidgets('names the host when the image has no description', (tester) async {
      await pumpReply(tester, '![](https://images.example.com/chart.png)');

      expect(find.byType(Image), findsNothing);
      expect(find.text('Image: images.example.com', findRichText: true), findsOneWidget);
    });

    testWidgets('loads only the HTTPS images of the hosts it names', (tester) async {
      await pumpReply(
        tester,
        '![allowed](https://images.example.com/a.png)\n\n'
        '![plain](http://images.example.com/b.png)\n\n'
        '![elsewhere](https://tracker.example.net/c.png)\n\n'
        '![prefixed](https://evilimages.example.com/d.png)\n\n'
        '![suffixed](https://images.example.com.evil.net/e.png)\n\n'
        '![subdomain](https://cdn.images.example.com/f.png)',
        AIMarkdownImageLoading.hosts(const {'Images.Example.com'}),
      );

      expect(find.byType(Image), findsOneWidget);
      expect(networkImage('https://images.example.com/a.png'), findsOneWidget);
      for (final label in ['plain', 'elsewhere', 'prefixed', 'suffixed', 'subdomain']) {
        await tester.tap(find.text('Image: $label', findRichText: true));
      }
      expect(taps, [
        'http://images.example.com/b.png',
        'https://tracker.example.net/c.png',
        'https://evilimages.example.com/d.png',
        'https://images.example.com.evil.net/e.png',
        'https://cdn.images.example.com/f.png',
      ]);
    });

    test('is equal to a hosts policy made again with the same hosts', () {
      expect(
        AIMarkdownImageLoading.hosts(const {'images.example.com', 'cdn.example.com'}),
        AIMarkdownImageLoading.hosts(const {'CDN.example.com', 'images.example.com'}),
      );
      expect(
        AIMarkdownImageLoading.hosts(const {'images.example.com'}),
        isNot(AIMarkdownImageLoading.hosts(const {'cdn.example.com'})),
      );
    });

    testWidgets('never loads a file, an asset or inline data, even when told to load anything', (
      tester,
    ) async {
      await pumpReply(
        tester,
        '![path](/data/user/0/app/secret.png)\n\n'
        '![file](file:///tmp/secret.png)\n\n'
        '![asset](resource:assets/logo.png)\n\n'
        '![inline](data:image/gif;base64,R0lGODlhAQABAAAAACw=)',
        AIMarkdownImageLoading.custom((_) => true),
      );

      expect(find.byType(Image), findsNothing);
      for (final label in ['path', 'file', 'asset', 'inline']) {
        await tester.tap(find.text('Image: $label', findRichText: true));
      }
      expect(taps, isEmpty);
    });

    testWidgets('never loads an HTTPS address with no host, even when told to load anything', (
      tester,
    ) async {
      await pumpReply(
        tester,
        '![hostless](https:/a.png)',
        AIMarkdownImageLoading.custom((_) => true),
      );

      expect(find.byType(Image), findsNothing);
      expect(find.text('Image: hostless', findRichText: true), findsOneWidget);
    });

    testWidgets('does not print an inline image\'s data when it has no description', (
      tester,
    ) async {
      const payload = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk';
      await pumpReply(tester, '![](data:image/png;base64,$payload)');

      expect(find.text('Image', findRichText: true), findsOneWidget);
      expect(find.textContaining(payload, findRichText: true), findsNothing);
    });

    testWidgets('shows the description as it was written', (tester) async {
      await pumpReply(
        tester,
        '![Today\'s "forecast" <v2> & more](https://images.example.com/a.png)',
      );

      expect(
        find.text('Image: Today\'s "forecast" <v2> & more', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('opens the link an image sits in, not the image', (tester) async {
      await pumpReply(
        tester,
        '[![build](https://badges.example.com/build.svg)](https://github.com/acme/repo)',
      );

      await tester.tap(find.text('Image: build', findRichText: true));
      expect(taps, ['https://github.com/acme/repo']);
    });

    testWidgets('opens the link an image sits in, however deep in its text', (tester) async {
      await pumpReply(
        tester,
        '[**![build](https://badges.example.com/build.svg)**](https://outer.example.com)',
      );

      await tester.tap(find.text('Image: build', findRichText: true));
      expect(taps, ['https://outer.example.com']);
    });

    testWidgets('blocks a reference-style image too', (tester) async {
      await pumpReply(tester, '![a chart][chart]\n\n[chart]: https://images.example.com/chart.png');

      expect(find.byType(Image), findsNothing);
      expect(find.text('Image: a chart', findRichText: true), findsOneWidget);
    });

    testWidgets('loads the HTTPS images its own check accepts, and no others', (tester) async {
      await pumpReply(
        tester,
        '![public](https://images.example.com/public/a.png)\n\n'
        '![private](https://images.example.com/private/b.png)',
        AIMarkdownImageLoading.custom((url) => url.path.startsWith('/public/')),
      );

      expect(find.byType(Image), findsOneWidget);
      expect(networkImage('https://images.example.com/public/a.png'), findsOneWidget);
      expect(find.text('Image: private', findRichText: true), findsOneWidget);
    });
  });

  group('AgentSessionView', () {
    testWidgets('loads the images of replies that imageLoading allows, as soon as it changes', (
      tester,
    ) async {
      final session = AgentSessionController.preview(
        messages: [
          AIMessage(
            id: 'a1',
            role: MessageRole.assistant,
            text: '![a chart](https://images.example.com/chart.png)',
          ),
        ],
      );
      addTearDown(session.dispose);
      Widget buildChat(AIMarkdownImageLoading loading) => MaterialApp(
        home: Scaffold(
          body: AgentSessionView(controller: session, imageLoading: loading),
        ),
      );
      final chart = networkImage('https://images.example.com/chart.png');

      await tester.pumpWidget(buildChat(AIMarkdownImageLoading.never));
      await tester.pump();
      expect(chart, findsNothing);
      expect(find.text('Image: a chart', findRichText: true), findsOneWidget);

      await tester.pumpWidget(
        buildChat(AIMarkdownImageLoading.hosts(const {'images.example.com'})),
      );
      await tester.pump();
      expect(chart, findsOneWidget);
    });
  });
}
