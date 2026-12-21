import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A component's checks, shown on a button: the messages of the checks that
// fail show below it, and a failing check that is an error blocks its action.
void main() {
  testWidgets("a failing check shows the agent's message ahead of its function's", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _email, 'message': 'Enter your work email.'},
      ],
      data: {'email': 'not an email'},
    );

    expect(find.text('Enter your work email.'), findsOneWidget);
    expect(find.text('Must be a valid email address.'), findsNothing);
  });

  testWidgets("a failing check without a message of its own shows its function's", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _email},
      ],
      data: {'email': 'not an email'},
    );

    expect(find.text('Must be a valid email address.'), findsOneWidget);
  });

  testWidgets('a failing check blocks the action', (tester) async {
    final surface = await _pumpChecked(
      tester,
      checks: [
        {'condition': _email, 'message': 'Enter your work email.'},
      ],
      data: {'email': 'not an email'},
    );

    await _book(tester);

    expect(surface.actions, isEmpty);
  });

  testWidgets("a passing check shows nothing and doesn't block the action", (tester) async {
    final surface = await _pumpChecked(
      tester,
      checks: [
        {'condition': _email, 'message': 'Enter your work email.'},
      ],
      data: {'email': 'person@example.com'},
    );

    await _book(tester);

    expect(find.text('Enter your work email.'), findsNothing);
    expect(surface.actions, hasLength(1));
  });

  testWidgets('a failing check whose condition gives no message blocks without a message', (tester) async {
    final surface = await _pumpChecked(
      tester,
      checks: [
        {
          'condition': {
            '@call': 'and',
            'args': {
              'values': [true, false],
            },
          },
        },
      ],
    );

    await _book(tester);

    expect(_shownTexts(tester), ['Book']);
    expect(surface.actions, isEmpty);
  });

  testWidgets("a result read from the data model shows its message ahead of the agent's", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _verdict, 'message': 'Not accepted.'},
      ],
      data: {
        'verdict': {'valid': false, 'message': 'The code has expired.'},
      },
    );

    expect(find.text('The code has expired.'), findsOneWidget);
  });

  testWidgets("a result read from the data model without a message shows the agent's", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _verdict, 'message': 'Not accepted.'},
      ],
      data: {
        'verdict': {'valid': false},
      },
    );

    expect(find.text('Not accepted.'), findsOneWidget);
  });

  testWidgets('a result without a message shows its code', (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _verdict},
      ],
      data: {
        'verdict': {'valid': false, 'code': 'EXPIRED'},
      },
    );

    expect(find.text('EXPIRED'), findsOneWidget);
  });

  testWidgets("a result marked as a warning shows in the warning color and doesn't block", (tester) async {
    final surface = await _pumpVerdict(tester, severity: 'warning');

    await _book(tester);

    expect(_colorOf(tester, 'Careful.'), _theme.warning);
    expect(surface.actions, hasLength(1));
  });

  testWidgets("a result marked as information shows in the secondary text color and doesn't block", (tester) async {
    final surface = await _pumpVerdict(tester, severity: 'info');

    await _book(tester);

    expect(_colorOf(tester, 'Careful.'), _theme.secondaryText);
    expect(surface.actions, hasLength(1));
  });

  testWidgets('a result of a severity A2UI has no name for fails as an error', (tester) async {
    final surface = await _pumpVerdict(tester, severity: 'fatal');

    await _book(tester);

    expect(_colorOf(tester, 'Careful.'), _theme.error);
    expect(surface.actions, isEmpty);
  });

  testWidgets('a check whose condition reads nothing yet passes', (tester) async {
    final surface = await _pumpChecked(
      tester,
      checks: [
        {
          'condition': {'@path': '/accepted'},
          'message': 'Accept the terms.',
        },
      ],
    );

    await _book(tester);

    expect(find.text('Accept the terms.'), findsNothing);
    expect(surface.actions, hasLength(1));
  });

  for (final (name, value) in [('false', false), ('0', 0), ('the string false', 'FALSE')]) {
    testWidgets('a check whose condition reads $name fails', (tester) async {
      await _pumpChecked(
        tester,
        checks: [
          {
            'condition': {'@path': '/flag'},
            'message': 'Not yet.',
          },
        ],
        data: {'flag': value},
      );

      expect(find.text('Not yet.'), findsOneWidget);
    });
  }

  testWidgets("a check whose condition can't be evaluated fails with the agent's message", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _invalidPattern, 'message': 'Check the code.'},
      ],
    );

    expect(find.text('Check the code.'), findsOneWidget);
  });

  testWidgets("a check whose condition can't be evaluated says so without a message of its own", (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _invalidPattern},
      ],
    );

    expect(find.text('This value could not be checked.'), findsOneWidget);
  });

  testWidgets("a check whose condition reads text that isn't a boolean fails", (tester) async {
    await _pumpMaybe(tester);

    expect(find.text('This value could not be checked.'), findsOneWidget);
  });

  testWidgets("a check whose condition reads text that isn't a boolean is reported", (tester) async {
    final surface = await _pumpMaybe(tester);

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets("the report of a check that reads text that isn't a boolean doesn't repeat the text", (tester) async {
    final surface = await _pumpMaybe(tester);

    expect(surface.errors.single.message, isNot(contains('maybe')));
  });

  testWidgets("a result whose valid isn't a boolean fails with the agent's message", (tester) async {
    await _pumpNoResult(tester);

    expect(find.text('Check the value.'), findsOneWidget);
  });

  testWidgets("a result whose valid isn't a boolean is reported", (tester) async {
    final surface = await _pumpNoResult(tester);

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('a result whose valid is not there yet passes', (tester) async {
    final surface = await _pumpChecked(
      tester,
      checks: [
        {'condition': _verdict, 'message': 'Not accepted.'},
      ],
      data: {
        'verdict': {'valid': null},
      },
    );

    await _book(tester);

    expect(find.text('Not accepted.'), findsNothing);
    expect(surface.actions, hasLength(1));
  });

  group("a check calling one of the app's tools", () {
    testWidgets('passes while the answer is on its way', (tester) async {
      final tool = _StrengthTool();
      await _pumpToolChecked(tester, tool);

      expect(find.text('Too weak.'), findsNothing);
      await _answer(tester, tool);
    });

    testWidgets('runs the tool once', (tester) async {
      final tool = _StrengthTool();
      await _pumpToolChecked(tester, tool);

      expect(tool.runs, 1);
      await _answer(tester, tool);
    });

    testWidgets('fails once the tool answers that it fails', (tester) async {
      final tool = _StrengthTool();
      await _pumpToolChecked(tester, tool);

      tool.answer.complete('false');
      await tester.pumpAndSettle();

      expect(find.text('Too weak.'), findsOneWidget);
    });

    testWidgets('passes once the tool answers that it passes', (tester) async {
      final tool = _StrengthTool();
      await _pumpToolChecked(tester, tool);

      tool.answer.complete('true');
      await tester.pumpAndSettle();

      expect(find.text('Too weak.'), findsNothing);
    });

    testWidgets('fails when the tool fails', (tester) async {
      final tool = _StrengthTool();
      await _pumpToolChecked(tester, tool);

      tool.answer.completeError(StateError('No such function.'));
      await tester.pumpAndSettle();

      expect(find.text('Too weak.'), findsOneWidget);
    });
  });

  testWidgets('failing checks show in the order the agent wrote them', (tester) async {
    await _pumpChecked(
      tester,
      checks: [
        {'condition': _email, 'message': 'First.'},
        {
          'condition': {'@path': '/accepted'},
          'message': 'Second.',
        },
      ],
      data: {'email': 'not an email', 'accepted': false},
    );

    expect(tester.getTopLeft(find.text('First.')).dy, lessThan(tester.getTopLeft(find.text('Second.')).dy));
  });

  testWidgets('a check fails once what a person enters fails it', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['field', 'book'],
        },
        {
          'id': 'field',
          'component': 'TextField',
          'label': 'Email',
          'value': {'@path': '/email'},
        },
        {
          ..._button([
            {'condition': _email},
          ]),
          'id': 'book',
        },
        _label,
      ],
      data: {'email': 'person@example.com'},
    );

    await tester.enterText(find.byType(EditableText), 'not an email');
    await tester.pump();

    expect(find.text('Must be a valid email address.'), findsOneWidget);
  });

  testWidgets('a component without checks shows no messages and is not blocked', (tester) async {
    final surface = await _pumpChecked(tester, checks: null);

    await _book(tester);

    expect(_shownTexts(tester), ['Book']);
    expect(surface.actions, hasLength(1));
  });

  testWidgets('a component of a deleted surface has no failing checks', (tester) async {
    final probe = ScopeProbe({'Button'});
    final surface = await pumpSurface(
      tester,
      components: [
        _button([
          {'condition': _email},
        ]),
        _label,
      ],
      data: {'email': 'not an email'},
      catalog: probe.catalog,
      isStreaming: true,
    );
    final button = probe['root'];

    await surface.apply([deleteSurface()]);

    expect(button.validationErrors, isEmpty);
    expect(button.isValid, isTrue);
  });
}

