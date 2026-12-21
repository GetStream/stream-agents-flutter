import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';

void main() {
  for (final (name, stream) in [('light', StreamTheme.light()), ('dark', StreamTheme.dark())]) {
    group('drawn with the theme ($name)', () {
      final colors = stream.colorScheme;
      final text = stream.textTheme;

      testWidgets('Card is a bordered surface as wide as its space, with its children in a column', (tester) async {
        await pumpReply(tester, 'root = Card([CardHeader("A"), CardHeader("B")])', stream: stream);

        final box = find.byType(DecoratedBox).first;
        final decoration = tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
        expect(decoration.color, colors.backgroundSurfaceCard);
        expect(decoration.borderRadius, BorderRadius.circular(stream.radius.xl.x));
        final border = (decoration.border! as Border).top;
        expect(border.width, 0.5);
        expect(border.color, colors.borderDefault.withValues(alpha: colors.borderDefault.a * 0.6));
        expect(tester.getSize(box).width, 360);
        final padding = stream.spacing.md;
        expect(tester.getTopLeft(find.text('A')), tester.getTopLeft(box) + Offset(padding, padding));
        final gap = tester.getTopLeft(find.text('B')).dy - tester.getBottomLeft(find.text('A')).dy;
        expect(gap, stream.spacing.sm);
      });

      testWidgets('CardHeader draws its title and subtitle in their styles', (tester) async {
        await pumpReply(tester, 'root = Card([CardHeader("Title", "Sub")])', stream: stream);

        final title = _styleOf(tester, 'Title');
        expect(title.color, colors.textPrimary);
        expect(title.fontSize, text.headingMd.fontSize);
        expect(title.fontWeight, text.headingMd.fontWeight);
        final subtitle = _styleOf(tester, 'Sub');
        expect(subtitle.color, colors.textSecondary);
        expect(subtitle.fontSize, text.captionDefault.fontSize);
        final gap = tester.getTopLeft(find.text('Sub')).dy - tester.getBottomLeft(find.text('Title')).dy;
        expect(gap, stream.spacing.xxs);
      });

      testWidgets('TextContent draws its Markdown in body text of the primary color', (tester) async {
        await pumpReply(tester, 'root = Card([TextContent("Hello")])', stream: stream);

        final style = _styleOf(tester, 'Hello');
        expect(style.color, colors.textPrimary);
        expect(style.fontSize, text.bodyDefault.fontSize);
        expect(style.fontWeight, text.bodyDefault.fontWeight);
      });
    });
  }

  testWidgets('a theme given to the renderer restyles the components', (tester) async {
    const teal = Color(0xFF008080);
    const theme = OpenUIThemeData(
      surface: teal,
      text: teal,
      body: TextStyle(fontSize: 23),
    );
    await pumpReply(tester, 'root = Card([CardHeader("T"), TextContent("Hi")])', theme: theme);

    final card = find.ancestor(of: find.text('T'), matching: find.byType(DecoratedBox)).last;
    expect((tester.widget<DecoratedBox>(card).decoration as BoxDecoration).color, teal);
    expect(_styleOf(tester, 'T').color, teal);
    expect(_styleOf(tester, 'Hi').color, teal);
    expect(_styleOf(tester, 'Hi').fontSize, 23);
  });

  group('CardHeader', () {
    testWidgets('leaves out an empty title or subtitle, and draws nothing with neither', (tester) async {
      final reply = await pumpReply(tester, 'root = Card([CardHeader("", "Only")])');

      expect(find.byType(AIMarkdownBody), findsOneWidget);
      await reply.update('root = Card([CardHeader("", "")])');
      expect(find.byType(AIMarkdownBody), findsNothing);
      expect(find.byType(MergeSemantics), findsNothing);
    });
  });

  group('TextContent', () {
    final text = StreamTheme.light().textTheme;

    for (final (size, fontSize, weight) in [
      ('small', text.captionDefault.fontSize, text.captionDefault.fontWeight),
      ('large', text.headingMd.fontSize, text.bodyDefault.fontWeight),
      ('small-heavy', text.captionDefault.fontSize, FontWeight.w600),
      ('large-heavy', text.headingMd.fontSize, FontWeight.w700),
      ('default', text.bodyDefault.fontSize, text.bodyDefault.fontWeight),
    ]) {
      testWidgets('the size $size draws in its style', (tester) async {
        await pumpReply(tester, 'root = Card([TextContent("Hi", "$size")])');

        expect(_styleOf(tester, 'Hi').fontSize, fontSize);
        expect(_styleOf(tester, 'Hi').fontWeight, weight);
      });
    }

    testWidgets('draws Markdown', (tester) async {
      await pumpReply(tester, 'root = Card([TextContent("a **bold** b")])');

      expect(find.byType(AIMarkdownBody), findsOneWidget);
      expect(_styleOf(tester, 'bold').fontWeight, FontWeight.bold);
    });

    for (final (href, opens) in [
      ('https://getstream.io', true),
      ('http://getstream.io', true),
      ('mailto:hi@getstream.io', true),
      ('tel:+1555', false),
      ('whatsapp://send?text=hi', false),
      ('javascript:alert(1)', false),
      ('intent://scan#Intent;scheme=zxing;end', false),
      ('file:///etc/hosts', false),
      ('HTTPS://getstream.io', true),
      ('getstream.io', false),
      ('/docs', false),
      ('1http://getstream.io', false),
      ('-x://getstream.io', false),
    ]) {
      testWidgets('a link to $href ${opens ? 'goes to the host to open' : 'does not open'}', (tester) async {
        final reply = await pumpReply(tester, 'root = Card([TextContent("[go]($href)")])');

        await tester.tapOnText(find.textRange.ofSubstring('go'));
        expect(reply.links, opens ? [Uri.parse(href)] : isEmpty);
      });
    }

    testWidgets('a link takes the accent of a theme that changes it, and the design system link color otherwise', (
      tester,
    ) async {
      const program = 'root = Card([TextContent("[go](https://getstream.io)")])';
      await pumpReply(tester, program);
      expect(_styleOf(tester, 'go').color, StreamTheme.light().colorScheme.textLink);

      const red = Color(0xFFFF0000);
      await pumpReply(tester, program, theme: const OpenUIThemeData(accent: red));
      expect(_styleOf(tester, 'go').color, red);
    });

    testWidgets('a link does nothing when the host opens no links', (tester) async {
      final opened = <Uri>[];
      final host = AIUIHost(
        renderers: [OpenUIRenderer()],
        linkSchemes: const {},
        open: opened.add,
        send: (_) async {},
      );
      addTearDown(host.dispose);
      const document = AIUIPart(
        format: AIUIFormat.openUI,
        isStreaming: false,
        content: 'root = Card([TextContent("[go](https://getstream.io)")])',
      );
      host.receive([
        AIMessage(id: 'reply', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
      ]);
      await tester.pumpWidget(testApp(AIUIView(host: host, document: document, messageId: 'reply')));
      await tester.pump();

      await tester.tapOnText(find.textRange.ofSubstring('go'));
      expect(tester.takeException(), isNull);
      expect(opened, isEmpty);
    });
  });
}

// The style the text [text] is drawn with, inside rich text.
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
