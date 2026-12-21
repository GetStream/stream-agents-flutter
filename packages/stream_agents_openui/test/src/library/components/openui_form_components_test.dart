import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';

final _library = OpenUILibrary.standard;

Future<TestReply> _pump(WidgetTester tester, String program, {bool isStreaming = false}) =>
    pumpReply(tester, program, isStreaming: isStreaming, library: _library);

// A program of [fields] in the form `f`, which its Send button sends.
String _inForm(String fields) =>
    'root = Stack([Form("f", Buttons([Button("Send", @ToAssistant("Send"))]), [$fields])])';

// The value the form `f` sends for its field [name] when the person taps Send.
Future<Object?> _sent(WidgetTester tester, TestReply reply, String name) async {
  await tester.tap(find.text('Send'));
  await tester.pump();
  final values = reply.actions.last.payload['values'] as Map?;
  return ((values?['f'] as Map?)?[name] as Map?)?['value'];
}

// [reply]'s view in the tree [wrap] builds around it.
Future<void> _showIn(WidgetTester tester, TestReply reply, Widget Function(Widget view) wrap) async {
  await tester.pumpWidget(wrap(AIUIView(host: reply.host, document: reply.document, messageId: TestReply.messageId)));
}

// The day [date] as the fields write it.
String _day(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

const _contact = '''
root = Card([form])
form = Form("contact", buttons, [name, pass])
name = FormControl("Name", Input("name", "Your name", "text", {required: true, minLength: 2}), "As on your ID")
pass = FormControl("Password", Input("secret", "", "password"))
buttons = Buttons([send, later])
send = Button("Send", @ToAssistant("Send"))
later = Button("Later", @ToAssistant("Later"), "secondary")
''';

void main() {
  group('Form', () {
    testWidgets('a FormControl shows its label, a required mark and its hint', (tester) async {
      await _pump(tester, _contact);

      expect(
        find.byWidgetPredicate(
          (widget) => widget is RichText && widget.text.toPlainText(includeSemanticsLabels: false) == 'Name *',
        ),
        findsOneWidget,
      );
      expect(find.text('As on your ID'), findsOneWidget);
    });

    testWidgets('a single field is named by its FormControl label, and a required one reads as required', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _contact);

      final name = tester.getSemantics(find.byType(TextField).first);
      expect(name.label, 'Name');
      expect(name, isSemantics(isRequired: true));
      // The password has an empty placeholder, so the label is all it is named by.
      final password = tester.getSemantics(find.byType(TextField).last);
      expect(password.label, 'Password');
      expect(password, isNot(isSemantics(isRequired: true)));
      handle.dispose();
    });

    testWidgets('a Select, a DatePicker and a TextArea are named by their FormControl label', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, '''
root = Stack([form])
form = Form("f", buttons, [FormControl("Size", Select("size", [SelectItem("s", "Small")])), FormControl("Day", DatePicker("day")), FormControl("Notes", TextArea("notes"))])
buttons = Buttons([Button("Send", @ToAssistant("Send"))])
''');

      final fields = find.byType(TextField);
      expect(tester.getSemantics(fields.at(0)).label, contains('Size'));
      expect(tester.getSemantics(fields.at(1)).label, contains('Day'));
      expect(tester.getSemantics(fields.at(2)).label, contains('Notes'));
      handle.dispose();
    });

    testWidgets('an Input writes its value and type under the form', (tester) async {
      final reply = await _pump(tester, _contact);

      await tester.enterText(find.byType(TextField).first, 'Ann');
      await tester.tap(find.text('Send'));
      await tester.pump();

      final values = reply.actions.single.payload['values']! as Map;
      expect((values['contact']! as Map)['name'], {'value': 'Ann', 'componentType': 'Input'});
    });

    testWidgets('a field is checked when it loses focus, and its error hides while it is edited', (tester) async {
      await _pump(tester, _contact);

      await tester.enterText(find.byType(TextField).first, 'A');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(find.text('Must be at least 2 characters'), findsOneWidget);
      expect(find.text('As on your ID'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'An');
      await tester.pump();
      expect(find.text('Must be at least 2 characters'), findsNothing);
    });

    testWidgets('a primary button checks the form and runs nothing while a field fails', (tester) async {
      final reply = await _pump(tester, _contact);

      await tester.tap(find.text('Send'));
      await tester.pump();

      expect(reply.actions, isEmpty);
      expect(find.text('This field is required'), findsOneWidget);
    });

    testWidgets('a secondary button runs without checking the form', (tester) async {
      final reply = await _pump(tester, _contact);

      await tester.tap(find.text('Later'));
      await tester.pump();

      expect(reply.actions.single.label, 'Later');
      expect(reply.actions.single.payload['form'], 'contact');
      expect(find.text('This field is required'), findsNothing);
    });

    testWidgets('a primary button sends the form state without the password', (tester) async {
      final reply = await _pump(tester, _contact);

      await tester.enterText(find.byType(TextField).first, 'Ann');
      await tester.enterText(find.byType(TextField).last, 'hunter2');
      await tester.tap(find.text('Send'));
      await tester.pump();

      final action = reply.actions.single;
      expect(action.name, 'continue_conversation');
      expect(action.label, 'Send');
      final values = action.payload['values']! as Map;
      expect((values['contact']! as Map).keys, ['name']);
      expect(action.payload.toString(), isNot(contains('hunter2')));
    });

    testWidgets('a password is obscured', (tester) async {
      await _pump(tester, _contact);

      expect(tester.widget<TextField>(find.byType(TextField).last).obscureText, isTrue);
    });

    testWidgets('a password is as tall as the other fields and ends with the done action', (tester) async {
      await _pump(tester, _contact);

      final plain = tester.getSize(find.byType(StreamTextInput).first);
      final password = tester.getSize(find.byType(TextField).last);
      expect(password.height, plain.height);
      expect(tester.widget<TextField>(find.byType(TextField).last).textInputAction, TextInputAction.done);
    });

    testWidgets('a field already holding a value shows it in its first frame, not its placeholder', (tester) async {
      await _pump(tester, r'''
$city = "Oslo"
root = Stack([Form("f", Buttons([Button("Go")]), [FormControl("City", Input("city", "Pick a city", "text", {}, $city))])])
''');

      final hint = find.ancestor(of: find.text('Pick a city'), matching: find.byType(AnimatedOpacity));
      expect(tester.renderObject<RenderAnimatedOpacity>(hint.first).opacity.value, 0);
      expect(find.text('Oslo'), findsOneWidget);
    });

    testWidgets('a field the reply takes the focus from is not checked while it streams again', (tester) async {
      final reply = await _pump(tester, _contact);

      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      await reply.update(_contact, isStreaming: true);
      await tester.pump();

      expect(find.text('This field is required'), findsNothing);
    });

    testWidgets('a primary button whose plan neither talks nor mutates skips the check', (tester) async {
      final reply = await _pump(tester, r'''
$done = false
root = Stack([Form("f", Buttons([Button("Mark", Action([@Set($done, true)]))]), [FormControl("N", Input("n", "", "text", {required: true}))]), TextContent($done ? "Done" : "Not done")])
''');

      await tester.tap(find.text('Mark'));
      await tester.pump();

      expect(find.text('Done'), findsOneWidget);
      expect(reply.actions, isEmpty);
      expect(find.text('This field is required'), findsNothing);
    });

    testWidgets('fields and buttons are disabled while the reply streams', (tester) async {
      await _pump(tester, _contact, isStreaming: true);

      expect(tester.widget<TextField>(find.byType(TextField).first).enabled, isFalse);
      expect(tester.widget<StreamButton>(find.widgetWithText(StreamButton, 'Send')).props.onPressed, isNull);
    });
  });

  group('bound fields', () {
    testWidgets('an Input shows its variable as it changes and writes it back', (tester) async {
      await _pump(tester, r'''
$q = "hi"
root = Stack([Input("q", "", "text", null, $q), Button("Set", @Set($q, "there")), TextContent("Q is " + $q)])
''');
      expect(find.text('hi'), findsOneWidget);

      await tester.tap(find.text('Set'));
      await tester.pump();
      await tester.pump();
      expect(find.text('there'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'typed');
      await tester.pump();
      expect(find.text('Q is typed'), findsOneWidget);
    });
  });

  group('bound defaults', () {
    const radio =
        r'RadioGroup("plan", [RadioItem("Free", "", "free"), RadioItem("Pro", "", "pro")], "pro", null, $plan)';
    const checks = r'CheckBoxGroup("o", [CheckBoxItem("A", "", "a", true), CheckBoxItem("B", "", "b")], null, $o)';
    const slider = r'Slider("v", "continuous", 0, 100, null, [25], null, null, $v)';

    for (final (name, field, variable) in [
      ('RadioGroup', radio, r'$plan'),
      ('CheckBoxGroup', checks, r'$o'),
      ('Slider', slider, r'$v'),
    ]) {
      testWidgets('a $name leaves an unset variable unset', (tester) async {
        await _pump(
          tester,
          '$variable = null\nroot = Stack([$field, TextContent($variable == null ? "Unset" : "Set")])',
        );
        await tester.pump();

        expect(find.text('Unset'), findsOneWidget);
      });
    }

    testWidgets('a variable that has a value keeps it', (tester) async {
      await _pump(tester, '''
\$plan = "free"
\$o = {a: false, b: true}
\$v = [60]
root = Stack([$radio, $checks, $slider])
''');

      expect(tester.getSemantics(find.text('Free')).flagsCollection.isChecked, CheckedState.isTrue);
      expect(tester.widgetList<StreamCheckbox>(find.byType(StreamCheckbox)).map((box) => box.props.value), [
        false,
        true,
      ]);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 60);
    });

    testWidgets('a required bound RadioGroup asks for a choice until the person makes one', (tester) async {
      final reply = await _pump(tester, r'''
$plan = null
root = Stack([Form("f", Buttons([Button("Go", @ToAssistant("Go"))]), [FormControl("P", RadioGroup("plan", [RadioItem("Free", "", "free"), RadioItem("Pro", "", "pro")], "pro", {required: true}, $plan))])])
''');

      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(reply.actions, isEmpty);
      expect(find.text('This field is required'), findsOneWidget);

      await tester.tap(find.text('Pro'));
      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(reply.actions, hasLength(1));
    });
  });

  group('choices', () {
    testWidgets('a Select opens its options and writes the one chosen', (tester) async {
      final reply = await _pump(
        tester,
        _inForm('Select("size", [SelectItem("s", "Small"), SelectItem("l", "Large")], "Pick one")'),
      );
      expect(find.text('Pick one'), findsOneWidget);

      await tester.tap(find.text('Pick one'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();

      expect(find.text('Large'), findsOneWidget);
      expect(await _sent(tester, reply, 'size'), 'l');
    });

    testWidgets('a CheckBoxGroup keeps its defaults once the reply ends, and writes each toggle', (tester) async {
      // Defaults kept while the reply streams would outlast the ones it ends with.
      final reply = await _pump(
        tester,
        _inForm('CheckBoxGroup("opts", [CheckBoxItem("A", "", "a"), CheckBoxItem("B", "", "b", true)])'),
        isStreaming: true,
      );

      await reply.update(
        _inForm('CheckBoxGroup("opts", [CheckBoxItem("A", "", "a", true), CheckBoxItem("B", "", "b")])'),
        isStreaming: false,
      );
      await tester.pump();
      expect(await _sent(tester, reply, 'opts'), {'a': true, 'b': false});

      await tester.tap(find.text('B'));
      await tester.pump();
      expect(await _sent(tester, reply, 'opts'), {'a': true, 'b': true});
      expect(tester.widgetList<StreamCheckbox>(find.byType(StreamCheckbox)).map((box) => box.props.value), [
        true,
        true,
      ]);
    });

    testWidgets('a SwitchGroup draws switches', (tester) async {
      await _pump(tester, 'root = Stack([SwitchGroup("s", [SwitchItem("Wifi", "", "wifi", true)])])');

      expect(tester.widget<StreamSwitch>(find.byType(StreamSwitch)).props.value, isTrue);
    });

    testWidgets('a RadioGroup keeps its default and writes the value tapped', (tester) async {
      final reply = await _pump(
        tester,
        _inForm('RadioGroup("plan", [RadioItem("Free", "", "free"), RadioItem("Pro", "", "pro")], "free")'),
      );
      expect(await _sent(tester, reply, 'plan'), 'free');

      await tester.tap(find.text('Pro'));
      await tester.pump();

      expect(await _sent(tester, reply, 'plan'), 'pro');
      expect(
        tester.getSemantics(find.text('Pro')),
        matchesSemantics(
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: true,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
          label: 'Pro',
          isSelected: true,
          hasSelectedState: true,
        ),
      );
    });

    testWidgets('Chips choose several, and a single choice clears when tapped again', (tester) async {
      final reply = await _pump(
        tester,
        _inForm(
          'Chips("tags", "multiple", [ChipItem("a", "A"), ChipItem("b", "B")]), Chips("one", "single", [ChipItem("x", "X")])',
        ),
      );

      await tester.tap(find.text('A'));
      await tester.pump();
      await tester.tap(find.text('B'));
      await tester.pump();
      expect(await _sent(tester, reply, 'tags'), ['a', 'b']);

      await tester.tap(find.text('X'));
      await tester.pump();
      expect(await _sent(tester, reply, 'one'), 'x');
      await tester.tap(find.text('X'));
      await tester.pump();
      expect(await _sent(tester, reply, 'one'), isNull);
      expect(tester.getSemantics(find.text('X')).flagsCollection.isChecked, CheckedState.isFalse);
    });

    testWidgets('a disabled chip can not be chosen', (tester) async {
      final reply = await _pump(tester, _inForm('Chips("t", "multiple", [ChipItem("a", "A", null, true)])'));

      await tester.tap(find.text('A'));
      await tester.pump();

      expect(await _sent(tester, reply, 't'), isNull);
      expect(tester.getSemantics(find.text('A')).flagsCollection.isChecked, CheckedState.isFalse);
    });

    testWidgets('OptionCards choose one by default', (tester) async {
      final reply = await _pump(
        tester,
        _inForm('OptionCards("plan", null, [OptionCard("a", "Basic"), OptionCard("b", "Plus")])'),
      );

      await tester.tap(find.text('Basic'));
      await tester.pump();
      await tester.tap(find.text('Plus'));
      await tester.pump();

      expect(await _sent(tester, reply, 'plan'), 'b');
      expect(tester.getSemantics(find.text('Basic')).flagsCollection.isChecked, CheckedState.isFalse);
    });

    testWidgets('OptionCards in a form keep fitting their content as it streams in', (tester) async {
      const program = '''
root = Card([form])
form = Form("trip", buttons, [control])
buttons = Buttons([send])
send = Button("Plan", @ToAssistant("Plan"))
control = FormControl("Trip Type", cards, "What kind of trip are you planning?")
cards = OptionCards("trip-type", "single", [oc1, oc2, oc3, oc4], { required: true })
oc1 = OptionCard("adventure", "Adventure", "Hiking, trekking & outdoor activities", oc1icon)
oc1icon = Icon("mountain", "nature")
oc2 = OptionCard("beach", "Beach & Relaxation", "Sun, sand & leisure", oc2icon)
oc2icon = Icon("waves", "nature")
oc3 = OptionCard("cultural", "Cultural & Historical", "Museums, heritage & local experiences", oc3icon)
oc3icon = Icon("landmark", "buildings")
oc4 = OptionCard("city", "City Break", "Urban exploration & nightlife", oc4icon)
oc4icon = Icon("building-2", "buildings")
''';
      final host = AIUIHost(
        renderers: [OpenUIRenderer(library: _library)],
        send: (_) async {},
      );
      addTearDown(host.dispose);

      // A card that grows while its row mates don't must not be laid out again
      // at the row's old height, which overflows it.
      for (var end = 7; end < program.length + 7; end += 7) {
        final done = end >= program.length;
        final document = AIUIPart(
          format: AIUIFormat.openUI,
          isStreaming: !done,
          content: program.substring(0, done ? program.length : end),
        );
        host.receive([
          AIMessage(id: 'reply', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
        ]);
        await tester.pumpWidget(
          testApp(
            SingleChildScrollView(
              child: AIUIView(host: host, document: document, messageId: 'reply'),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'at $end characters');
      }
    });
  });

  group('Slider', () {
    testWidgets('keeps its default once the reply ends, rounded', (tester) async {
      final reply = await _pump(tester, _inForm('Slider("v", "continuous", 0, 10, null, [3.33333])'));

      expect(find.text('3.333'), findsOneWidget);
      expect(await _sent(tester, reply, 'v'), [3.333]);
    });

    testWidgets('draws a thumb for each end of a range, labelled', (tester) async {
      await _pump(tester, 'root = Stack([Slider("p", "discrete", 0, 100, 10, [20, 80], "Price")])');

      expect(find.byType(Slider), findsNWidgets(2));
      expect(tester.getSemantics(find.byType(Slider).first).label, startsWith('Price, minimum'));
      expect(tester.getSemantics(find.byType(Slider).last).label, startsWith('Price, maximum'));
    });

    testWidgets('snaps a drag to its step and writes it when the drag ends', (tester) async {
      final reply = await _pump(tester, _inForm('Slider("v", "continuous", 0, 10, 5)'));

      await tester.drag(find.byType(Slider), const Offset(130, 0));
      await tester.pump();

      expect(await _sent(tester, reply, 'v'), anyOf(equals([5]), equals([10])));
    });

    testWidgets('bounds default to 0 and 100 and keep max above min', (tester) async {
      Future<(double, double)> boundsOf(String min, String max) async {
        await _pump(tester, '\$min = $min\n\$max = $max\nroot = Stack([Slider("v", "continuous", \$min, \$max)])');
        final slider = tester.widget<Slider>(find.byType(Slider));
        return (slider.min, slider.max);
      }

      expect(await boundsOf('null', 'null'), (0.0, 100.0));
      expect(await boundsOf('5', '5'), (5.0, 6.0));
      expect(await boundsOf('null', '1e20'), (0.0, 1e15));
    });

    testWidgets('a step larger than the range or not positive is dropped; discrete steps by 1', (tester) async {
      Future<int?> divisionsOf(String variant, String step) async {
        await _pump(tester, 'root = Stack([Slider("v", "$variant", 0, 10, $step)])');
        return tester.widget<Slider>(find.byType(Slider)).divisions;
      }

      expect(await divisionsOf('continuous', '20'), isNull);
      expect(await divisionsOf('continuous', '-1'), isNull);
      expect(await divisionsOf('discrete', 'null'), 10);
      expect(await divisionsOf('continuous', '2'), 5);
    });

    testWidgets('values are clamped, ordered, and at most two', (tester) async {
      Future<List<double>> valuesOf(String values) async {
        await _pump(tester, 'root = Stack([Slider("v", "continuous", 0, 100, null, $values)])');
        return [for (final slider in tester.widgetList<Slider>(find.byType(Slider))) slider.value];
      }

      expect(await valuesOf('[80, 20, 50]'), [20, 80]);
      expect(await valuesOf('[-5]'), [0]);
      expect(await valuesOf('"x"'), [0]);
    });
  });

  group('DatePicker', () {
    testWidgets('writes the day picked as yyyy-MM-dd', (tester) async {
      final reply = await _pump(tester, _inForm('DatePicker("d")'));

      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(await _sent(tester, reply, 'd'), _day(DateTime.now()));
    });

    testWidgets('a range shows its days and a picked end sets an unset start', (tester) async {
      final reply = await _pump(
        tester,
        _inForm('DatePicker("r", "range", null, {from: "2026-01-02", to: "2026-01-05"}), DatePicker("e", "range")'),
      );
      expect(find.text('2026-01-02'), findsOneWidget);
      expect(find.text('2026-01-05'), findsOneWidget);

      await tester.tap(find.text('Choose').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final today = _day(DateTime.now());
      expect(await _sent(tester, reply, 'e'), {'to': today, 'from': today});
    });

    testWidgets('a range starting after the last pickable day opens its end picker', (tester) async {
      await _pump(tester, '''
root = Stack([DatePicker("r", "range", null, {from: "2300-01-01"})])
''');

      await tester.tap(find.text('Choose').last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('OK'), findsOneWidget);
    });

    testWidgets('reads the day a string starts with, and no impossible day', (tester) async {
      Future<bool> showsDay(String value) async {
        await _pump(tester, 'root = Stack([DatePicker("d", "single", null, "$value")])');
        return find.text('2026-02-03').evaluate().isNotEmpty;
      }

      expect(await showsDay('2026-02-03T10:00:00Z'), isTrue);
      expect(await showsDay('2026-02-03 10:00'), isTrue);
      expect(await showsDay('2026-02-03garbage'), isFalse);
      expect(await showsDay('2026-02-03-1'), isFalse);
      expect(find.text('Choose'), findsOneWidget);
      await _pump(
        tester,
        'root = Stack([DatePicker("d", "single", null, "2026-02-30"), DatePicker("e", "single", null, "0005-03-01"), DatePicker("f", "single", null, "03/02/2026")])',
      );
      expect(find.text('Choose'), findsNWidgets(3));
    });
  });

  group('buttons', () {
    testWidgets('variants map to core button styles and types', (tester) async {
      await _pump(tester, '''
root = Stack([Button("P"), Button("S", null, "secondary"), Button("T", null, "tertiary"), Button("D", null, "primary", "destructive", "large")])
''');
      StreamButtonProps props(String label) =>
          tester.widget<StreamButton>(find.widgetWithText(StreamButton, label)).props;

      expect(
        (props('P').style, props('P').type, props('P').size),
        (StreamButtonStyle.primary, StreamButtonType.solid, StreamButtonSize.medium),
      );
      expect((props('S').style, props('S').type), (StreamButtonStyle.secondary, StreamButtonType.outline));
      expect((props('T').style, props('T').type), (StreamButtonStyle.secondary, StreamButtonType.ghost));
      expect((props('D').style, props('D').size), (StreamButtonStyle.destructive, StreamButtonSize.large));
    });

    testWidgets('a button without an action sends its label to the assistant', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Button("Hello")])');

      await tester.tap(find.text('Hello'));
      await tester.pump();

      expect(reply.actions.single.name, 'continue_conversation');
      expect(reply.actions.single.label, 'Hello');
    });

    testWidgets('Buttons in a row go to a column when they do not fit', (tester) async {
      await _pump(tester, '''
root = Stack([Buttons([Button("A very long first button label here"), Button("A very long second button label here")])])
''');

      expect(
        tester.getTopLeft(find.text('A very long second button label here')).dy,
        greaterThan(tester.getTopLeft(find.text('A very long first button label here')).dy),
      );
    });

    testWidgets('an IconButton reads as its name and runs its action labelled with it', (tester) async {
      final reply = await _pump(tester, 'root = Stack([IconButton("Refresh", Icon("refresh"))])');

      expect(find.bySemanticsLabel('Refresh'), findsOneWidget);
      await tester.tap(find.byType(StreamButton));
      await tester.pump();

      expect(reply.actions.single.label, 'Refresh');
    });

    testWidgets('an IconButton in a card keeps its own width, at the start', (tester) async {
      await _pump(tester, 'root = Card([IconButton("Refresh", Icon("refresh"))])');

      final button = find.byType(StreamButton);
      expect(tester.getSize(button).width, lessThan(100));
      expect(tester.getTopLeft(button).dx, lessThan(tester.getSize(find.byType(AIUIView)).width / 2));
    });
  });

  group('IconButton shape', () {
    OutlinedBorder? shapeOf(WidgetTester tester) =>
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).style!.shape!.resolve({});

    testWidgets('circle draws a circle', (tester) async {
      await _pump(
        tester,
        'root = Stack([IconButton("Refresh", Icon("refresh"), null, "secondary", "medium", "circle")])',
      );

      expect(shapeOf(tester), const CircleBorder());
    });

    for (final shape in ['', ', null, "secondary", "medium", "square"']) {
      testWidgets('${shape.isEmpty ? 'no shape' : 'square'} draws a square with the theme small corner radius', (
        tester,
      ) async {
        await pumpReply(
          tester,
          'root = Stack([IconButton("Refresh", Icon("refresh")$shape)])',
          library: _library,
          theme: const OpenUIThemeData(smallCornerRadius: 3),
        );

        expect(shapeOf(tester), const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(3))));
      });
    }
  });

  testWidgets('an IconButton in a form never checks it', (tester) async {
    final reply = await _pump(tester, '''
root = Stack([Form("f", Buttons([IconButton("Go", Icon("send"))]), [FormControl("N", Input("n", "", "text", {required: true}))])])
''');

    await tester.tap(find.byType(StreamButton));
    await tester.pump();

    expect(reply.actions.single.label, 'Go');
    expect(find.text('This field is required'), findsNothing);
  });

  testWidgets('Chips keep their default once the reply ends', (tester) async {
    // A default kept while the reply streams would outlast the one it ends with.
    final reply = await _pump(
      tester,
      _inForm('Chips("t", "multiple", [ChipItem("a", "A"), ChipItem("b", "B")], null, ["a"])'),
      isStreaming: true,
    );

    await reply.update(
      _inForm('Chips("t", "multiple", [ChipItem("a", "A"), ChipItem("b", "B")], null, ["b"])'),
      isStreaming: false,
    );
    await tester.pump();

    expect(await _sent(tester, reply, 't'), ['b']);
  });

  group('fields in their forms', () {
    testWidgets('a required password bound to a variable submits once typed', (tester) async {
      final reply = await _pump(tester, r'''
$pw = ""
root = Stack([Form("f", Buttons([Button("Go")]), [FormControl("P", Input("pw", "", "password", {required: true}, $pw))])])
''');

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.actions, hasLength(1));
    });

    testWidgets('a field that replaces one of the same name stays checked', (tester) async {
      final reply = await _pump(tester, '''
root = Stack([Form("f", Buttons([Button("Go")]), [Tabs([TabItem("a", "A", [FormControl("X", Input("x", "", "text", {required: true}))]), TabItem("b", "B", [FormControl("Y", Input("x", "", "text", {required: true}))])])])])
''');

      await tester.tap(find.text('B'));
      await tester.pump();
      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.actions, isEmpty);
      expect(find.text('This field is required'), findsOneWidget);
    });

    testWidgets('a field on screen is checked with its own rules, not those of a hidden one of its name', (
      tester,
    ) async {
      final reply = await _pump(tester, '''
root = Stack([Form("f", Buttons([Button("Go")]), [Tabs([TabItem("a", "A", [FormControl("X", Input("x", "", "text", {required: true}))]), TabItem("b", "B", [FormControl("Y", Input("x", "", "text", {minLength: 5}))])])])])
''');

      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.actions, isEmpty);
    });

    const literalField = '''
root = Stack([Form("f", Buttons([Button("Go")]), [FormControl("N", Input("n", "", "text", {required: true}, "Ann"))])])
''';

    testWidgets('a field shows its literal value', (tester) async {
      await _pump(tester, literalField);

      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'Ann');
    });

    testWidgets('a required field passes with its literal value, which the form does not send', (tester) async {
      final reply = await _pump(tester, literalField);

      await tester.tap(find.text('Go'));
      await tester.pump();

      final values = reply.actions.single.payload['values'] as Map?;
      expect((values?['f'] as Map?)?['n'], isNull);
    });

    testWidgets('a field with a literal value sends what the person edits it to', (tester) async {
      final reply = await _pump(tester, literalField);

      await tester.enterText(find.byType(TextField), 'Bob');
      await tester.tap(find.text('Go'));
      await tester.pump();

      final values = reply.actions.single.payload['values']! as Map;
      expect(((values['f']! as Map)['n']! as Map)['value'], 'Bob');
    });

    testWidgets('a literal value is not kept for a Select or a DatePicker until it is changed', (tester) async {
      final reply = await _pump(
        tester,
        _inForm('Select("s", [SelectItem("a", "A")], null, null, "a"), DatePicker("d", "single", null, "2026-02-03")'),
      );

      expect(await _sent(tester, reply, 's'), isNull);
      expect(await _sent(tester, reply, 'd'), isNull);
    });

    testWidgets('a single choice with a default can be cleared', (tester) async {
      await _pump(tester, 'root = Stack([Chips("c", "single", [ChipItem("a", "A")], null, "a")])');
      expect(find.byIcon(StreamTheme.light().icons.checkmark), findsOneWidget);

      await tester.tap(find.text('A'));
      await tester.pump();

      expect(find.byIcon(StreamTheme.light().icons.checkmark), findsNothing);
    });

    testWidgets('a stepped slider moves by one step from assistive technologies', (tester) async {
      await _pump(tester, 'root = Stack([Slider("v", "continuous", 0, 100, 25)])');

      expect(tester.widget<Slider>(find.byType(Slider)).divisions, 4);
    });
  });

  group('host themes', () {
    const program = '''
root = Stack([CheckBoxGroup("o", [CheckBoxItem("A", "", "a", true), CheckBoxItem("B", "", "b")]), SwitchGroup("s", [SwitchItem("Wifi", "", "wifi", true)]), Input("t", "Type")])
''';

    Future<void> pumpIn(WidgetTester tester, Widget Function(Widget view) app) async {
      final reply = await _pump(tester, program);
      await _showIn(tester, reply, app);
      await tester.pump();
    }

    testWidgets('a Material 2 app draws its checkboxes as Material 3 does', (tester) async {
      await pumpIn(
        tester,
        (view) => MaterialApp(
          theme: ThemeData(useMaterial3: false, extensions: [StreamTheme.light()]),
          home: Material(child: view),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(Theme.of(tester.element(find.byType(StreamCheckbox).first)).useMaterial3, isTrue);
      expect(tester.widgetList<StreamCheckbox>(find.byType(StreamCheckbox)).map((box) => box.props.value), [
        true,
        false,
      ]);
    });

    testWidgets('a host without a Material draws fields, switches and checkboxes', (tester) async {
      await pumpIn(
        tester,
        (view) => MaterialApp(
          theme: ThemeData(useMaterial3: false, extensions: [StreamTheme.light()]),
          home: view,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(StreamSwitch), findsOneWidget);
      expect(find.byType(StreamCheckbox), findsNWidgets(2));
    });
  });

  group('sizes', () {
    testWidgets('a select box grows with the text size', (tester) async {
      final reply = await _pump(tester, 'root = Stack([Select("s", [SelectItem("a", "A")])])');
      Future<double> heightAt(double scale) async {
        await _showIn(
          tester,
          reply,
          (view) => MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: testApp(view),
          ),
        );
        return tester.getSize(find.byType(StreamTextInput)).height;
      }

      expect(await heightAt(2), greaterThan(await heightAt(1)));
    });
  });
}