// A condition that can't be evaluated: a pattern that doesn't parse.
const _invalidPattern = {
  '@call': 'regex',
  'args': {'value': 'x', 'pattern': '('},
};

const _email = {
  '@call': 'email',
  'args': {
    'value': {'@path': '/email'},
  },
};

const _verdict = {'@path': '/verdict'};

const _label = {'id': 'label', 'component': 'Text', 'text': 'Book'};

const _theme = A2UIThemeData(
  error: Color(0xFFFF0000),
  warning: Color(0xFFFF8800),
  secondaryText: Color(0xFF888888),
);

Map<String, Object?> _button(List<Map<String, Object?>>? checks) => {
  'id': 'root',
  'component': 'Button',
  'child': 'label',
  'checks': ?checks,
  'action': {
    'event': {'name': 'book'},
  },
};

// A `Book` button with [checks], over [data].
Future<TestSurface> _pumpChecked(
  WidgetTester tester, {
  required List<Map<String, Object?>>? checks,
  Map<String, Object?> data = const {},
  List<AgentTool> tools = const [],
}) {
  return pumpSurface(
    tester,
    components: [_button(checks), _label],
    data: data,
    theme: _theme,
    tools: tools,
    readOnlyTools: {for (final tool in tools) tool.name},
  );
}

