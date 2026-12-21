import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import '../a2ui_test_app.dart';

// An obscured field only hides its text on screen. As in A2UI's own login
// form, what a person types into it is data like any other, which the agent
// that owns the surface reads when its action asks for it.
void main() {
  testWidgets("what a person typed into an obscured field is in an event's context", (tester) async {
    final surface = await pumpSurface(tester, components: _login(), data: _data);

    await _logIn(tester);

    expect(surface.actions.single.payload['context'], {'user': 'ada', 'password': 'hunter2'});
  });

  testWidgets("what a person typed into an obscured field is in an event's userMessage", (tester) async {
    final surface = await pumpSurface(tester, components: _login(), data: _data);

    await _logIn(tester);

    expect(surface.actions.single.payload['userMessage'], 'Log in as ada with hunter2');
  });

  testWidgets('a tool an action runs gets what a person typed into an obscured field', (tester) async {
    final runs = <Map<String, Object?>>[];
    await pumpSurface(
      tester,
      components: _login(
        action: {
          'functionCall': {
            '@call': 'lookUpAccount',
            'args': {
              'user': {'@path': '/user'},
              'password': {'@path': '/password'},
            },
          },
        },
      ),
      data: _data,
      tools: [
        AgentTool(
          name: 'lookUpAccount',
          description: 'Looks up an account.',
          run: (arguments) async {
            runs.add(Map.of(arguments));
            return '';
          },
        ),
      ],
    );

    await _logIn(tester);

    expect(runs.single, {'user': 'ada', 'password': 'hunter2'});
  });
}

const _data = {'user': 'ada'};

// Types the password and taps the button.
Future<void> _logIn(WidgetTester tester) async {
  await tester.enterText(find.byType(EditableText).last, 'hunter2');
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
}

// A login form: a user name field, a password field, and a button with
// [action].
List<Map<String, Object?>> _login({Map<String, Object?>? action}) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['user', 'password', 'login'],
  },
  {
    'id': 'user',
    'component': 'TextField',
    'label': 'User',
    'value': {'@path': '/user'},
  },
  {
    'id': 'password',
    'component': 'TextField',
    'label': 'Password',
    'variant': 'obscured',
    'value': {'@path': '/password'},
  },
  {
    'id': 'login',
    'component': 'Button',
    'child': 'login_label',
    'action':
        action ??
        {
          'event': {
            'name': 'log_in',
            'userMessage': {
              '@call': 'formatString',
              'args': {'value': r'Log in as ${/user} with ${/password}'},
            },
            'context': {
              'user': {'@path': '/user'},
              'password': {'@path': '/password'},
            },
          },
        },
  },
  {'id': 'login_label', 'component': 'Text', 'text': 'Log in'},
];
