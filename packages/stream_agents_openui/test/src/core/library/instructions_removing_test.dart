import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import 'app_component_lines.dart';
import 'instructions_test_support.dart';

// The instructions of the chat library without the components [types].
String _without(List<String> types) => instructionsOf(library: OpenUILibrary.chat.removing(types));

// The components the chat library loses when [types] are removed.
Set<String> _lost(List<String> types) {
  return {...OpenUILibrary.chat.types}.difference({...OpenUILibrary.chat.removing(types).types});
}

void main() {
  test('removing nothing changes nothing', () {
    expect(_without([]), instructionsOf());
  });

  test('the components left keep their order', () {
    final types = [...OpenUILibrary.chat.types]..remove('CodeBlock');

    expect(OpenUILibrary.chat.removing(['CodeBlock']).types, types);
    expect(taughtComponents(_without(['CodeBlock'])), taughtComponents(instructionsOf())..remove('CodeBlock'));
  });

  group('a removed component leaves', () {
    for (final (where, removed, component, before, after) in [
      (
        'a list of several',
        ['CodeBlock'],
        'Card',
        ' | TextCallout | CodeBlock | Image | ',
        ' | TextCallout | Image | ',
      ),
      (
        'a list of lists',
        ['CodeBlock'],
        'Carousel',
        ' | TextCallout | CodeBlock | Image | ',
        ' | TextCallout | Image | ',
      ),
      (
        'an optional prop, which stays optional',
        ['Image'],
        'OptionCard',
        'topContent?: Icon | Image, ',
        'topContent?: Icon, ',
      ),
      (
        'a field of an object',
        ['MetricIndicatorWithStrikethrough'],
        'CompositeCardItem',
        'price?: BoldText | MetricIndicatorWithStrikethrough, ',
        'price?: BoldText, ',
      ),
      (
        'a prop that also takes a string',
        ['Tag', 'VisualCardItem', 'VisualCardBlock'],
        'ContextCardItem',
        'title: string | Tag, ',
        'title: string, ',
      ),
    ]) {
      test(where, () {
        expect(_lost(removed), removed.toSet());
        expect(componentLine(instructionsOf(), component), contains(before));
        expect(componentLine(_without(removed), component), contains(after));
      });
    }
  });

  group('a removed component stays when', () {
    for (final (reason, removed, lost) in <(String, List<String>, Set<String>)>[
      ('a list takes only it', ['ListItem', 'CodeBlock'], {'CodeBlock'}),
      (
        'a field of an object takes only it',
        ['Button', 'Buttons', 'Form', 'CodeBlock'],
        {'Buttons', 'Form', 'CodeBlock'},
      ),
      ('a component that stays for another needs it', ['VisualCardItem', 'BoldText', 'CodeBlock'], {'CodeBlock'}),
      ('a prop takes only it and others removed', ['IconText', 'ImageText', 'CodeBlock'], {'CodeBlock'}),
    ]) {
      test(reason, () => expect(_lost(removed), lost));
    }

    test('needed, with its notes, rules and examples', () {
      expect(_without(['ListItem']), instructionsOf());
    });

    test('a prop takes only it and others removed, and the prop still takes them all', () {
      expect(
        componentLine(_without(['IconText', 'ImageText']), 'SnippetCardItem'),
        contains('lhs: IconText | ImageText, '),
      );
    });
  });

  test('a component goes with the only one that needs it', () {
    expect(_lost(['FollowUpBlock', 'FollowUpItem']), {'FollowUpBlock', 'FollowUpItem'});
  });

  group('groups', () {
    test('left with no component go, with their notes', () {
      final instructions = _without(['Table', 'Col', 'EditableTable']);

      expect(groupTitles(instructions), groupTitles(instructionsOf())..remove('Tables'));
      expect(instructions, isNot(contains('- data is an array of { id, values } rows')));
    });

    test('keep the components left, and the notes that name no removed one', () {
      final all = groupOf(instructionsOf(), 'Lists & Follow-ups');

      expect(all, hasLength(9));
      expect(groupOf(_without(['FollowUpBlock', 'FollowUpItem']), 'Lists & Follow-ups'), [
        all[0],
        all[1],
        '- Use ListBlock with ListItem references for numbered lists.',
        '- A ListItem is clickable ONLY when given an action (5th argument); without one it is plain text.',
        startsWith('- Example: list = ListBlock([item1, item2])  item1 = ListItem("Option A", '),
      ]);
    });
  });

  group('without Text', () {
    final before = instructionsOf();
    final after = _without(['Text']);

    test('the examples that call it go, and those that only call TextContent stay', () {
      expect(_lost(['Text']), {'Text'});
      final examples = sectionOf(before, 'Examples').trim().split(RegExp(r'\n\n(?=Example \d)'));

      expect(examples, hasLength(5));
      final kept = [
        for (final example in examples)
          if (!example.contains(RegExp(r'\bText\('))) example,
      ];
      expect(
        kept.map((example) => example.substring(0, 9)),
        allOf(contains('Example 5'), isNot(contains('Example 4'))),
      );
      expect(sectionOf(after, 'Examples').trim(), kept.join('\n\n'));
    });

    test('the rule that names it goes, and those that only name TextContent stay', () {
      final rules = sectionOf(before, 'Final Verification').split('\n');
      final named = rules.singleWhere((rule) => rule.startsWith('- Text, BoldText, IconText, '));

      expect(sectionOf(after, 'Final Verification').split('\n'), rules..remove(named));
      expect(after, contains('cite them inline in TextContent as [1], [2]'));
    });
  });

  test('removing the table components leaves no mention of them', () {
    final mention = RegExp(r'\b(Table|Col|EditableTable)\b');

    expect(instructionsOf(), contains(mention));
    expect(_without(['Table', 'Col', 'EditableTable']), isNot(contains(mention)));
  });
}