// A button whose check reads a failing result of [severity] saying `Careful.`.
Future<TestSurface> _pumpVerdict(WidgetTester tester, {required String severity}) {
  return _pumpChecked(
    tester,
    checks: [
      {'condition': _verdict},
    ],
    data: {
      'verdict': {'valid': false, 'severity': severity, 'message': 'Careful.'},
    },
  );
}

// A button whose check reads `/flag`, which holds text that isn't a boolean.
Future<TestSurface> _pumpMaybe(WidgetTester tester) {
  return _pumpChecked(
    tester,
    checks: [
      {
        'condition': {'@path': '/flag'},
      },
    ],
    data: {'flag': 'maybe'},
  );
}

// A button whose check reads a result with a `valid` that isn't a boolean.
Future<TestSurface> _pumpNoResult(WidgetTester tester) {
  return _pumpChecked(
    tester,
    checks: [
      {'condition': _verdict, 'message': 'Check the value.'},
    ],
    data: {
      'verdict': {'valid': 'no'},
    },
  );
}

// A button whose check calls the app's read-only tool `strength`.
Future<void> _pumpToolChecked(WidgetTester tester, _StrengthTool tool) async {
  await _pumpChecked(
    tester,
    checks: [
      {
        'condition': {
          '@call': 'strength',
          'args': {
            'value': {'@path': '/email'},
          },
        },
        'message': 'Too weak.',
      },
    ],
    data: {'email': 'ada@example.com'},
    tools: [tool.tool],
  );
  await tester.pump();
}

// The app's tool `strength`, which answers what the test completes [answer]
// with.
final class _StrengthTool {
  int runs = 0;
  final answer = Completer<String>();

  late final tool = AgentTool(
    name: 'strength',
    description: 'How strong a value is.',
    run: (_) {
      runs += 1;
      return answer.future;
    },
  );
}

// Answers [tool]'s run, so the test ends with no timer of the run pending.
Future<void> _answer(WidgetTester tester, _StrengthTool tool) async {
  tool.answer.complete('true');
  await tester.pumpAndSettle();
}

Future<void> _book(WidgetTester tester) async {
  await tester.tap(find.text('Book'));
  await tester.pump();
}

Color? _colorOf(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style?.color;

List<String?> _shownTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text))) text.data,
];
