import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';

Widget _brand(BuildContext context, OpenUIComponentScope scope) => const Text('brand');
Widget _other(BuildContext context, OpenUIComponentScope scope) => const Text('other');

const _drawn = [
  'CardHeader',
  'TextContent',
  'MarkDownRenderer',
  'Callout',
  'TextCallout',
  'Separator',
  'InlineHeader',
  'Label',
  'Image',
  'ImageBlock',
  'ImageGallery',
  'CodeBlock',
  'Tag',
  'TagBlock',
  'Icon',
  'EntityList',
  'Text',
  'BoldText',
  'IconText',
  'ImageText',
  'ImageTextLarge',
  'MetricIndicatorInline',
  'MetricIndicatorWithStrikethrough',
  'SnippetCardBlock',
  'OverviewCardBlock',
  'ContextCardBlock',
  'CompositeCardBlock',
  'VisualCardBlock',
  'Tabs',
  'Accordion',
  'Steps',
  'Carousel',
  'ListBlock',
  'Table',
  'EditableTable',
  'Form',
  'FormControl',
  'Input',
  'TextArea',
  'Select',
  'DatePicker',
  'Slider',
  'CheckBoxGroup',
  'SwitchGroup',
  'RadioGroup',
  'Chips',
  'OptionCards',
  'Button',
  'Buttons',
  'IconButton',
  'BarChart',
  'LineChart',
  'AreaChart',
  'RadarChart',
  'HorizontalBarChart',
  'PieChart',
  'RadialChart',
  'SingleStackedBarChart',
  'ScatterChart',
];

// The instructions the model is taught for [library].
String _instructions(OpenUILibrary library) {
  return OpenUIRenderer(library: library).capabilities(const [], const [])['instructions']! as String;
}

