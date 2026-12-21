import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

final _library = OpenUILibrary.standard;

Future<TestReply> _pump(WidgetTester tester, String program, {bool isStreaming = false, OpenUILibrary? library}) async {
  final reply = await pumpReply(tester, program, isStreaming: isStreaming, library: library ?? _library);
  await tester.pump();
  return reply;
}

Future<void> _update(WidgetTester tester, TestReply reply, String program, {bool isStreaming = false}) async {
  await reply.update(program, isStreaming: isStreaming);
  await tester.pump();
}

const _required = 'FormControl("Email", Input("email", "", "email", {required: true}))';
const _required2 = 'FormControl("Phone", Input("phone", "", "text", {required: true}))';

String _tabs(String first, String second) => 'Tabs([TabItem("a", "A", [$first]), TabItem("b", "B", [$second])])';

String _form(String fields) =>
    '''
root = Stack([Form("f", Buttons([Button("Go", @ToAssistant("Go"))]), [$fields])])
''';

// The value the form `f` sends for its field [name] when the person taps Go.
Future<Object?> _sent(WidgetTester tester, TestReply reply, String name) async {
  await tester.tap(find.text('Go'));
  await tester.pump();
  final values = reply.actions.last.payload['values'] as Map?;
  return ((values?['f'] as Map?)?[name] as Map?)?['value'];
}

void main() {
  group('a form spread over tabs', () {
    testWidgets('blocks a submit from another tab and shows the tab with the error', (tester) async {
      final reply = await _pump(tester, _form(_tabs(_required, 'TextContent("Other")')));
      await tester.tap(find.text('B'));
      await tester.pump();
      expect(find.text('Email'), findsNothing);

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(reply.actions, isEmpty);
      expect(find.text('Email', findRichText: true), findsOneWidget);
      expect(find.text('This field is required'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
    });

    testWidgets('shows the tab of the first invalid field', (tester) async {
      final reply = await _pump(
        tester,
        _form(
          'Tabs([TabItem("a", "A", [TextContent("Intro")]), TabItem("b", "B", [$_required]), TabItem("c", "C", [$_required2])])',
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(reply.actions, isEmpty);
      expect(find.text('Email', findRichText: true), findsOneWidget);
      expect(find.text('Phone', findRichText: true), findsNothing);
    });

    testWidgets('a valid hidden field does not block, and the defaults of hidden fields are kept', (tester) async {
      final reply = await _pump(
        tester,
        _form(
          _tabs(
            'FormControl("Name", Input("name", "", "text", {required: true}, "Ann"))',
            'FormControl("Phone", Input("phone", "", "text", {required: true}, "123")), '
                'FormControl("Plan", RadioGroup("plan", [RadioItem("Free", "", "free"), RadioItem("Pro", "", "pro")], "pro", {required: true}))',
          ),
        ),
      );

      expect(await _sent(tester, reply, 'plan'), 'pro');
      expect(reply.actions, hasLength(1));
    });

    testWidgets('a hidden field with a literal value passes its required check without keeping it', (tester) async {
      final reply = await _pump(
        tester,
        _form(_tabs('TextContent("One")', 'FormControl("Phone", Input("phone", "", "text", {required: true}, "123"))')),
      );

      expect(await _sent(tester, reply, 'phone'), isNull);
      expect(reply.actions, hasLength(1));
    });

    testWidgets('keeps nothing while the reply streams, and the defaults once it ends', (tester) async {
      String program(String plan) => _form(
        _tabs(
          'TextContent("One")',
          'FormControl("Plan", RadioGroup("plan", [RadioItem("Free", "", "free"), RadioItem("Pro", "", "pro")], "$plan"))',
        ),
      );
      // A default kept while the reply streams would outlast the one it ends with.
      final reply = await _pump(tester, program('free'), isStreaming: true);

      await _update(tester, reply, program('pro'));

      expect(await _sent(tester, reply, 'plan'), 'pro');
    });

    testWidgets('a reply written again drops the rules of what it no longer holds', (tester) async {
      final reply = await _pump(tester, _form(_tabs(_required, 'TextContent("Other")')));

      await _update(tester, reply, _form(_tabs('TextContent("One")', 'TextContent("Other")')));
      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.actions, hasLength(1));
    });

    testWidgets('a field that is on screen is checked with its own rules', (tester) async {
      final reply = await _pump(
        tester,
        _form(_tabs(_required, 'TextContent("Other")')),
      );

      await tester.enterText(find.byType(TextField), 'a@b.c');
      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.actions, hasLength(1));
    });
  });

  group('a form spread over an accordion', () {
    testWidgets('opens the item with the first invalid field', (tester) async {
      final reply = await _pump(
        tester,
        _form('Accordion([AccordionItem("a", "One", [$_required]), AccordionItem("b", "Two", [$_required2])])'),
      );
      expect(find.text('Email'), findsNothing);

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(reply.actions, isEmpty);
      expect(find.text('Email', findRichText: true), findsOneWidget);
      expect(find.text('This field is required'), findsOneWidget);
    });

    testWidgets('reveals an accordion inside a tab, outermost first', (tester) async {
      final reply = await _pump(
        tester,
        _form(
          _tabs(
            'TextContent("Intro")',
            'Accordion([AccordionItem("x", "Inner", [$_required])])',
          ),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(reply.actions, isEmpty);
      expect(find.text('Email', findRichText: true), findsOneWidget);
      expect(find.text('This field is required'), findsOneWidget);
    });
  });

  group('a form spread over sections', () {
    testWidgets('opens the section with the first invalid field', (tester) async {
      final reply = await _pump(
        tester,
        '''
root = Card([Form("f", Buttons([Button("Go", @ToAssistant("Go"))]), [SectionBlock([SectionItem("a", "One", [TextContent("First")]), SectionItem("b", "Two", [$_required])])])])
''',
        library: OpenUILibrary.chat,
      );
      expect(find.text('Email'), findsNothing);

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();

      expect(reply.actions, isEmpty);
      expect(find.text('Email', findRichText: true), findsOneWidget);
    });
  });
}
