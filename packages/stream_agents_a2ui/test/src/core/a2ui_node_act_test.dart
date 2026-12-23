import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// What a tap on a component runs, and what it sends.
void main() {
  testWidgets('a tap on a button whose action names an event sends it', (tester) async {
    final surface = await _pumpPlan(tester);

    await _tap(tester, 'Update the plan');

    final action = surface.actions.single;
    expect(action.messageId, TestSurface.messageId);
    expect(action.format, AIUIFormat.a2ui);
    expect(action.name, 'update_plan');
    expect(action.label, 'Update the plan');
    expect(action.payload, {
      'surfaceId': 's',
      'sourceComponentId': 'update',
      'context': {
        'pace': ['relaxed'],
      },
      'userMessage': 'Update the plan',
    });
  });

  testWidgets('a tap on a component without an action sends nothing', (tester) async {
    final surface = await _pumpPlan(tester);

    await _tap(tester, 'A weekend in Ohrid');

    expect(surface.actions, isEmpty);
  });

  testWidgets("the app's own link opener throwing is reported", (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors, open: (_) => throw StateError('no browser'));
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(_openUrlButton)]),
    });

    await _tap(tester, 'Open');

    expect(errors.single.code, A2UIErrorCode.executionError);
    expect(errors.single.message, contains('no browser'));
    expect(tester.takeException(), isA<StateError>());
  });

  testWidgets("an event whose context reads a path that can't be read is reported", (tester) async {
    final surface = await pumpSurface(tester, components: _badPathButton);

    await _tap(tester, 'Book');

    expect(surface.errors.single.code, A2UIErrorCode.expressionError);
  });

  testWidgets("an event whose context reads a path that can't be read isn't sent", (tester) async {
    final surface = await pumpSurface(tester, components: _badPathButton);

    await _tap(tester, 'Book');

    expect(surface.actions, isEmpty);
  });

  testWidgets('a function call runs without sending an action', (tester) async {
    final surface = await pumpSurface(tester, components: _openUrlButton);

    await _tap(tester, 'Open');

    expect(surface.actions, isEmpty);
    expect(surface.links, [Uri.parse('https://example.com')]);
  });

  testWidgets('no event is sent from a button of a reply that was removed', (tester) async {
    final surface = await _pumpPlan(tester);

    surface.host.receive([]);
    await _tap(tester, 'Update the plan');

    expect(surface.actions, isEmpty);
  });

  testWidgets('no event is sent from a button whose surface was deleted', (tester) async {
    final surface = await _pumpPlan(tester);

    surface.host.receive([
      replyMessage(TestSurface.messageId, a2uiDocument([_plan, deleteSurface()], isStreaming: true)),
    ]);
    await _tap(tester, 'Update the plan');

    expect(surface.actions, isEmpty);
  });

  testWidgets('no event is sent from a button of before the messages changed, though its surface is back', (
    tester,
  ) async {
    final surface = await _pumpPlan(tester);

    surface.host.receive([
      replyMessage(
        TestSurface.messageId,
        a2uiDocument([
          createSurface(const [], surfaceId: 'first'),
          _plan,
        ], isStreaming: true),
      ),
    ]);
    await _tap(tester, 'Update the plan');

    expect(surface.actions, isEmpty);
  });
}

final _plan = createSurface(planComponents, data: planData);

Future<TestSurface> _pumpPlan(WidgetTester tester) {
  return pumpSurface(tester, messages: [_plan], isStreaming: true);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pump();
}

const _openUrlButton = [
  {
    'id': 'root',
    'component': 'Button',
    'child': 'label',
    'action': {
      'functionCall': {
        '@call': 'openUrl',
        'args': {'url': 'https://example.com'},
      },
    },
  },
  {'id': 'label', 'component': 'Text', 'text': 'Open'},
];

const _badPathButton = [
  {
    'id': 'root',
    'component': 'Button',
    'child': 'label',
    'action': {
      'event': {
        'name': 'book',
        'context': {
          'name': {'@path': '/name/~2'},
        },
      },
    },
  },
  {'id': 'label', 'component': 'Text', 'text': 'Book'},
];
