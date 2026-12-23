import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';

// A small trip-planning surface the tests share: a column with a title, a
// bound text, an email field and a button whose action names an event.

const planComponents = [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['title', 'pace', 'email', 'update'],
  },
  {'id': 'title', 'component': 'Text', 'text': 'A weekend in Ohrid'},
  {
    'id': 'pace',
    'component': 'Text',
    'text': {'@path': '/pace/0'},
  },
  {
    'id': 'email',
    'component': 'TextField',
    'label': 'Email',
    'value': {'@path': '/email'},
  },
  {
    'id': 'update',
    'component': 'Button',
    'child': 'update_label',
    'action': {
      'event': {
        'name': 'update_plan',
        'userMessage': 'Update the plan',
        'context': {
          'pace': {'@path': '/pace'},
        },
      },
    },
  },
  {'id': 'update_label', 'component': 'Text', 'text': 'Update the plan'},
];

const planData = {
  'pace': ['relaxed'],
  'email': 'person@example.com',
};

// The basic catalog, whose components of [types] also keep the scope they
// were last built with, by id, so a test can read and write through it.
final class ScopeProbe {
  ScopeProbe(Set<String> types) {
    var catalog = A2UICatalog.basic;
    for (final type in types) {
      final builder = A2UICatalog.basic[type]!;
      catalog = catalog.replacing(type, (context, scope) {
        scopes[scope.id] = scope;
        return builder(context, scope);
      });
    }
    this.catalog = catalog;
  }

  late final A2UICatalog catalog;
  final scopes = <String, A2UIComponentScope>{};

  A2UIComponentScope operator [](String id) => scopes[id]!;
}

// Shows the plan surface, whose components of [types] keep their scopes.
Future<ScopeProbe> pumpPlan(WidgetTester tester, Set<String> types) async {
  final probe = ScopeProbe(types);
  await pumpSurface(tester, components: planComponents, data: planData, catalog: probe.catalog);
  return probe;
}

// The message that creates surface [surfaceId], whose root shows [text].
String textSurface(String surfaceId, String text) => createSurface([
  {'id': 'root', 'component': 'Text', 'text': text},
], surfaceId: surfaceId);

// A root column that lists one text [count] times.
List<Map<String, Object?>> listing(int count) => [
  {'id': 'root', 'component': 'Column', 'children': List.filled(count, 'text')},
  {'id': 'text', 'component': 'Text', 'text': 'x'},
];

// The agent's message [id] whose UI is [document].
AIMessage replyMessage(String id, AIUIPart document) {
  return AIMessage(id: id, role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]);
}

// Shows the replies of [documents], by message id, through [host], one below
// the other, as a conversation does.
Future<void> showDocuments(WidgetTester tester, AIUIHost host, Map<String, AIUIPart> documents) async {
  host.receive([for (final MapEntry(:key, :value) in documents.entries) replyMessage(key, value)]);
  await tester.pumpWidget(
    surfaceApp(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final MapEntry(:key, :value) in documents.entries) AIUIView(host: host, document: value, messageId: key),
        ],
      ),
    ),
  );
}
