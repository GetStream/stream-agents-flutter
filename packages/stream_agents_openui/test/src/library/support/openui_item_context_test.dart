import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

void main() {
  group('a tap on a card block item', () {
    const item = {'itemIndex': 0, 'itemId': 'a', 'itemTitle': 'One', 'itemBody': 'Body A'};
    const suffix = 'Selected item: {"itemIndex":0,"itemId":"a","itemTitle":"One","itemBody":"Body A"}';

    // Shows a ContextCardBlock that runs [action], and taps its first item.
    Future<TestReply> tap(WidgetTester tester, String action) async {
      final reply = await pumpReply(
        tester,
        '\$q = ""\n'
        'root = Card([ContextCardBlock([ContextCardItem("a", "One", "Body A"), ContextCardItem("b", "Two", "Body B")], '
        '"grid", true, $action), TextContent(\$q)])',
      );
      await tester.tap(find.text('Body A'));
      await tester.pump();
      return reply;
    }

    testWidgets('runs a single action with its params, url and context, and the item wins on a clash', (
      tester,
    ) async {
      final reply = await tap(
        tester,
        '{type: "custom", url: "https://a.dev", context: "ctx", params: {itemTitle: "old", keep: 1}}',
      );

      final action = reply.actions.single;
      expect(action.name, 'custom');
      expect(action.payload, {
        'context': 'ctx',
        'params': {...item, 'keep': 1, 'url': 'https://a.dev'},
      });
    });

    testWidgets('opens the url of a single open_url action', (tester) async {
      final reply = await tap(tester, '{type: "open_url", url: "https://a.dev", params: {keep: 1}}');

      expect(reply.links, [Uri.parse('https://a.dev')]);
      expect(reply.actions, isEmpty);
    });

    testWidgets('runs a single action with no type as a continue_conversation, and leaves out an empty context', (
      tester,
    ) async {
      final reply = await tap(tester, '{context: ""}');

      final action = reply.actions.single;
      expect(action.name, 'continue_conversation');
      expect(action.payload, {'params': item});
    });

    testWidgets('adds the item to the context of each continue_conversation step of a plan, after what it has', (
      tester,
    ) async {
      final reply = await tap(
        tester,
        'Action([@ToAssistant("Pick", "Ctx"), @ToAssistant("Two"), @OpenUrl("https://a.dev")])',
      );

      expect(reply.actions.map((action) => action.payload), [
        {'context': 'Ctx\n$suffix', 'message': 'Pick'},
        {'context': suffix, 'message': 'Two'},
      ]);
      expect(reply.links, [Uri.parse('https://a.dev')]);
    });

    testWidgets('keeps the expression of a step of a plan it does not change', (tester) async {
      await tap(tester, r'Action([@Set($q, "x" + "y")])');

      expect(find.text('xy', findRichText: true), findsOneWidget);
    });
  });

  group('a component in a composite card item', () {
    // The size, height, header and footer each component of [type] in
    // [program] is drawn with.
    Future<Map<String, List<Map<String, Object?>>>> propsOf(WidgetTester tester, String program) async {
      final seen = <String, List<Map<String, Object?>>>{};
      var library = OpenUILibrary.chat;
      for (final type in ['Text', 'BoldText', 'BarChart', 'ListBlock', 'TagBlock', 'Button', 'EntityList', 'Image']) {
        library = library.replacing(type, (context, scope) {
          (seen[type] ??= []).add({
            'size': scope.string('size'),
            'height': scope.number('height'),
            'header': scope.value('header'),
            'footer': scope.value('footer'),
          });
          return const SizedBox();
        });
      }
      await pumpReply(tester, program, library: library);
      return {for (final MapEntry(:key, :value) in seen.entries) key: value.toSet().toList()};
    }

    String block(String body, String footer) =>
        'root = Card([CompositeCardBlock([CompositeCardItem("a", null, $body, $footer), '
        'CompositeCardItem("b", null, [])])])';

    testWidgets('draws a body Text small and leaves a footer Text as it is', (tester) async {
      final body = await propsOf(tester, block('[Text("text", "v"), BoldText("text", "w")]', 'null'));
      final footer = await propsOf(tester, block('[]', '{price: Text("text", "9")}'));
      final alone = await propsOf(tester, 'root = Card([Text("text", "9")])');

      expect(body['Text']!.single['size'], 'xs');
      expect(body['BoldText']!.single['size'], 'xs');
      expect(footer['Text'], alone['Text']);
    });

    testWidgets('gives a chart its height, and a list, tag block and button their small sizes', (tester) async {
      final props = await propsOf(
        tester,
        block(
          '[BarChart(["x"], [Series("s", [1])]), ListBlock([ListItem("i")]), TagBlock(["t"])]',
          '{button: Button("Buy")}',
        ),
      );

      expect(props['BarChart']!.single['height'], 180);
      expect(props['ListBlock']!.single['size'], 'small');
      expect(props['TagBlock']!.single['size'], 'sm');
      expect(props['Button']!.single['size'], 'small');
    });

    testWidgets('makes an EntityList small and takes its header and footer away', (tester) async {
      final props = await propsOf(
        tester,
        block(
          '[EntityList([{left: "L", right: "R"}], "default", {left: "H", right: "R"}, {left: "F", right: "T"})]',
          'null',
        ),
      );

      expect(props['EntityList']!.single, {'size': 'small', 'height': null, 'header': null, 'footer': null});
    });

    testWidgets('draws any other component as it is', (tester) async {
      final inCard = await propsOf(tester, block('[Image("alt", "https://a.dev/1.png")]', 'null'));
      final alone = await propsOf(tester, 'root = Card([Image("alt", "https://a.dev/1.png")])');

      expect(inCard['Image'], alone['Image']);
    });
  });
}
