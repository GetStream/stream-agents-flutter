import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// How a reply's text is read as A2UI messages, and how a reply that grows or
// changes is applied.
void main() {
  group('the messages of a reply', () {
    testWidgets('are the objects on separate lines', (tester) async {
      await _show(tester, '${textSurface('a', 'Ohrid')}\n${textSurface('b', 'Struga')}');

      expect(find.text('Ohrid'), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets('leave out an object cut off at the end of the text', (tester) async {
      final second = textSurface('b', 'Struga');
      await _show(tester, '${textSurface('a', 'Ohrid')}\n${second.substring(0, second.length - 3)}', isStreaming: true);

      expect(find.text('Ohrid'), findsOneWidget);
      expect(find.text('Struga'), findsNothing);
    });

    testWidgets('take in an object cut off at the end once it is whole', (tester) async {
      final host = testHost();
      final second = textSurface('b', 'Struga');
      await showDocuments(tester, host, {
        'm': a2uiDocument([
          '${textSurface('a', 'Ohrid')}\n${second.substring(0, second.length - 3)}',
        ], isStreaming: true),
      });

      await showDocuments(tester, host, {
        'm': a2uiDocument(['${textSurface('a', 'Ohrid')}\n$second'], isStreaming: true),
      });

      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets('leave out a sentence before and after them', (tester) async {
      final errors = await _show(tester, 'Here is your plan.\n${textSurface('a', 'Ohrid')}\nEnjoy it.');

      expect(find.text('Ohrid'), findsOneWidget);
      expect(errors, isEmpty);
    });

    testWidgets('are each object of a JSON list written as text', (tester) async {
      await _show(tester, '[${textSurface('a', 'Ohrid')}, ${textSurface('b', 'Struga')}]');

      expect(find.text('Ohrid'), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets('keep a pretty-printed object as one message', (tester) async {
      final pretty = const JsonEncoder.withIndent('  ').convert(jsonDecode(textSurface('a', 'Ohrid')));

      await _show(tester, '$pretty\n');

      expect(find.text('Ohrid'), findsOneWidget);
    });

    testWidgets("don't end an object at a brace inside a string", (tester) async {
      await _show(tester, textSurface('a', '} {'));

      expect(find.text('} {'), findsOneWidget);
    });

    testWidgets("don't end a string at an escaped quote", (tester) async {
      await _show(tester, '${textSurface('a', 'say "}"')}${textSurface('b', 'Struga')}');

      expect(find.text('say "}"'), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets("don't start a string at a quote before the first object", (tester) async {
      await _show(tester, 'A 5" screen.\n${textSurface('a', 'Ohrid')}');

      expect(find.text('Ohrid'), findsOneWidget);
    });

    testWidgets('take braces in the text around them for an object, which is reported and skipped', (tester) async {
      final errors = await _show(tester, 'Use {curly} braces.\n${textSurface('a', 'Ohrid')}');

      expect(find.text('Ohrid'), findsOneWidget);
      expect(errors.single.code, A2UIErrorCode.validationFailed);
      expect(errors.single.message, "A message of the reply's A2UI isn't a JSON object, so it was skipped.");
    });

    testWidgets('keep characters outside ASCII intact', (tester) async {
      await _show(tester, textSurface('a', 'Plaošnik 🌊'));

      expect(find.text('Plaošnik 🌊'), findsOneWidget);
    });

    testWidgets('are none for empty text, which shows nothing', (tester) async {
      final errors = await _show(tester, '');

      expect(tester.widget<AIUIView>(find.byType(AIUIView)).canShow, isFalse);
      expect(errors, isEmpty);
    });

    testWidgets('keep an object holding a messages list as one message', (tester) async {
      await _show(
        tester,
        jsonEncode({
          'messages': [jsonDecode(textSurface('a', 'Ohrid')), jsonDecode(textSurface('b', 'Struga'))],
        }),
      );

      expect(find.text('Ohrid'), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets('are none after a { that is never closed', (tester) async {
      await _show(tester, 'Hmm :{\n${textSurface('a', 'Ohrid')}');

      expect(find.text('Ohrid'), findsNothing);
    });

    testWidgets('are split at lines that end with a carriage return', (tester) async {
      await _show(tester, '${textSurface('a', 'Ohrid')}\r\n${textSurface('b', 'Struga')}\r\n');

      expect(find.text('Ohrid'), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });
  });

  group('a reply whose messages', () {
    testWidgets('grow applies the new ones to its surfaces as they are', (tester) async {
      final host = testHost();
      await showDocuments(tester, host, {'m': a2uiDocument(_form, isStreaming: true)});
      await tester.enterText(find.byType(EditableText), 'ada@example.com');

      await showDocuments(tester, host, {
        'm': a2uiDocument([..._form, textSurface('more', 'Struga')], isStreaming: true),
      });

      expect(find.text('Struga'), findsOneWidget);
      expect(find.text('Typed: ada@example.com'), findsOneWidget);
    });

    testWidgets('grow only by a message still being written stay as they are', (tester) async {
      final host = testHost();
      await showDocuments(tester, host, {'m': a2uiDocument(_form, isStreaming: true)});
      await tester.enterText(find.byType(EditableText), 'ada@example.com');

      await showDocuments(tester, host, {
        'm': a2uiDocument([..._form, '{"version":"1.0","createSur'], isStreaming: true),
      });

      expect(find.text('Typed: ada@example.com'), findsOneWidget);
    });

    testWidgets('change start its surfaces again', (tester) async {
      final host = testHost();
      await showDocuments(tester, host, {'m': a2uiDocument(_form, isStreaming: true)});
      await tester.enterText(find.byType(EditableText), 'ada@example.com');

      await showDocuments(tester, host, {
        'm': a2uiDocument([_form.first, _formComponents(prefix: 'Entered')], isStreaming: true),
      });

      expect(find.text('Entered: '), findsOneWidget);
    });

    testWidgets('change and grow start its surfaces again', (tester) async {
      final host = testHost();
      await showDocuments(tester, host, {'m': a2uiDocument(_form, isStreaming: true)});
      await tester.enterText(find.byType(EditableText), 'ada@example.com');

      await showDocuments(tester, host, {
        'm': a2uiDocument([
          _form.first,
          _formComponents(prefix: 'Entered'),
          textSurface('more', 'Struga'),
        ], isStreaming: true),
      });

      expect(find.text('Entered: '), findsOneWidget);
      expect(find.text('Struga'), findsOneWidget);
    });

    testWidgets('lose one start its surfaces again', (tester) async {
      final host = testHost();
      await showDocuments(tester, host, {
        'm': a2uiDocument([..._form, textSurface('more', 'Struga')], isStreaming: true),
      });
      await tester.enterText(find.byType(EditableText), 'ada@example.com');

      await showDocuments(tester, host, {'m': a2uiDocument(_form, isStreaming: true)});

      expect(find.text('Struga'), findsNothing);
      expect(find.text('Typed: '), findsOneWidget);
    });
  });
}

// A field bound to `/email` and a text showing what it holds after [prefix].
String _formComponents({String prefix = 'Typed'}) => updateComponents(
  inColumn([
    {
      'id': 'field',
      'component': 'TextField',
      'label': 'Email',
      'value': {'@path': '/email'},
    },
    {
      'id': 'typed',
      'component': 'Text',
      'text': {
        '@call': 'formatString',
        'args': {'value': '$prefix: \${/email}'},
      },
    },
  ]),
);

final _form = [createSurface(const []), _formComponents()];

// Shows a reply of [content], and gives the problems reported with it.
Future<List<A2UIError>> _show(WidgetTester tester, String content, {bool isStreaming = false}) async {
  final errors = <A2UIError>[];
  await showDocuments(tester, testHost(errors: errors), {
    'm': a2uiDocument([content], isStreaming: isStreaming),
  });
  await tester.pump();
  return errors;
}
