import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

// The functions that read a number. A number field writes the text the person
// typed, so they read a string holding one as that number.
void main() {
  testWidgets('numeric passes a string holding a number in range', (tester) async {
    await _pumpGuests(tester, '5');

    expect(find.text(_message), findsNothing);
  });

  testWidgets('numeric fails a string holding a number out of range', (tester) async {
    await _pumpGuests(tester, '50');

    expect(find.text(_message), findsOneWidget);
  });

  testWidgets("numeric fails a string that isn't a number with the check's message", (tester) async {
    await _pumpGuests(tester, 'many');

    expect(find.text(_message), findsOneWidget);
  });

  testWidgets("numeric reports no problem for a string that isn't a number", (tester) async {
    final surface = await _pumpGuests(tester, 'many');

    expect(surface.errors, isEmpty);
  });

  testWidgets('numeric fails an empty string, though 0 is in range', (tester) async {
    await _pumpGuests(tester, '', min: 0);

    expect(find.text(_message), findsOneWidget);
  });

  testWidgets("numeric fails a string holding a number that isn't finite", (tester) async {
    await _pumpGuests(tester, 'Infinity', max: null);

    expect(find.text(_message), findsOneWidget);
  });

  testWidgets("formatNumber reports a string that isn't a number, and shows nothing for it", (tester) async {
    final surface = await _pumpText(
      tester,
      {
        '@call': 'formatNumber',
        'args': {
          'value': {'@path': '/amount'},
        },
      },
      data: {'amount': 'many'},
    );

    expect(find.text('many'), findsNothing);
    expect(surface.errors.single.code, A2UIErrorCode.expressionError);
  });

  testWidgets('formatNumber formats a string holding a number', (tester) async {
    await _pumpText(
      tester,
      {
        '@call': 'formatNumber',
        'args': {
          'value': {'@path': '/amount'},
          'decimals': 1,
        },
      },
      data: {'amount': '1234.5'},
    );

    expect(find.text('1,234.5'), findsOneWidget);
  });

  testWidgets("formatNumber uses the app's locale", (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    await _pumpText(tester, _price, data: {'price': 1234.5});

    expect(find.text('1.234,5'), findsOneWidget);
  });

  testWidgets('formatNumber uses en-US by default', (tester) async {
    await _pumpText(tester, _price, data: {'price': 1234.5});

    expect(find.text('1,234.5'), findsOneWidget);
  });

  testWidgets('formatCurrency formats a string holding a number', (tester) async {
    await _pumpText(
      tester,
      {
        '@call': 'formatCurrency',
        'args': {
          'value': {'@path': '/amount'},
          'currency': 'EUR',
        },
      },
      data: {'amount': '12'},
    );

    expect(find.text('€12.00'), findsOneWidget);
  });
}

const _price = {
  '@call': 'formatNumber',
  'args': {
    'value': {'@path': '/price'},
    'decimals': 1,
  },
};

const _message = 'Between 1 and 10 guests.';

// A `Book` button whose check reads [guests] as a number from [min] to [max].
Future<TestSurface> _pumpGuests(WidgetTester tester, String guests, {int min = 1, int? max = 10}) {
  return pumpSurface(
    tester,
    data: {'guests': guests},
    components: [
      {
        'id': 'root',
        'component': 'Button',
        'child': 'label',
        'action': {
          'event': {'name': 'book'},
        },
        'checks': [
          {
            'condition': {
              '@call': 'numeric',
              'args': {
                'value': {'@path': '/guests'},
                'min': min,
                'max': ?max,
              },
            },
            'message': _message,
          },
        ],
      },
      {'id': 'label', 'component': 'Text', 'text': 'Book'},
    ],
  );
}

Future<TestSurface> _pumpText(WidgetTester tester, Map<String, Object?> text, {required Map<String, Object?> data}) {
  return pumpSurface(
    tester,
    data: data,
    components: inColumn([
      {'id': 'amount', 'component': 'Text', 'text': text},
      {'id': 'after', 'component': 'Text', 'text': 'After'},
    ]),
  );
}
