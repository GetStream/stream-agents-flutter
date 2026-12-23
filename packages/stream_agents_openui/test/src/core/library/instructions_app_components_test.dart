import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';
import 'app_component_lines.dart';
import 'instructions_test_support.dart';

// Where the agent's model is told an app's components go.
void main() {
  test('an app component changes only what content the standard library takes, and is listed last', () {
    final instructions = instructionsOf(
      library: OpenUILibrary.standard,
      components: [DefinedComponent.named('place_card', description: 'A place.')],
    );

    expect(groupTitles(instructions).last, 'App components');
    expect(groupOf(instructions, 'App components'), ['PlaceCard() — A place.']);
    expect(
      instructions.replaceFirst('\n### App components\nPlaceCard() — A place.\n', '').replaceAll(' | PlaceCard', ''),
      instructionsOf(library: OpenUILibrary.standard),
    );
  });

  for (final (component, prop) in [
    ('Card', ' | Carousel | PlaceCard | TripMap)[], sources?: '),
    ('TabItem', ' | Accordion | PlaceCard | TripMap)[]) — '),
    ('Carousel', ' | FollowUpBlock | PlaceCard | TripMap)[][], variant?: '),
  ]) {
    test('app components go where text goes in a $component', () {
      final instructions = instructionsOf(
        components: [DefinedComponent.named('place_card'), DefinedComponent.named('trip_map')],
      );

      expect(componentLine(instructions, component), contains(prop));
    });
  }

  for (final component in ['CompositeCardItem', 'FormControl', 'Table']) {
    test('app components do not go in a $component, which takes no TextContent', () {
      final instructions = instructionsOf(components: [DefinedComponent.named('place_card')]);

      expect(componentLine(instructions, component), componentLine(instructionsOf(), component));
    });
  }

  test('content takes only the app components that are not left out', () {
    final instructions = instructionsOf(
      components: [
        for (final name in ['open_url', 'trip_map', 'trip-map']) DefinedComponent.named(name),
      ],
    );

    expect(groupOf(instructions, 'App components'), ['TripMap()']);
    expect(componentLine(instructions, 'Card'), contains(' | Carousel | TripMap)[], '));
  });

  test("an app component doesn't change the renderer's library", () {
    final library = OpenUILibrary.chat.removing(['CodeBlock']);
    final before = instructionsOf(library: library);

    instructionsOf(library: library, components: [DefinedComponent.named('place_card')]);

    expect(library.types, isNot(contains('PlaceCard')));
    expect(instructionsOf(library: library), before);
  });

  for (final name in ['action_expression', 'open_url', 'to_assistant']) {
    testWidgets('an app component named $name leaves the actions working', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = Card([Buttons([Button("Open", @OpenUrl("https://getstream.io")), Button("Ask", @ToAssistant("Hi"))])])',
        components: [DefinedComponent.named(name)],
      );
      expect('${tester.takeException()}', contains("'$name' can't be placed"));

      await tester.tap(find.text('Open'));
      await tester.tap(find.text('Ask'));
      await tester.pump();

      expect(reply.errors, isEmpty);
      expect(reply.links, [Uri.parse('https://getstream.io')]);
      expect(reply.actions, hasLength(1));
    });
  }

  testWidgets('a program can place an app component in a slide of a carousel', (tester) async {
    final component = ProbeComponent('place_card', const {
      'title': {'type': 'string'},
    });
    final reply = await pumpReply(
      tester,
      'root = Card([Carousel([[TextContent("Hi"), PlaceCard("Ohrid")]])])',
      components: [component],
    );

    expect(reply.errors, isEmpty);
    expect(component.received, [
      {'title': 'Ohrid'},
    ]);
  });
}
