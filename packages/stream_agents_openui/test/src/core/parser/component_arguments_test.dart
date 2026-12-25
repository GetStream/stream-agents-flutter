import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  // What the `Item` that is the root of a reply received, or null when it
  // was dropped, with the errors of the reply.
  Future<(Map<String, Object?>?, List<OpenUIError>)> show(WidgetTester tester, String item) async {
    final component = ProbeComponent(
      'item',
      const {
        'title': {'type': 'string'},
        'note': <String, Object?>{},
        'tone': {'type': 'string', 'default': 'neutral'},
      },
      required: const ['title'],
    );
    final reply = await pumpReply(tester, 'root = $item', components: [component]);
    return (component.received.lastOrNull, reply.errors);
  }

  testWidgets('positional arguments become the parameters in the order declared', (tester) async {
    final (received, errors) = await show(tester, 'Item("T", "N", "loud")');

    expect(received, {'title': 'T', 'note': 'N', 'tone': 'loud'});
    expect(errors, isEmpty);
  });

  testWidgets('extra arguments are dropped and reported', (tester) async {
    final (received, errors) = await show(tester, 'Item("T", "N", "loud", "X", "Y")');

    expect(received, {'title': 'T', 'note': 'N', 'tone': 'loud'});
    expect(
      (errors.single.code, errors.single.component, errors.single.path),
      (OpenUIErrorCode.excessArgs, 'Item', null),
    );
    expect(errors.single.message, 'Item takes 3 arg(s), got 5 (2 excess dropped)');
  });

  for (final item in ['Item("T")', 'Item("T", null, null)']) {
    testWidgets('a default fills an argument that is missing or null, without a report ($item)', (tester) async {
      final (received, errors) = await show(tester, item);

      expect(received!['tone'], 'neutral');
      expect(errors, isEmpty);
    });
  }

  for (final (item, code) in [
    ('Item()', OpenUIErrorCode.missingRequired),
    ('Item(null)', OpenUIErrorCode.nullRequired),
    ('Item(nothing)', OpenUIErrorCode.nullRequired),
  ]) {
    testWidgets('a component without its required argument is dropped and reported ($item)', (tester) async {
      final (received, errors) = await show(tester, item);

      expect(received, isNull);
      expect(errors.map((error) => error.code), [code]);
    });
  }

  for (final (dropped, code) in [
    ('TextContent()', OpenUIErrorCode.missingRequired),
    ('Nope(1)', OpenUIErrorCode.unknownComponent),
    ('@Nope(1)', OpenUIErrorCode.unknownFunction),
    ('Query("t", {}, {})', OpenUIErrorCode.inlineReserved),
    ('Mutation("t", {})', OpenUIErrorCode.inlineReserved),
  ]) {
    testWidgets('$dropped leaves no hole in a list, and is reported', (tester) async {
      final (received, errors) = await show(tester, 'Item("T", [$dropped, 1])');

      expect(received!['note'], [1]);
      expect(errors.map((error) => error.code), [code]);
    });
  }

  testWidgets('an unknown @function gives nothing as an argument', (tester) async {
    final (received, errors) = await show(tester, 'Item("T", @Nope(1), "loud")');

    expect(received, {'title': 'T', 'tone': 'loud'});
    expect(
      errors.single.message,
      'Unknown function "@Nope": not a built-in or action step. The call evaluates to null',
    );
  });

  testWidgets("a built-in function's arguments are not checked", (tester) async {
    final (received, errors) = await show(tester, 'Item("T", @Count("not a list"))');

    expect(received!['note'], 0);
    expect(errors, isEmpty);
  });

  testWidgets('an unknown component in a branch of a ternary is reported', (tester) async {
    final (_, errors) = await show(tester, r'Item("T", $c ? Item("U") : Nope(1))');

    expect(
      (errors.single.code, errors.single.component, errors.single.statementId),
      (OpenUIErrorCode.unknownComponent, 'Nope', 'root'),
    );
  });

  group('a component given as an argument', () {
    for (final (behavior, component, statements, expected) in <(String, String, String, Map<String, Object?>)>[
      ('names the statement that defines it', 'h', 'h = CardHeader("T")', {'statementId': 'h'}),
      ('written inline names no statement', 'CardHeader("T")', '', {}),
      (r'reading a $variable is dynamic', r'CardHeader($t)', r'$t = "T"', {'hasDynamicProps': true}),
      ('of a reply cut off is partial', 'h', 'h = CardHeader("T")\nother = [1', {'statementId': 'h', 'partial': true}),
    ]) {
      testWidgets(behavior, (tester) async {
        final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
        await pumpReply(tester, 'root = Probe($component)\n$statements', components: [probe]);

        expect(probe.received.single['value'], {
          'type': 'element',
          'typeName': 'CardHeader',
          'props': {'title': 'T'},
          'partial': false,
          'hasDynamicProps': false,
          ...expected,
        });
      });
    }

    testWidgets('holding data shaped like action steps is dynamic', (tester) async {
      expect(await evaluate(tester, 'Probe({steps: []})'), containsPair('hasDynamicProps', true));
      expect(await evaluate(tester, 'Probe({steps: 1})'), containsPair('hasDynamicProps', false));
    });
  });
}
