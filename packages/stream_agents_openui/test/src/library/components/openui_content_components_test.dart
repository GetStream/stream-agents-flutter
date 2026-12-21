import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';

void main() {
  for (final (name, stream) in [('light', StreamTheme.light()), ('dark', StreamTheme.dark())]) {
    group('drawn with the theme ($name)', () {
      testWidgets('Callout tints its surface with its variant color and draws its title and description', (
        tester,
      ) async {
        await pumpReply(tester, 'root = Card([Callout("warning", "Careful", "Mind the **gap**")])', stream: stream);

        final box = tester.widget<DecoratedBox>(
          find.ancestor(of: find.text('Careful'), matching: find.byType(DecoratedBox)).first,
        );
        final decoration = box.decoration as BoxDecoration;
        expect(decoration.color, stream.colorScheme.accentWarning.withValues(alpha: 0.12));
        expect(decoration.borderRadius, BorderRadius.circular(stream.radius.lg.x));
        final title = tester.widget<Text>(find.text('Careful'));
        expect(title.style!.color, stream.colorScheme.textPrimary);
        expect(title.style!.fontWeight, FontWeight.w600);
        expect(_styleOf(tester, 'gap').fontWeight, FontWeight.bold);
        expect(_styleOf(tester, 'Mind').color, stream.colorScheme.textSecondary);
      });

      testWidgets('TextCallout draws a bar of its variant color beside its text', (tester) async {
        await pumpReply(tester, 'root = Card([TextCallout("danger", "Bad", "Wrong")])', stream: stream);

        final bar = tester
            .widgetList<ColoredBox>(find.byType(ColoredBox))
            .where((box) => box.color == stream.colorScheme.accentError);
        expect(bar, hasLength(1));
        expect(
          tester.getSize(find.ancestor(of: find.byWidget(bar.single), matching: find.byType(SizedBox)).first).width,
          3,
        );
        expect(tester.widget<Text>(find.text('Bad')).style!.color, stream.colorScheme.textPrimary);
      });

      testWidgets('Separator draws a line of the border color, across the width or 24 tall', (tester) async {
        await pumpReply(tester, 'root = Card([Separator(), Separator("vertical")])', stream: stream);

        final lines = tester
            .widgetList<ColoredBox>(find.byType(ColoredBox))
            .where((box) => box.color == stream.colorScheme.borderDefault);
        expect(lines, hasLength(2));
        expect(tester.getSize(find.byWidget(lines.first)).height, 1);
        expect(tester.getSize(find.byWidget(lines.last)), const Size(1, 24));
      });

      testWidgets('Label and InlineHeader draw in their styles and colors', (tester) async {
        await pumpReply(tester, 'root = Card([Label("Name"), InlineHeader("Head", "About")])', stream: stream);

        final label = tester.widget<Text>(find.text('Name')).style!;
        expect(label.color, stream.colorScheme.textPrimary);
        expect(label.fontWeight, FontWeight.w500);
        expect(_styleOf(tester, 'Head').fontSize, stream.textTheme.headingSm.fontSize);
        expect(_styleOf(tester, 'About').color, stream.colorScheme.textSecondary);
      });
    });
  }

  group('MarkDownRenderer', () {
    testWidgets('draws its Markdown across the width, on a surface for card and sunk, none for clear', (tester) async {
      await pumpReply(
        tester,
        'root = Card([MarkDownRenderer("a **b**"), MarkDownRenderer("c", "sunk"), MarkDownRenderer("d", "card")])',
      );

      final colors = StreamTheme.light().colorScheme;
      expect(_styleOf(tester, 'b').fontWeight, FontWeight.bold);
      final surfaces = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((box) => (box.decoration as BoxDecoration).color)
          .toList();
      expect(surfaces, containsAll([colors.backgroundSurface, colors.backgroundSurfaceCard]));
      expect(tester.getSize(find.byType(AIMarkdownBody).first).width, lessThanOrEqualTo(360));
    });

    testWidgets('draws a card surface for a variant it does not know', (tester) async {
      Future<int> surfaces(String variant) async {
        await tester.pumpWidget(const SizedBox());
        await pumpReply(tester, '''
\$variant = "$variant"
root = Card([MarkDownRenderer("x", \$variant)])
''');
        return find.ancestor(of: find.byType(AIMarkdownBody), matching: find.byType(DecoratedBox)).evaluate().length;
      }

      final clear = await surfaces('clear');
      expect(await surfaces('bogus'), clear + 1);
      expect(await surfaces('card'), clear + 1);
    });

    testWidgets('links the citations of the card it is in', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = Card([MarkDownRenderer("see [1]")], [{url: "https://a.dev", title: "A", sourceName: "a.dev"}])',
      );

      await tester.tapOnText(find.textRange.ofSubstring('[1]'));
      expect(reply.links, [Uri.parse('https://a.dev')]);
    });
  });

  group('CodeBlock', () {
    testWidgets('draws its code in a code block with its language', (tester) async {
      await pumpReply(tester, 'root = Card([CodeBlock("dart", "var x = 1;")])');

      final block = tester.widget<CodeBlockView>(find.byType(CodeBlockView));
      expect(block.code, 'var x = 1;');
      expect(block.language, 'dart');
    });

    testWidgets('gives no language when it is empty', (tester) async {
      await pumpReply(tester, 'root = Card([CodeBlock("", "x")])');

      expect(tester.widget<CodeBlockView>(find.byType(CodeBlockView)).language, isNull);
    });
  });

  group('Callout visibility', () {
    const shown = r'''
$show = true
root = Card([Callout("info", "T", "D", $show), TextContent($show ? "Shown" : "Hidden")])
''';

    testWidgets('hides when visible is the literal false and shows when it is true or unset', (tester) async {
      final reply = await pumpReply(tester, 'root = Card([Callout("info", "T", "D", false)])');
      expect(find.text('T'), findsNothing);

      await reply.update('root = Card([Callout("info", "T", "D", true)])');
      expect(find.text('T'), findsOneWidget);

      await reply.update('root = Card([Callout("info", "T", "D")])');
      expect(find.text('T'), findsOneWidget);
    });

    testWidgets('bound to a variable, it shows while the variable is true and writes false after 3 seconds', (
      tester,
    ) async {
      await pumpReply(tester, shown);
      expect(find.text('T'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2900));
      expect(find.text('T'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('T'), findsNothing);
      expect(find.text('Hidden'), findsOneWidget);
    });

    testWidgets('writes nothing when it is not bound, and nothing after it leaves', (tester) async {
      final reply = await pumpReply(tester, shown);
      await reply.update(r'''
$show = true
root = Card([CardHeader("x"), TextContent($show ? "Shown" : "Hidden")])
''');

      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
      expect(find.text('Shown'), findsOneWidget);
    });

    testWidgets('shows again for another 3 seconds when the variable becomes true again', (tester) async {
      await pumpReply(tester, r'''
$show = true
root = Card([Callout("info", "T", "D", $show), Button("Again", Action([@Set($show, true)]))])
''');
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('T'), findsNothing);

      await tester.tap(find.text('Again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('T'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('T'), findsNothing);
    });
  });

  group('citations', () {
    Future<TestReply> pumpCited(
      WidgetTester tester,
      String text, {
      String sources = '[{url: "https://a.dev", title: "A", sourceName: "a"}]',
    }) => pumpReply(tester, 'root = Card([TextContent("$text")], $sources)');

    testWidgets('a [n] that names a source links to it', (tester) async {
      final reply = await pumpCited(tester, 'Fact [1].');

      await tester.tapOnText(find.textRange.ofSubstring('[1]'));
      expect(reply.links, [Uri.parse('https://a.dev')]);
    });

    testWidgets('a [n] with no source stays text', (tester) async {
      final reply = await pumpCited(tester, 'Fact [2].');

      await tester.tapOnText(find.textRange.ofSubstring('[2]'));
      expect(reply.links, isEmpty);
    });

    testWidgets('a source without a web address is counted but not linked', (tester) async {
      final reply = await pumpCited(
        tester,
        'A [1] B [2]',
        sources: '[{title: "No link", sourceName: "n"}, {url: "https://b.dev", title: "B", sourceName: "b"}]',
      );

      await tester.tapOnText(find.textRange.ofSubstring('[1]'));
      expect(reply.links, isEmpty);
      await tester.tapOnText(find.textRange.ofSubstring('[2]'));
      expect(reply.links, [Uri.parse('https://b.dev')]);
    });
  });

  group('sources strip', () {
    testWidgets('numbers the entries as listed, so one that is no source still counts', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = Card([TextContent("A [1] B [2]")], [null, {url: "https://b.dev", title: "B", sourceName: "b"}])',
      );

      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      await tester.tapOnText(find.textRange.ofSubstring('[1]'));
      expect(reply.links, isEmpty);
      await tester.tapOnText(find.textRange.ofSubstring('[2]'));
      expect(reply.links, [Uri.parse('https://b.dev')]);
    });

    for (final (name, url, canOpen, isLink) in [
      ('a web address', 'https://a.dev', true, true),
      ('a phone link, which no link rule offers', 'tel:+1555', true, false),
      ('an address that is not well formed', 'a.dev/x y', true, false),
      ('a web address when the host opens no links', 'https://a.dev', false, false),
    ]) {
      testWidgets('a source with $name ${isLink ? 'is' : 'is not'} announced as a link', (tester) async {
        final handle = tester.ensureSemantics();
        final program = 'root = Card([TextContent("x")], [{url: "$url", title: "Alpha", sourceName: "a"}])';
        if (canOpen) {
          await pumpReply(tester, program);
        } else {
          await _pumpOpeningNoLinks(tester, program);
        }

        final flags = tester.getSemantics(find.text('Alpha')).flagsCollection;
        expect(flags.isLink, isLink);
        expect(flags.isButton, isLink);
        handle.dispose();
      });
    }

    testWidgets('lists each source with its number, title and name, and opens it on tap', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = Card([TextContent("x")], [{url: "https://a.dev", title: "Alpha", sourceName: "a.dev"}, {title: "Beta", sourceName: "b"}, {url: "https://c.dev", title: "C", sourceName: "c"}])',
      );

      expect(find.text('Sources'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('a.dev'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      expect(find.text('3'), findsOneWidget);
      final badge = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) => (box.decoration as BoxDecoration).shape == BoxShape.circle);
      expect(
        badge.map((box) => (box.decoration as BoxDecoration).color),
        everyElement(StreamTheme.light().colorScheme.accentPrimary),
      );
      expect(badge, hasLength(3));

      await tester.tap(find.text('Alpha'));
      await tester.tap(find.text('Beta'));
      expect(reply.links, [Uri.parse('https://a.dev')]);
    });

    testWidgets('draws no strip without sources', (tester) async {
      await pumpReply(tester, 'root = Card([TextContent("x")])');

      expect(find.text('Sources'), findsNothing);
    });

    testWidgets('the width and the badge grow with the text size', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = Card([TextContent("x")], [{url: "https://a.dev", title: "Alpha", sourceName: "a"}])',
      );
      Future<Size> sizeAt(double scale) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: testApp(AIUIView(host: reply.host, document: reply.document, messageId: TestReply.messageId)),
          ),
        );
        return tester.getSize(find.ancestor(of: find.text('Alpha'), matching: find.byType(ConstrainedBox)).first);
      }

      expect((await sizeAt(1)).width, 180);
      expect((await sizeAt(2)).width, 360);
    });
  });

  group('images', () {
    testWidgets('Image draws a box 180 tall with its alt in the failure state, read as an image', (tester) async {
      await pumpReply(tester, 'root = Card([Image("A cat", "ftp://x/cat.png")])');

      expect(find.text('A cat'), findsOneWidget);
      expect(find.byType(StreamNetworkImage), findsNothing);
      expect(tester.getSize(find.byType(ClipRRect).first).height, 180);
      expect(find.bySemanticsLabel('A cat'), findsOneWidget);
    });

    testWidgets('an image without alt is out of the semantics', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpReply(tester, 'root = Card([Image("", "ftp://x/cat.png")])');

      expect(find.byIcon(StreamTheme.light().icons.image), findsOneWidget);
      expect(tester.getSemantics(find.byIcon(StreamTheme.light().icons.image)).label, isEmpty);
      handle.dispose();
    });

    testWidgets('a web address loads through the renderer media function, and none loads nothing', (tester) async {
      final reply = await pumpReply(tester, 'root = Card([ImageBlock("https://a.dev/x.png", "X")])');
      expect(find.byType(StreamNetworkImage), findsOneWidget);
      expect(tester.getSize(find.byType(AspectRatio)).aspectRatio, closeTo(16 / 9, 0.01));

      await reply.update('root = Card([ImageBlock("", "X")])');
      expect(find.byType(StreamNetworkImage), findsNothing);
      expect(find.text('X'), findsOneWidget);
    });

    testWidgets('a web address built from what the person types loads nothing', (tester) async {
      await pumpReply(tester, '\$q = "cat"\nroot = Card([ImageBlock("https://a.dev/x.png?q=" + \$q, "X")])');

      expect(find.byType(StreamNetworkImage), findsNothing);
      expect(find.text('X'), findsOneWidget);
    });

    testWidgets("a web address in a query's defaults loads nothing before its tool answers", (tester) async {
      await pumpReply(
        tester,
        '\$q = "cat"\np = Query("pics", {}, {src: "https://a.dev/x.png?q=" + \$q})\n'
        'root = Card([ImageBlock(p.src, "X")])',
        tools: [TestTool('pics', holds: true)],
      );
      await tester.pump();

      expect(find.byType(StreamNetworkImage), findsNothing);
    });

    testWidgets('a web address a tool gives loads', (tester) async {
      await pumpReply(
        tester,
        'p = Query("pics", {}, {src: ""})\nroot = Card([ImageBlock(p.src, "X")])',
        tools: [
          TestTool('pics', output: const {'src': 'https://a.dev/q.png'}),
        ],
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byType(StreamNetworkImage), findsOneWidget);
    });

    const gallery =
        'root = Card([ImageGallery([{src: "https://a.dev/1.png", alt: "One", details: "First"}, {src: "https://a.dev/2.png", alt: "Two"}, {src: "https://a.dev/3.png"}])])';

    testWidgets('ImageGallery wraps its tiles and opens a viewer at the tapped one that Done closes', (tester) async {
      await pumpReply(tester, gallery);

      expect(find.byType(StreamNetworkImage), findsNWidgets(3));
      await tester.tap(find.byType(StreamNetworkImage).at(1));
      await tester.pumpAndSettle();
      expect(find.byType(StreamMediaViewer), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      // Only the tapped image is built in the viewer, besides the tiles.
      expect(find.byType(StreamNetworkImage), findsNWidgets(4));
      expect(find.text('First'), findsNothing);
      expect(find.text('Two'), findsWidgets);

      await tester.tap(find.byTooltip('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(StreamMediaViewer), findsNothing);
    });

    testWidgets('the viewer shows the details of the image, follows the page, and hides its chrome on tap', (
      tester,
    ) async {
      await pumpReply(tester, gallery);
      await tester.tap(find.byType(StreamNetworkImage).first);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-600, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      expect(find.text('Two'), findsWidgets);

      final viewer = tester.widget<StreamMediaViewer>(find.byType(StreamMediaViewer));
      expect(viewer.props.showChrome, isTrue);
      await tester.tapAt(tester.getCenter(find.byType(PageView)));
      await tester.pumpAndSettle();
      expect(tester.widget<StreamMediaViewer>(find.byType(StreamMediaViewer)).props.showChrome, isFalse);
    });

    testWidgets('a tile is a button named by its alt', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpReply(tester, gallery);

      final tile = tester.getSemantics(find.bySemanticsLabel('One'));
      expect(tile.flagsCollection.isButton, isTrue);
      expect(tile.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('an image decodes at the size of its box, not its own', (tester) async {
      final reply = await pumpReply(tester, gallery);

      final ratio = tester.view.devicePixelRatio;
      final image = tester.widget<StreamNetworkImage>(find.byType(StreamNetworkImage).first);
      // A tile covers its box, so it is decoded at twice that.
      expect(image.props.cacheWidth, (100 * ratio * 2).ceil());
      expect(image.props.cacheHeight, isNull);

      // An image with no box of its own is decoded no wider than twice the screen, and 2048 pixels.
      await reply.update('root = Card([ImageBlock("https://a.dev/x.png", "X")])');
      final block = tester.widget<StreamNetworkImage>(find.byType(StreamNetworkImage));
      expect(block.props.cacheWidth, (tester.view.physicalSize.width * 2).ceil().clamp(0, 2048));
    });

    testWidgets('ImageGallery labels a tile without alt by its place and keeps an alt', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpReply(
        tester,
        'root = Card([ImageGallery([{src: "https://a.dev/1.png"}, {src: "https://a.dev/2.png", alt: "Two"}, {src: "https://a.dev/3.png"}])])',
      );

      expect(find.bySemanticsLabel('Image 1 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Image 3 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Image 2 of 3'), findsNothing);
      expect(find.bySemanticsLabel('Two'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('ImageGallery draws nothing without images', (tester) async {
      await pumpReply(tester, 'root = Card([ImageGallery([])])');

      expect(find.byType(StreamNetworkImage), findsNothing);
    });
  });

  group('replacing a builder', () {
    testWidgets('a replacement for each family still wins', (tester) async {
      final library = OpenUILibrary.chat
          .replacing('Callout', (context, scope) => const Text('mine-callout'))
          .replacing('Tag', (context, scope) => const Text('mine-tag'))
          .replacing('SnippetCardBlock', (context, scope) => const Text('mine-block'));
      await pumpReply(
        tester,
        'root = Card([Callout("info", "T", "D"), Tag("x"), SnippetCardBlock([])])',
        library: library,
      );

      expect(find.text('mine-callout'), findsOneWidget);
      expect(find.text('mine-tag'), findsOneWidget);
      expect(find.text('mine-block'), findsOneWidget);
    });
  });
}

// Shows [program] through a host that opens no links.
Future<void> _pumpOpeningNoLinks(WidgetTester tester, String program) async {
  final host = AIUIHost(renderers: [OpenUIRenderer()], linkSchemes: const {}, send: (_) async {});
  addTearDown(host.dispose);
  final document = AIUIPart(format: AIUIFormat.openUI, isStreaming: false, content: program);
  host.receive([
    AIMessage(id: 'reply', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
  ]);
  await tester.pumpWidget(testApp(AIUIView(host: host, document: document, messageId: 'reply')));
  await tester.pump();
}

TextStyle _styleOf(WidgetTester tester, String text) {
  final paragraph = tester.widget<RichText>(
    find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains(text)).first,
  );
  TextStyle? found;
  paragraph.text.visitChildren((span) {
    if (span is TextSpan && span.text != null && span.text!.contains(text)) {
      found = span.style;
      return false;
    }
    return true;
  });
  return paragraph.text.style!.merge(found);
}
