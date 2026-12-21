import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

void main() {
  testWidgets('write writes a bound property to the data model', (tester) async {
    final (:surface, :scope) = await _pumpScope(
      tester,
      {'value': _name},
      data: {'name': 'Ada'},
      others: [_send],
      sendDataModel: true,
    );

    scope().write('value', 'Grace');
    await tester.tap(find.text('Send'));

    expect(surface.actions.single.payload['dataModel'], {'name': 'Grace'});
  });

  testWidgets('write shows the new value in every component bound to the same place', (tester) async {
    final (surface: _, :scope) = await _pumpScope(
      tester,
      {'value': _name},
      data: {'name': 'Ada'},
      others: [
        {'id': 'echo', 'component': 'Text', 'text': _name},
      ],
    );

    scope().write('value', 'Grace');
    await tester.pump();

    expect(find.text('Grace'), findsOneWidget);
  });

  testWidgets("write doesn't change a property written as a value", (tester) async {
    final (:surface, :scope) = await _pumpScope(tester, {'value': 'Ada'}, others: [_send], sendDataModel: true);

    scope().write('value', 'Grace');
    await tester.tap(find.text('Send'));

    expect(surface.actions.single.payload['dataModel'], isEmpty);
  });

  testWidgets('hasAction is true for a component whose action names an event', (tester) async {
    final (surface: _, :scope) = await _pumpScope(type: 'Button', tester, {'action': _bookEvent});

    expect(scope().hasAction, isTrue);
  });

  testWidgets('hasAction is true for a component whose action calls a function', (tester) async {
    final (surface: _, :scope) = await _pumpScope(type: 'Button', tester, {'action': _openLink});

    expect(scope().hasAction, isTrue);
  });

  testWidgets('hasAction is false for a component without an action', (tester) async {
    final (surface: _, :scope) = await _pumpScope(tester, {});

    expect(scope().hasAction, isFalse);
  });

  testWidgets("performAction sends the event with the data model's values as they are then", (tester) async {
    final (:surface, :scope) = await _pumpScope(type: 'Button', tester, {'action': _bookEvent}, data: {'name': 'Ada'});
    await surface.apply([updateData('/name', 'Grace')]);

    await scope().performAction();

    expect(surface.actions.single.payload['context'], {'name': 'Grace'});
  });

  testWidgets('performAction without an action sends nothing', (tester) async {
    final (:surface, :scope) = await _pumpScope(tester, {});

    await scope().performAction();

    expect(surface.actions, isEmpty);
  });

  testWidgets('performAction without an action reports nothing', (tester) async {
    final (:surface, :scope) = await _pumpScope(tester, {});

    await scope().performAction();
    await tester.pump();

    expect(surface.errors, isEmpty);
  });

  testWidgets('performAction opens the link of an action with the surface view', (tester) async {
    final (:surface, :scope) = await _pumpScope(type: 'Button', tester, {'action': _openLink});

    await scope().performAction();

    expect(surface.links, [Uri.parse('https://example.com/menu')]);
  });

  testWidgets('performAction reports a malformed event rather than throwing it', (tester) async {
    final (:surface, :scope) = await _pumpScope(type: 'Button', tester, {
      'action': {
        'event': {'name': ''},
      },
    });

    await scope().performAction();
    await tester.pump();

    expect(surface.errors.single.code, A2UIErrorCode.invalidAction);
  });

  testWidgets('validationErrors lists the messages of the checks that block', (tester) async {
    final (surface: _, :scope) = await _pumpScope(tester, {
      'checks': [_failing('First.'), _failing('Second.')],
    });

    expect(scope().validationErrors, ['First.', 'Second.']);
  });

  testWidgets('validationErrors leaves out a check that only warns', (tester) async {
    final (surface: _, :scope) = await _pumpScope(
      tester,
      {
        'checks': [
          {
            'condition': {'@path': '/seats'},
          },
        ],
      },
      data: {
        'seats': {'valid': false, 'severity': 'warning', 'message': 'Almost gone.'},
      },
    );

    expect(scope().validationErrors, isEmpty);
  });

  testWidgets('validationErrors gives the code of a failing check without a message', (tester) async {
    final (surface: _, :scope) = await _pumpScope(
      tester,
      {
        'checks': [
          {
            'condition': {'@path': '/verdict'},
          },
        ],
      },
      data: {
        'verdict': {'valid': false, 'code': 'EXPIRED'},
      },
    );

    expect(scope().validationErrors, ['EXPIRED']);
  });

  testWidgets('validationErrors is empty without checks', (tester) async {
    final (surface: _, :scope) = await _pumpScope(tester, {});

    expect(scope().validationErrors, isEmpty);
  });

  testWidgets('isValid is false while a check blocks', (tester) async {
    final (surface: _, :scope) = await _pumpScope(tester, {
      'checks': [_failing('Not yet.')],
    });

    expect(scope().isValid, isFalse);
  });

  testWidgets('isValid is true when a check only warns', (tester) async {
    final (surface: _, :scope) = await _pumpScope(
      tester,
      {
        'checks': [
          {
            'condition': {'@path': '/seats'},
          },
        ],
      },
      data: {
        'seats': {'valid': false, 'severity': 'warning'},
      },
    );

    expect(scope().isValid, isTrue);
  });

  testWidgets("isValid is true while a check's value isn't there yet", (tester) async {
    final (surface: _, :scope) = await _pumpScope(tester, {
      'checks': [
        {
          'condition': {'@path': '/accepted'},
        },
      ],
    });

    expect(scope().isValid, isTrue);
  });
}

const _name = {'@path': '/name'};

const _bookEvent = {
  'event': {
    'name': 'book',
    'context': {'name': _name},
  },
};

const _openLink = {
  'functionCall': {
    '@call': 'openUrl',
    'args': {'url': 'https://example.com/menu'},
  },
};

const _send = {
  'id': 'send',
  'component': 'Button',
  'child': 'sendLabel',
  'action': {
    'event': {'name': 'send'},
  },
};

Map<String, Object?> _failing(String message) {
  return {
    'condition': {
      '@call': 'not',
      'args': {'value': true},
    },
    'message': message,
  };
}

// Shows a surface whose root holds a component of [type], `TextField` or
// `Button`, with [properties], drawn by a builder that keeps its scope, beside
// the components [others], and returns the surface and the latest scope. With
// [sendDataModel], the surface's actions send its data model.
Future<({TestSurface surface, A2UIComponentScope Function() scope})> _pumpScope(
  WidgetTester tester,
  Map<String, Object?> properties, {
  String type = 'TextField',
  Map<String, Object?> data = const {},
  List<Map<String, Object?>> others = const [],
  bool sendDataModel = false,
}) async {
  late A2UIComponentScope latest;
  final catalog = A2UICatalog.basic.replacing(type, (context, scope) {
    latest = scope;
    return const SizedBox();
  });
  final required = switch (type) {
    'Button' => <String, Object?>{'child': 'label', 'action': _bookEvent},
    _ => <String, Object?>{'label': 'Name', 'value': _name},
  };
  final surface = await pumpSurface(
    tester,
    messages: [
      createSurface(
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['subject', for (final other in others) other['id']],
          },
          {'id': 'subject', 'component': type, ...required, ...properties},
          {'id': 'label', 'component': 'Text', 'text': 'Book'},
          {'id': 'sendLabel', 'component': 'Text', 'text': 'Send'},
          ...others,
        ],
        data: data,
        sendDataModel: sendDataModel,
      ),
    ],
    catalog: catalog,
  );
  return (surface: surface, scope: () => latest);
}
