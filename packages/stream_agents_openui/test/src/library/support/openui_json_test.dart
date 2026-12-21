import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';

void main() {
  group('a value an action sends', () {
    // The value [value] of the program's state reaches the app as, in the
    // params of a button's action.
    Future<Object?> sent(WidgetTester tester, String value) async {
      final reply = await pumpReply(
        tester,
        '\$v = $value\nroot = Card([Buttons([Button("Go", {type: "custom", params: {v: \$v}})])])',
      );
      await tester.tap(find.text('Go'));
      await tester.pump();
      return (reply.actions.single.payload['params']! as Map)['v'];
    }

    testWidgets('gives a whole number as an int', (tester) async {
      expect(await sent(tester, '2'), isA<int>().having((value) => value, 'value', 2));
    });

    testWidgets('keeps a fraction as a double', (tester) async {
      expect(await sent(tester, '1.5'), 1.5);
    });

    testWidgets('gives -0 as the int 0', (tester) async {
      expect(await sent(tester, '-0'), isA<int>().having((value) => value, 'value', 0));
    });

    testWidgets('keeps a whole number past 2^53 - 1 as a double', (tester) async {
      expect(await sent(tester, '9007199254740992'), isA<double>());
      expect(await sent(tester, '-9007199254740991'), isA<int>());
    });

    testWidgets('gives a number that is not finite as null', (tester) async {
      expect(await sent(tester, '1e400'), isNull);
    });

    testWidgets('gives the whole numbers inside lists and maps as ints', (tester) async {
      expect(await sent(tester, '{list: [3]}'), {
        'list': [isA<int>()],
      });
    });

    testWidgets('gives a component as its JSON shape', (tester) async {
      expect(await sent(tester, '[CardHeader("A")]'), [containsPair('typeName', 'CardHeader')]);
    });
  });
}