void main() {
  group('built-in libraries', () {
    test('chat has the chat library components and draws every component with a view', () {
      final chat = OpenUILibrary.chat;

      expect(chat.types, containsAll(['Card', 'SectionBlock', 'FollowUpBlock', 'Col', 'Series']));
      expect(chat.types, isNot(contains('Stack')));
      expect(chat['Card'], isNot(OpenUILibrary.standard['Card']));
      expect(chat['CardHeader'], OpenUILibrary.standard['CardHeader']);
      expect(
        chat.types.where((type) => chat[type] != null),
        unorderedEquals(['Card', 'SectionBlock', 'FollowUpBlock', ..._drawn]),
      );
    });

    test(
      'standard has the standard library components and draws its Stack, Card and Modal and every component with a view',
      () {
        final standard = OpenUILibrary.standard;

        expect(standard.types, containsAll(['Stack', 'Card', 'Modal']));
        expect(
          standard.types.where((type) => standard[type] != null),
          unorderedEquals(['Stack', 'Card', 'Modal', ..._drawn]),
        );
      },
    );

    testWidgets("chat's Card draws the answer in a card", (tester) async {
      await pumpReply(tester, 'root = Card([CardHeader("Title"), TextContent("Body")])');

      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Body', findRichText: true), findsOneWidget);
    });

    testWidgets("standard's Stack and Card draw their components", (tester) async {
      await pumpReply(tester, 'root = Stack([Card([CardHeader("Title")])])', library: OpenUILibrary.standard);

      expect(find.text('Title'), findsOneWidget);
    });

    test('a type with no builder gives null', () {
      expect(OpenUILibrary.chat['Series'], isNull);
      expect(OpenUILibrary.chat['Nope'], isNull);
    });
  });

  group('replacing', () {
    test('puts the builder in place of the built-in one', () {
      final library = OpenUILibrary.chat.replacing('Card', _brand);

      expect(library['Card'], _brand);
      expect(library['CardHeader'], OpenUILibrary.chat['CardHeader']);
    });

    test('takes a type this package does not draw', () {
      final library = OpenUILibrary.chat.replacing('Series', _brand);

      expect(library['Series'], _brand);
    });

    test('takes a component name constant', () {
      expect(OpenUILibrary.chat.replacing(OpenUIComponentName.card, _brand)['Card'], _brand);
    });

    test('asserts on a type the library does not have', () {
      expect(() => OpenUILibrary.chat.replacing('Nope', _brand), throwsAssertionError);
    });

    test('keeps the types the model is taught', () {
      final library = OpenUILibrary.chat.replacing('Card', _brand);

      expect(library.types, OpenUILibrary.chat.types);
      expect(_instructions(library), _instructions(OpenUILibrary.chat));
    });

    testWidgets('the replacement draws, and can draw the built-in component', (tester) async {
      final library = OpenUILibrary.chat.replacing('CardHeader', (context, scope) {
        return Column(children: [const Text('brand'), scope.buildDefault()]);
      });
      await pumpReply(tester, 'root = Card([CardHeader("Title")])', library: library);

      expect(find.text('brand'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
    });

    testWidgets('the replacement of the root can draw the built-in root', (tester) async {
      final library = OpenUILibrary.chat.replacing('Card', (context, scope) => scope.buildDefault());
      await pumpReply(tester, 'root = Card([CardHeader("Title")])', library: library);

      expect(find.text('Title'), findsOneWidget);
    });
  });

  group('removing', () {
    test('takes the components out of the library and their builders', () {
      final library = OpenUILibrary.chat.removing(['CardHeader', 'Table']);

      expect(library.types, isNot(contains('CardHeader')));
      expect(library.types, isNot(contains('Table')));
      expect(library['CardHeader'], isNull);
      expect(library['TextContent'], OpenUILibrary.chat['TextContent']);
      expect(_instructions(OpenUILibrary.chat), contains('CardHeader('));
      expect(_instructions(library), isNot(contains('CardHeader(')));
    });

    testWidgets('a removed component shows nothing', (tester) async {
      await pumpReply(
        tester,
        'root = Card([CardHeader("Title"), TextContent("Body")])',
        library: OpenUILibrary.chat.removing(['CardHeader']),
      );

      expect(find.text('Title'), findsNothing);
      expect(find.text('Body', findRichText: true), findsOneWidget);
    });

    test('keeps the root', () {
      final library = OpenUILibrary.chat.removing(['Card']);

      expect(library.types, contains('Card'));
      expect(library['Card'], OpenUILibrary.chat['Card']);
    });

    test("keeps a type that is the only one a remaining component's prop takes", () {
      final library = OpenUILibrary.chat.removing(['ListItem']);

      expect(library.types, OpenUILibrary.chat.types);
      expect(library.types, contains('ListItem'));
    });

    test('adds up over calls', () {
      final library = OpenUILibrary.chat.removing(['CardHeader']).removing(['Table']);

      expect(library, OpenUILibrary.chat.removing(['CardHeader', 'Table']));
    });

    test('remembers a type kept for another component, and removes it with that one', () {
      final library = OpenUILibrary.standard.removing(['ListItem']).removing(['ListBlock']);

      expect(OpenUILibrary.standard.removing(['ListItem']).types, contains('ListItem'));
      expect(library.types, isNot(contains('ListItem')));
      expect(library, OpenUILibrary.standard.removing(['ListItem', 'ListBlock']));
    });

    test('asserts on a type the library does not have', () {
      expect(() => OpenUILibrary.chat.removing(['Nope']), throwsAssertionError);
    });
  });

  group('equality', () {
    test('libraries made the same way are equal and share a hash code', () {
      final a = OpenUILibrary.chat.replacing('Card', _brand).removing(['Table']);
      final b = OpenUILibrary.chat.replacing('Card', _brand).removing(['Table']);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('a different base, removal or builder makes libraries unequal', () {
      expect(OpenUILibrary.chat, isNot(OpenUILibrary.standard));
      expect(OpenUILibrary.chat.removing(['Table']), isNot(OpenUILibrary.chat));
      expect(OpenUILibrary.chat.replacing('Card', _brand), isNot(OpenUILibrary.chat.replacing('Card', _other)));
    });
  });

  group('component names', () {
    test('there is one for each component of the chat and standard libraries', () {
      final names = {...OpenUILibrary.chat.types, ...OpenUILibrary.standard.types};

      final source = File('lib/src/library/openui_component_name.dart').readAsStringSync();
      final constants = [
        for (final match in RegExp(r"static const (\w+) = OpenUIComponentName\._\('(\w+)'\);").allMatches(source))
          (match.group(1)!, match.group(2)!),
      ];

      expect(constants, hasLength(86));
      expect(constants.map((constant) => constant.$2).toSet(), names);
      for (final (constant, name) in constants) {
        expect(constant, name.replaceRange(0, 1, name[0].toLowerCase()));
      }
      expect(<String>[OpenUIComponentName.card, OpenUIComponentName.textContent], ['Card', 'TextContent']);
    });
  });
}
