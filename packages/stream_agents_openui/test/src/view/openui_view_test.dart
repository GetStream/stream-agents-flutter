import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../openui_test_reply.dart';

const _card = 'root = Card([CardHeader("Title", "Sub"), TextContent("Body")])';

const _loading = '$_card\nq = Query("list", {}, null)';

// Pumps a reply of [_loading] whose query waits on the app's `list` tool.
Future<(TestReply, TestTool)> _pumpLoading(
  WidgetTester tester, {
  OpenUIThemeData? theme,
  StreamTheme? stream,
  StreamComponentBuilders? builders,
}) async {
  final list = TestTool('list', holds: true);
  final reply = await pumpReply(tester, _loading, tools: [list], theme: theme, stream: stream, builders: builders);
  return (reply, list);
}

// Pumps [reply]'s view again, inside [wrap], under [stream].
Future<void> _repump(
  WidgetTester tester,
  TestReply reply, {
  Widget Function(Widget view)? wrap,
  StreamTheme? stream,
}) async {
  final view = AIUIView(host: reply.host, document: reply.document, messageId: TestReply.messageId);
  await tester.pumpWidget(testApp(wrap?.call(view) ?? view, stream: stream));
}

void main() {
  testWidgets('draws nothing while the program has no root', (tester) async {
    await pumpReply(tester, 'root = Ca', isStreaming: true);

    expect(find.byType(AIUIEntrance), findsNothing);
    expect(tester.getSize(find.byType(AIUIView)).height, 0);
  });

  testWidgets('draws the program and follows it as the reply streams', (tester) async {
    final reply = await pumpReply(tester, 'root = Card([CardHeader("Title")])', isStreaming: true);

    expect(find.text('Title'), findsOneWidget);
    await reply.update(_card, isStreaming: false);
    expect(find.text('Sub'), findsOneWidget);
    expect(find.text('Body', findRichText: true), findsOneWidget);
  });

  testWidgets('each component comes in with its own entrance, and a type without a builder draws nothing', (
    tester,
  ) async {
    await pumpReply(tester, 'root = Card([CardHeader("Title"), Col("x", []), TextContent("Body")])');

    // The card, its header and its text; the column has no builder.
    expect(find.byType(AIUIEntrance), findsNWidgets(3));
    expect(find.ancestor(of: find.text('Title'), matching: find.byType(AIUIEntrance)), findsNWidgets(2));
  });

  testWidgets('a component keeps its state when an item before it arrives later', (tester) async {
    final reply = await pumpReply(tester, 'root = Card([a, b])\nb = TextContent("B")', isStreaming: true);
    final before = tester.element(find.byType(AIMarkdownBody));

    await reply.update('root = Card([a, b])\nb = TextContent("B")\na = TextContent("A")', isStreaming: false);

    final markdown = find.byType(AIMarkdownBody);
    expect(markdown, findsNWidgets(2));
    expect(tester.element(markdown.last), same(before));
    expect(find.descendant(of: markdown.last, matching: find.text('B', findRichText: true)), findsOneWidget);
  });

  testWidgets('the same statement placed twice draws twice', (tester) async {
    await pumpReply(tester, 'root = Card([h, h])\nh = CardHeader("Twice")');

    expect(find.text('Twice'), findsNWidgets(2));
  });

  testWidgets("keeps the app's icon theme", (tester) async {
    late IconThemeData inside;
    final library = OpenUILibrary.chat.replacing('CardHeader', (context, scope) {
      inside = IconTheme.of(context);
      return const SizedBox();
    });
    final reply = await pumpReply(tester, 'root = Card([CardHeader("t")])', library: library);

    await _repump(
      tester,
      reply,
      wrap: (view) => IconTheme(data: const IconThemeData(size: 40), child: view),
    );

    expect(inside.size, 40);
    expect(inside.color, StreamTheme.light().colorScheme.textPrimary);
  });

  group('a component type without a builder', () {
    testWidgets('is reported once per reply in debug builds', (tester) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      try {
        final reply = await pumpReply(tester, 'root = Card([Col("a", []), Col("b", []), Series("c", [])])');
        await reply.update('root = Card([Col("a", []), Series("c", []), TextContent("x")])');

        expect(logs.where((log) => log.contains("'Col'")), hasLength(1));
        expect(logs.where((log) => log.contains("'Series'")), hasLength(1));
        expect(logs, hasLength(2));

        await pumpReply(tester, 'root = Card([Col("a", [])])');
        expect(logs.where((log) => log.contains("'Col'")), hasLength(2));
      } finally {
        // Restored before the test ends, where Flutter checks it.
        debugPrint = original;
      }
    });
  });

  group('while a query is loading', () {
    testWidgets('dims the view and shows a 16 px spinner at its top end, until it loads', (tester) async {
      final (_, list) = await _pumpLoading(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0.7);
      final spinner = find.byType(StreamLoadingSpinner);
      expect(spinner, findsOneWidget);
      expect(tester.getSize(spinner), const Size(16, 16));
      final view = tester.getRect(find.byType(AIUIView));
      final spacing = StreamTheme.light().spacing.xs;
      expect(tester.getTopRight(spinner), view.topRight + Offset(-spacing, spacing));

      list.runs.single.answer.complete(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
      expect(find.byType(StreamLoadingSpinner), findsNothing);
    });

    testWidgets('puts the spinner at the top left in a right-to-left layout', (tester) async {
      final (reply, _) = await _pumpLoading(tester);

      await _repump(
        tester,
        reply,
        wrap: (view) => Directionality(textDirection: TextDirection.rtl, child: view),
      );

      final spacing = StreamTheme.light().spacing.xs;
      expect(
        tester.getTopLeft(find.byType(StreamLoadingSpinner)),
        tester.getTopLeft(find.byType(AIUIView)) + Offset(spacing, spacing),
      );
    });
  });

  testWidgets('a change of the Stream theme reaches the design system components inside', (tester) async {
    final (reply, _) = await _pumpLoading(tester);
    await _repump(tester, reply);
    expect(_spinnerTheme(tester).colorScheme.accentPrimary, StreamTheme.light().colorScheme.accentPrimary);

    await _repump(tester, reply, stream: StreamTheme.dark());
    // The app animates to its new theme.
    await tester.pump(const Duration(seconds: 1));
    expect(_spinnerTheme(tester).colorScheme.accentPrimary, StreamTheme.dark().colorScheme.accentPrimary);
  });

  testWidgets("an app's dark Stream theme and its brand reach the design system components inside", (tester) async {
    const brand = Color(0xFF8E24AA);
    await _pumpLoading(
      tester,
      stream: StreamTheme(colorScheme: StreamColorScheme.dark(accentPrimary: brand)),
    );

    final colors = _spinnerTheme(tester).colorScheme;
    expect(colors.accentPrimary, brand);
    expect(colors.borderActive, brand, reason: "a focused field's outline");
    expect(colors.accentError, StreamColorScheme.dark().accentError);
  });

  testWidgets("the renderer theme's colors win over the Stream theme's", (tester) async {
    const teal = Color(0xFF008080);
    await _pumpLoading(
      tester,
      theme: const OpenUIThemeData(accent: teal),
      stream: StreamTheme(colorScheme: StreamColorScheme.light(accentPrimary: const Color(0xFF8E24AA))),
    );

    expect(_spinnerTheme(tester).colorScheme.accentPrimary, teal);
    expect(_spinnerTheme(tester).colorScheme.borderActive, teal, reason: "a focused field's outline");
  });

  testWidgets('the renderer theme restyles the design system components inside', (tester) async {
    const teal = Color(0xFF008080);
    const theme = OpenUIThemeData(
      accent: teal,
      border: teal,
      mSpacing: 99,
      pillCornerRadius: 7,
      body: TextStyle(fontSize: 31),
    );
    await _pumpLoading(tester, theme: theme);

    final stream = _spinnerTheme(tester);
    expect(stream.colorScheme.accentPrimary, teal);
    expect(stream.colorScheme.borderDefault, teal);
    expect(stream.spacing.sm, 99);
    expect(stream.radius.max, const Radius.circular(7));
    expect(stream.textTheme.bodyDefault.fontSize, 31);
  });

  testWidgets('a partial text style replaces the design system style as a whole, as it does in OpenUI components', (
    tester,
  ) async {
    const style = TextStyle(fontSize: 31);
    const theme = OpenUIThemeData(
      title: style,
      heading: style,
      body: style,
      bodySmall: style,
      caption: style,
    );
    await _pumpLoading(tester, theme: theme);

    // The theme the reply gives, before StreamTheme.of adds the app's font.
    final text = Theme.of(tester.element(find.byType(StreamLoadingSpinner))).extension<StreamTheme>()!.textTheme;
    final light = StreamTheme.light().textTheme;
    // The design system's own text colors stay.
    expect(text.headingMd, style.copyWith(color: light.headingMd.color));
    expect(text.headingSm, style.copyWith(color: light.headingSm.color));
    expect(text.bodyDefault, style.copyWith(color: light.bodyDefault.color));
    expect(text.captionDefault, style.copyWith(color: light.captionDefault.color));
    expect(text.metadataDefault, style.copyWith(color: light.metadataDefault.color));
    expect(
      text.bodyEmphasis,
      style.copyWith(fontWeight: light.bodyEmphasis.fontWeight, color: light.bodyEmphasis.color),
    );
  });

  testWidgets("without a theme, the design system components inside take the app's Stream theme", (tester) async {
    await _pumpLoading(tester);

    final inside = Theme.of(tester.element(find.byType(StreamLoadingSpinner))).extension<StreamTheme>()!;
    final outside = StreamTheme.of(tester.element(find.byType(AIUIView)));
    expect(inside.colorScheme, outside.colorScheme);
    expect(inside.spacing, outside.spacing);
    expect(inside.radius, outside.radius);
    expect(inside.textTheme.bodyDefault, outside.textTheme.bodyDefault);
    expect(inside.textTheme.headingMd, outside.textTheme.headingMd);
    expect(inside.textTheme.captionDefault, outside.textTheme.captionDefault);
  });

  testWidgets("the app's design system component builders apply inside", (tester) async {
    await _pumpLoading(
      tester,
      builders: StreamComponentBuilders(loadingSpinner: (context, props) => const Text('app spinner')),
    );

    expect(find.text('app spinner'), findsOneWidget);
  });

  testWidgets('a reply that changes after its view is gone throws nothing', (tester) async {
    final reply = await pumpReply(tester, _card);
    await tester.pumpWidget(const SizedBox());

    await reply.update('root = Card([CardHeader("Other")])');

    expect(tester.takeException(), isNull);
  });

  testWidgets('each component is its own node for assistive technologies', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpReply(tester, _card);

    final header = tester.getSemantics(find.byType(MergeSemantics));
    expect(header.label, 'Title\nSub');
    expect(header.flagsCollection.isHeader, isTrue);
    final body = tester.getSemantics(find.text('Body', findRichText: true));
    expect(body.label, contains('Body'));
    expect(body, isNot(header));
    handle.dispose();
  });
}

// The design system's theme the loading spinner is drawn with.
StreamTheme _spinnerTheme(WidgetTester tester) => StreamTheme.of(tester.element(find.byType(StreamLoadingSpinner)));
