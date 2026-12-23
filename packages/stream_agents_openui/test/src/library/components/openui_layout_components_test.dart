import 'dart:ui' show SemanticsRole, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';

final _standard = OpenUILibrary.standard;
final _light = StreamTheme.light();

Future<TestReply> _pump(WidgetTester tester, String program, {bool isStreaming = false, OpenUILibrary? library}) async {
  final reply = await pumpReply(tester, program, isStreaming: isStreaming, library: library ?? _standard);
  await tester.pump();
  return reply;
}

Future<void> _update(WidgetTester tester, TestReply reply, String program, {bool isStreaming = false}) async {
  await reply.update(program, isStreaming: isStreaming);
  await tester.pump();
}

// Shows [reply] again in a tree built anew, as when it scrolls back into view.
Future<void> _showAgain(WidgetTester tester, TestReply reply) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    testApp(reply.view()),
  );
}

class _Counted extends SingleChildRenderObjectWidget {
  const _Counted() : super(child: const SizedBox(height: 10));

  static int layouts = 0;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted();
}

class _RenderCounted extends RenderProxyBox {
  @override
  void performLayout() {
    _Counted.layouts++;
    super.performLayout();
  }
}

void main() {
  group('Stack', () {
    testWidgets('a column stretches its children, gap apart', (tester) async {
      await _pump(tester, 'root = Stack([TextContent("A"), TextContent("B")], "column", "l")');

      final a = tester.getRect(find.text('A'));
      final b = tester.getRect(find.text('B'));
      expect(b.top - a.bottom, greaterThanOrEqualTo(_light.spacing.md));
      final column = tester.widget<Column>(find.ancestor(of: find.text('A'), matching: find.byType(Column)).last);
      expect(column.crossAxisAlignment, CrossAxisAlignment.stretch);
    });

    testWidgets('a row of cards shares its width equally', (tester) async {
      await _pump(tester, 'root = Stack([Card([TextContent("A")]), Card([TextContent("B")])], "row", "none")');

      final cards = tester.widgetList<Expanded>(find.byType(Expanded));
      expect(cards, hasLength(greaterThanOrEqualTo(2)));
      final left = tester.getRect(find.ancestor(of: find.text('A'), matching: find.byType(DecoratedBox)).last);
      final right = tester.getRect(find.ancestor(of: find.text('B'), matching: find.byType(DecoratedBox)).last);
      expect(left.width, closeTo(right.width, 0.01));
      expect(left.width, closeTo(180, 0.01));
    });

    testWidgets('a row is laid out from the right in a right-to-left app', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Tag("A"), Tag("B")], "row")');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: testApp(
            Directionality(
              textDirection: TextDirection.rtl,
              child: reply.view(),
            ),
          ),
        ),
      );

      expect(tester.getCenter(find.text('A')).dx, greaterThan(tester.getCenter(find.text('B')).dx));
    });

    testWidgets('a wrapping row of cards is a grid of equal columns', (tester) async {
      await _pump(
        tester,
        'root = Stack([Card([TextContent("A")]), Card([TextContent("B")]), Card([TextContent("C")])], "row", "none", null, null, true)',
      );

      // 360 wide, 140 at least: two columns of 180, the third card below.
      expect(tester.getTopLeft(find.text('C')).dy, greaterThan(tester.getBottomLeft(find.text('A')).dy));
      expect(tester.getTopLeft(find.text('B')).dx, greaterThan(170));
    });

    testWidgets('a justified row spreads its children', (tester) async {
      await _pump(tester, 'root = Stack([Tag("A"), Tag("B")], "row", "none", null, "between")');

      expect(tester.getTopRight(find.text('B')).dx, greaterThan(340));
    });

    testWidgets('twelve nested stacks lay their content out once', (tester) async {
      final library = _standard.replacing('TextContent', (context, scope) => const _Counted());
      final program = StringBuffer('root = ');
      for (var i = 0; i < 12; i++) {
        program.write('Stack([');
      }
      program.write('TextContent("x")');
      for (var i = 0; i < 12; i++) {
        program.write('], "row")');
      }
      _Counted.layouts = 0;

      await _pump(tester, program.toString(), library: library);

      expect(find.byType(_Counted), findsOneWidget);
      expect(_Counted.layouts, 1);
    });
  });

  group('standard Card', () {
    testWidgets('draws its variant surface', (tester) async {
      await _pump(
        tester,
        'root = Stack([Card([TextContent("A")]), Card([TextContent("B")], "sunk"), Card([TextContent("C")], "clear")])',
      );

      BoxDecoration? surface(String text) => tester
          .widgetList<DecoratedBox>(find.ancestor(of: find.text(text), matching: find.byType(DecoratedBox)))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .where((decoration) => decoration.color != null)
          .firstOrNull;
      expect(surface('A')!.color, _light.colorScheme.backgroundSurfaceCard);
      expect(surface('A')!.borderRadius, BorderRadius.circular(_light.radius.xl.x));
      expect(surface('B')!.color, _light.colorScheme.backgroundSurface);
      expect(surface('C'), isNull);
    });
  });

  group('Tabs', () {
    const program =
        'root = Stack([Tabs([TabItem("a", "One", [TextContent("First")]), TabItem("b", "Two", [TextContent("Second")])])])';

    testWidgets('shows the first tab, and the one tapped', (tester) async {
      await _pump(tester, program);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);

      await tester.tap(find.text('Two'));
      await tester.pump();

      expect(find.text('Second'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Two')),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
          label: 'Two',
        ),
      );
      expect(tester.getSemantics(find.text('Two')).getSemanticsData().role, SemanticsRole.tab);
    });

    for (final (name, stream) in [('light', StreamTheme.light()), ('dark', StreamTheme.dark())]) {
      testWidgets("draws the bar in the theme's subtle fill, outlined, in $name mode", (tester) async {
        final colors = stream.colorScheme;
        await pumpReply(tester, program, library: _standard, stream: stream);

        BoxDecoration decorationOf(String label, int index) =>
            tester
                    .widget<DecoratedBox>(
                      find.ancestor(of: find.text(label), matching: find.byType(DecoratedBox)).at(index),
                    )
                    .decoration
                as BoxDecoration;

        // The pill of the selected tab, then the bar around all the tabs.
        final pill = decorationOf('One', 0);
        final bar = decorationOf('One', 1);
        expect(bar.color, colors.backgroundSurfaceSubtle);
        expect(bar.border, Border.all(color: colors.borderDefault));
        expect(pill.color, colors.backgroundSurfaceCard);
        expect(pill.border, Border.all(color: colors.borderDefault));
        expect(decorationOf('Two', 0).color, isNull);
        expect(bar.color, isNot(colors.backgroundSurface));
      });
    }

    testWidgets('follows the tab that grows while streaming, until one is tapped', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Tabs([TabItem("a", "One", [TextContent("First")])])])',
        isStreaming: true,
      );
      await _update(tester, reply, program, isStreaming: true);
      expect(find.text('Second'), findsOneWidget);

      await tester.tap(find.text('One'));
      await tester.pump();
      await _update(
        tester,
        reply,
        'root = Stack([Tabs([TabItem("a", "One", [TextContent("First")]), TabItem("b", "Two", [TextContent("Second more")])])])',
        isStreaming: true,
      );
      expect(find.text('First'), findsOneWidget);
    });
  });

  group('Accordion', () {
    testWidgets('opens one item at a time', (tester) async {
      await _pump(
        tester,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")]), AccordionItem("b", "Two", [TextContent("Second")])])])',
      );
      // The newest item is open at first.
      expect(find.text('Second'), findsOneWidget);

      await tester.tap(find.text('One'));
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      expect(tester.getSemantics(find.text('One')).flagsCollection.isExpanded, Tristate.isTrue);
      // The state is announced once, by the semantics' own flag.
      expect(tester.getSemantics(find.text('One')).hint, isEmpty);

      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('opens the newest item of a reply that is not streaming', (tester) async {
      await _pump(
        tester,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")]), AccordionItem("b", "Two", [TextContent("Second")])])])',
      );

      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('leaves a header tapped shut as it was when more items arrive', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")])])])',
      );
      await tester.tap(find.text('One'));
      await tester.pump();
      expect(find.text('First'), findsNothing);

      await _update(
        tester,
        reply,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")]), AccordionItem("b", "Two", [TextContent("Second")])])])',
      );

      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsNothing);
    });

    testWidgets('opens each item that arrives while streaming', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")])])])',
        isStreaming: true,
      );
      expect(find.text('First'), findsOneWidget);

      await _update(
        tester,
        reply,
        'root = Stack([Accordion([AccordionItem("a", "One", [TextContent("First")]), AccordionItem("b", "Two", [TextContent("Second")])])])',
        isStreaming: true,
      );
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('First'), findsNothing);
    });
  });

  group('SectionBlock', () {
    const two =
        'root = Card([SectionBlock([SectionItem("a", "One", [TextContent("First")]), SectionItem("b", "Two", [TextContent("Second")])])])';

    testWidgets('opens arriving sections while streaming and only the first once it ends', (tester) async {
      final reply = await _pump(
        tester,
        'root = Card([SectionBlock([SectionItem("a", "One", [TextContent("First")])])])',
        isStreaming: true,
        library: OpenUILibrary.chat,
      );
      await _update(tester, reply, two, isStreaming: true);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);

      await _update(tester, reply, two);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
    });

    testWidgets('a section block that does not fold shows every section under its heading', (tester) async {
      await _pump(
        tester,
        'root = Card([SectionBlock([SectionItem("a", "One", [TextContent("First")]), SectionItem("b", "Two", [TextContent("Second")])], false)])',
        library: OpenUILibrary.chat,
      );

      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
    });
  });

  testWidgets('Steps number their items', (tester) async {
    await _pump(tester, 'root = Stack([Steps([StepsItem("Open", "the app"), StepsItem("Tap", "the button")])])');

    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Tap')).dy, greaterThan(tester.getTopLeft(find.text('Open')).dy));
  });

  testWidgets('a Carousel shows one slide and moves to the next', (tester) async {
    await _pump(tester, 'root = Stack([Carousel([[TextContent("First")], [TextContent("Second")]])])');
    expect(find.text('First'), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 1 of 2'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Next slide'));
    await tester.pumpAndSettle();

    expect(find.text('Second'), findsOneWidget);
    expect(find.text('First'), findsNothing);
    expect(find.bySemanticsLabel('Slide 2 of 2'), findsOneWidget);
  });

  group('Modal', () {
    const program = r'''
$open = false
root = Stack([Button("Show", @Set($open, true)), Modal("Details", $open, [TextContent("Inside")]), TextContent($open ? "Opened" : "Closed")])
''';

    testWidgets('opens when its variable turns true and writes false when dismissed', (tester) async {
      await _pump(tester, program);
      expect(find.text('Inside'), findsNothing);

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Inside'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsNothing);
      expect(find.text('Closed'), findsOneWidget);
    });

    testWidgets('closes when its variable turns false', (tester) async {
      await _pump(tester, r'''
$open = true
root = Stack([Modal("Details", $open, [Button("Hide", @Set($open, false))]), TextContent($open ? "Opened" : "Closed")])
''');
      await tester.pumpAndSettle();
      expect(find.text('Hide'), findsOneWidget);

      await tester.tap(find.text('Hide'));
      await tester.pumpAndSettle();

      expect(find.text('Hide'), findsNothing);
      expect(find.text('Closed'), findsOneWidget);
    });

    testWidgets('without a binding opens when open is true and stays closed once dismissed', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Modal("Note", true, [TextContent("Hi")])])');
      await tester.pumpAndSettle();
      expect(find.text('Hi'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await _update(tester, reply, 'root = Stack([Modal("Note", true, [TextContent("Hi")])])');
      await tester.pumpAndSettle();

      expect(find.text('Hi'), findsNothing);
    });

    testWidgets('without a binding stays closed when built again, and the closed state stays out of the state', (
      tester,
    ) async {
      final reply = await _pump(tester, 'root = Stack([Modal("Note", true, [TextContent("Hi")])])');
      await tester.pumpAndSettle();
      expect(find.text('Hi'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(reply.host.state(TestReply.messageId), isNull);
      // The reply scrolls out of view and back: its widgets are built anew.
      await _showAgain(tester, reply);
      await tester.pumpAndSettle();

      expect(find.text('Hi'), findsNothing);
    });

    testWidgets('unbound modals are dismissed independently, and the closed state stays out of the state', (
      tester,
    ) async {
      const program = 'root = Stack([Modal("One", true, [TextContent("A")]), Modal("Two", true, [TextContent("B")])])';
      final reply = await _pump(tester, program);
      await tester.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);

      // The sheet on top is the second modal's.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('B'), findsNothing);
      expect(find.text('A'), findsOneWidget);
      expect(reply.host.state(TestReply.messageId), isNull);

      await _showAgain(tester, reply);
      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
      expect(find.text('B'), findsNothing);
    });

    testWidgets('a modal the reply rewrites is not kept closed', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Modal("Note", true, [TextContent("Hi")])])');
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Hi'), findsNothing);

      await _update(tester, reply, 'root = Stack([Modal("Note", true, [TextContent("Changed")])])');
      await tester.pumpAndSettle();

      expect(find.text('Changed'), findsOneWidget);
    });

    group('size', () {
      final lines = List.generate(60, (i) => 'TextContent("Line $i")').join(', ');

      // How far down the sheet's header sits, as a share of the screen.
      double headerTop(WidgetTester tester) =>
          tester.getTopLeft(find.byType(StreamSheetHeader)).dy /
          tester.view.physicalSize.height *
          tester.view.devicePixelRatio;

      testWidgets('sm keeps a long sheet to half the height lg takes', (tester) async {
        final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
        await _pump(tester, 'root = Stack([Modal("Note", true, [$lines], "lg")])');
        await tester.pumpAndSettle();
        final large = screen - tester.getTopLeft(find.byType(StreamSheetHeader)).dy;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();

        await _pump(tester, 'root = Stack([Modal("Note", true, [$lines], "sm")])');
        await tester.pumpAndSettle();
        final small = screen - tester.getTopLeft(find.byType(StreamSheetHeader)).dy;

        expect(small, moreOrLessEquals(large / 2, epsilon: 1));
      });

      testWidgets('sm keeps room for its header on a short screen', (tester) async {
        tester.view
          ..physicalSize = const Size(400, 150)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _pump(tester, 'root = Stack([Modal("Note", true, [$lines], "sm")])');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(StreamSheetHeader), findsOneWidget);
      });

      for (final size in ['', ', "lg"']) {
        testWidgets('${size.isEmpty ? 'no size' : 'lg'} lets a long sheet grow to full height', (tester) async {
          await _pump(tester, 'root = Stack([Modal("Note", true, [$lines]$size)])');
          await tester.pumpAndSettle();

          expect(headerTop(tester), lessThan(0.2));
        });
      }

      for (final size in ['sm', 'lg']) {
        testWidgets('$size keeps its content above the keyboard', (tester) async {
          tester.view
            ..physicalSize = const Size(400, 800)
            ..devicePixelRatio = 1
            ..viewInsets = const FakeViewPadding(bottom: 350);
          addTearDown(tester.view.reset);
          await _pump(tester, 'root = Stack([Modal("Note", true, [Input("n", "Name")], "$size")])');
          await tester.pumpAndSettle();

          expect(tester.getBottomLeft(find.byType(EditableText)).dy, lessThanOrEqualTo(800 - 350));
        });
      }

      testWidgets('sm leaves a short sheet its own height', (tester) async {
        await _pump(tester, 'root = Stack([Modal("Note", true, [TextContent("Hi")], "sm")])');
        await tester.pumpAndSettle();

        expect(headerTop(tester), greaterThan(0.6));
        expect(find.text('Hi'), findsOneWidget);
      });
    });

    testWidgets('closes when it leaves the reply, and its content updates while open', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Modal("Note", true, [TextContent("Hi")])])');
      await tester.pumpAndSettle();

      await _update(tester, reply, 'root = Stack([Modal("Note", true, [TextContent("Hello")])])');
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);

      await _update(tester, reply, 'root = Stack([TextContent("Gone")])');
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
    });
  });

  group('Table', () {
    testWidgets('pages its rows ten at a time', (tester) async {
      final data = [for (var i = 1; i <= 12; i++) '"r$i"'].join(', ');
      await _pump(tester, 'root = Stack([Table([Col("Name", [$data])])])');
      expect(find.text('NAME'), findsOneWidget);
      expect(find.text('r10'), findsOneWidget);
      expect(find.text('r11'), findsNothing);
      expect(find.text('1 / 2'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Next page'));
      await tester.pump();

      expect(find.text('r11'), findsOneWidget);
      expect(find.text('r1'), findsNothing);
    });

    testWidgets('aligns a numeric column to the end and shows a dash for a missing cell', (tester) async {
      await _pump(tester, 'root = Stack([Table([Col("Name", ["a", "b"]), Col("Count", [1])])])');

      expect(tester.widget<Text>(find.text('1')).textAlign, TextAlign.end);
      expect(find.text('—'), findsOneWidget);
    });
  });

  testWidgets('an EditableTable counts edits and saves them under its name', (tester) async {
    final reply = await _pump(
      tester,
      'root = Stack([EditableTable("items", [{type: "text", key: "name", header: "Name"}], [{id: "1", values: ["Pen"]}])])',
    );

    await tester.enterText(find.byType(TextField), 'Ink');
    await tester.pump();
    expect(find.text('1 change'), findsOneWidget);

    await tester.tap(find.text('Save Changes'));
    await tester.pump();

    expect(reply.actions.single.label, 'Save Changes');
    expect(reply.actions.single.payload['form'], 'items');
    final values = reply.actions.single.payload['values']! as Map;
    expect(((values['items']! as Map)['items']! as Map)['value'], const [
      {
        'id': '1',
        'values': ['Ink'],
      },
    ]);
    expect(find.text('1 change'), findsNothing);
  });

  testWidgets('an EditableTable puts its rows back when its edits are reset', (tester) async {
    final reply = await _pump(
      tester,
      'root = Stack([EditableTable("items", [{type: "text", key: "name", header: "Name"}], [{id: "1", values: ["Pen"]}])])',
    );

    await tester.enterText(find.byType(TextField), 'Ink');
    await tester.pump();
    expect(find.text('1 change'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pump();

    expect(find.text('1 change'), findsNothing);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'Pen');
    expect(reply.actions, isEmpty);

    await _showAgain(tester, reply);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'Pen');
  });

  testWidgets('EditableTable columns without a key keep their own cells', (tester) async {
    await _pump(
      tester,
      'root = Stack([EditableTable("t", [{type: "text", header: "A"}, {type: "text", header: "B"}], [{id: "1", values: ["x", "y"]}])])',
    );

    expect(tester.widgetList<EditableText>(find.byType(EditableText)).map((field) => field.controller.text), [
      'x',
      'y',
    ]);
  });

  group('actions', () {
    testWidgets('a list item with an action runs it labelled with its title', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([ListBlock([ListItem("Paris", "France", null, "Go", @ToAssistant("Tell me about Paris")), ListItem("Rome")])])',
      );

      await tester.tap(find.text('Paris'));
      await tester.pump();
      await tester.tap(find.text('Rome'));
      await tester.pump();

      expect(reply.actions.single.label, 'Paris');
      expect(reply.actions.single.payload['message'], 'Tell me about Paris');
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('a follow-up sends its text', (tester) async {
      final reply = await _pump(
        tester,
        'root = Card([FollowUpBlock([FollowUpItem("And Rome?")])])',
        library: OpenUILibrary.chat,
      );

      await tester.tap(find.text('And Rome?'));
      await tester.pump();

      expect(reply.actions.single.label, 'And Rome?');
      expect(reply.actions.single.payload.containsKey('message'), isFalse);
    });

    testWidgets('nothing runs while the reply streams', (tester) async {
      final reply = await _pump(
        tester,
        'root = Card([FollowUpBlock([FollowUpItem("And Rome?")]), ListBlock([ListItem("Paris", null, null, null, @ToAssistant("x"))]), SnippetCardBlock([SnippetCardItem("s", IconText(Icon("star"), "soft", "s", "Tip"))], null, null, {type: "pick"})])',
        isStreaming: true,
        library: OpenUILibrary.chat,
      );

      await tester.tap(find.text('And Rome?'));
      await tester.tap(find.text('Paris'));
      await tester.tap(find.text('Tip'));
      await tester.pump();

      expect(reply.actions, isEmpty);
    });

    testWidgets('a card item runs its block action with what the item shows', (tester) async {
      final reply = await _pump(
        tester,
        'root = Card([SnippetCardBlock([SnippetCardItem("s1", IconText(Icon("star"), "soft", "s", "Tip", "Daily"), Text("text", "42"))], null, null, {type: "pick", params: {from: "card"}})])',
        library: OpenUILibrary.chat,
      );

      await tester.tap(find.text('Tip'));
      await tester.pump();

      final action = reply.actions.single;
      expect(action.name, 'pick');
      expect(action.label, 'Tip');
      expect(action.payload['params'], {
        'from': 'card',
        'itemIndex': 0,
        'itemId': 's1',
        'itemTitle': 'Tip',
        'itemSubtitle': 'Daily',
        'itemValue': '42',
      });
    });

    testWidgets('a composite card footer button runs its own action', (tester) async {
      final reply = await _pump(
        tester,
        'root = Card([CompositeCardBlock([CompositeCardItem("a", null, [], {button: Button("Buy", @ToAssistant("Buy it"))})])])',
        library: OpenUILibrary.chat,
      );

      await tester.tap(find.text('Buy'));
      await tester.pump();

      expect(reply.actions.single.payload['message'], 'Buy it');
    });
  });
}
