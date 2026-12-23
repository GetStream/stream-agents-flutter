import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'app_component_lines.dart';
import 'instructions_test_support.dart';

const _tool = AIUIToolDefinition(name: 'list_trips');

final _plain = instructionsOf();
final _withTools = instructionsOf(tools: const [_tool]);

// The chat library with only text in its cards: no component takes an action
// or a `$variable`, and no example is left.
final _textOnly = OpenUILibrary.chat.removing(
  OpenUILibrary.chat.types.where((type) => type != 'Card' && type != 'TextContent'),
);

void main() {
  group('sections', () {
    test('without tools teach no functions, queries, filters or tools', () {
      expect(sectionTitles(_plain), [
        'Syntax Rules',
        'Component Signatures',
        'Action — Button Behavior',
        'Hoisting & Streaming (CRITICAL)',
        'Examples',
        'Important Rules',
        'Final Verification',
      ]);
    });

    test('with tools teach how to use them', () {
      expect(sectionTitles(_withTools), [
        'Syntax Rules',
        'Component Signatures',
        'Built-in Functions',
        'Query — Live Data Fetching',
        'Mutation — Write Operations',
        'Action — Button Behavior',
        'Interactive Filters',
        'Forms',
        'Data Workflow',
        'Available Tools',
        'Hoisting & Streaming (CRITICAL)',
        'Examples',
        'Important Rules',
        'Final Verification',
      ]);
    });

    test('leave out actions and examples when no component takes an action and no example is left', () {
      expect(sectionTitles(instructionsOf(library: _textOnly)), [
        'Syntax Rules',
        'Component Signatures',
        'Hoisting & Streaming (CRITICAL)',
        'Important Rules',
        'Final Verification',
      ]);
    });

    test('leave out actions when no component takes one, also with tools', () {
      final titles = sectionTitles(instructionsOf(library: _textOnly, tools: const [_tool]));

      expect(titles, isNot(contains('Action — Button Behavior')));
      expect(titles, contains('Mutation — Write Operations'));
    });

    test('come after the preamble', () {
      expect(
        _plain,
        startsWith(
          'You are an AI assistant that responds using openui-lang, a declarative UI language. Your ENTIRE response '
          'must be valid openui-lang code — no markdown, no explanations, just openui-lang.\n\n## Syntax Rules\n',
        ),
      );
    });

    test('are the same each time', () {
      expect(instructionsOf(tools: const [_tool]), _withTools);
    });
  });

  for (final (library, root) in [(OpenUILibrary.chat, 'Card'), (OpenUILibrary.standard, 'Stack')]) {
    test('the root of a program is $root wherever it is named', () {
      final instructions = instructionsOf(library: library);

      expect(sectionOf(instructions, 'Syntax Rules'), contains('every program must define `root = $root(...)`\n'));
      final streaming = sectionOf(instructions, 'Hoisting & Streaming (CRITICAL)');
      expect(streaming, contains('\n1. `root = $root(...)` — UI shell appears immediately\n'));
      expect(streaming, contains('Always write the root = $root(...) statement first'));
      expect(sectionOf(instructions, 'Final Verification'), contains('\n1. root = $root(...) is the FIRST line'));
    });
  }

  group('syntax rules', () {
    test('without tools end with optional arguments', () {
      expect(
        sectionOf(_plain, 'Syntax Rules'),
        endsWith(
          '\n7. Optional arguments can be omitted from the end\n'
          '- Strings use double quotes with backslash escaping\n',
        ),
      );
    });

    test('with tools go on with variables and expressions', () {
      expect(
        sectionOf(_withTools, 'Syntax Rules'),
        endsWith(r'''

7. Optional arguments can be omitted from the end
8. Declare mutable state with `$varName = defaultValue`. Components marked with `$binding` can read/write these. Undeclared $variables are auto-created with null default.
9. String concatenation: `"text" + $var + "more"`
10. Dot member access: `query.field` reads a field; on arrays it extracts that field from every element
11. Index access: `arr[0]`, `data[index]`
12. Arithmetic operators: +, -, *, /, % (work on numbers; + is string concat when either side is a string)
13. Comparison: ==, !=, >, <, >=, <=
14. Logical: &&, ||, ! (prefix)
15. Ternary: `condition ? valueIfTrue : valueIfFalse`
16. Parentheses for grouping: `(a + b) * c`
- Strings use double quotes with backslash escaping
'''),
      );
    });
  });

  group('components', () {
    test('in no group come last, under Other', () {
      expect(groupTitles(_plain), [
        'Content',
        'Tables',
        'Charts (2D)',
        'Charts (1D)',
        'Charts (Scatter)',
        'Forms',
        'Buttons',
        'Lists & Follow-ups',
        'Sections',
        'Layout',
        'Data Display',
        'Cards',
        'Other',
      ]);
      expect(groupOf(_plain, 'Other'), [startsWith('Card(children: ')]);
    });

    test('have no Other when each is in a group', () {
      expect(groupTitles(instructionsOf(library: OpenUILibrary.standard)), [
        'Layout',
        'Content',
        'Tables',
        'Charts (2D)',
        'Charts (1D)',
        'Charts (Scatter)',
        'Forms',
        'Buttons',
        'Data Display',
        'Cards',
      ]);
    });

    test('of a group come in its order, each with what it is for, and then the notes of the group', () {
      expect(groupOf(_plain, 'Sections'), [
        startsWith('SectionBlock(sections: SectionItem[], isFoldable?: boolean) — '),
        startsWith('SectionItem(value: string, trigger: string, content: (TextContent | '),
        '- SectionBlock renders collapsible accordion sections that auto-open as they stream.',
        '- Each section needs a unique `value` id, a `trigger` label, and a `content` array.',
        '- Example: sections = SectionBlock([s1, s2])  s1 = SectionItem("intro", "Introduction", [content1])',
        '- Set isFoldable=false to render sections as flat headers instead of accordion.',
      ]);
    });

    const bindingNote = r'Props marked `$binding<type>` accept a `$variable` reference for two-way binding.';

    test(r'that take a $variable are explained', () {
      expect(_plain, contains('\n$bindingNote\n'));
    });

    test(r'of a library where none takes a $variable are explained only with tools', () {
      expect(instructionsOf(library: _textOnly), isNot(contains('two-way binding')));
      expect(instructionsOf(library: _textOnly, tools: const [_tool]), contains('\n$bindingNote\n'));
    });

    test('that take an action are explained with the steps there are', () {
      const note =
          'Props typed `ActionExpression` accept one @step, or Action([@steps...]) for several. See the Action '
          'section for available steps';

      expect(_plain, contains('\n$note (@ToAssistant, @OpenUrl).\n'));
      expect(_withTools, contains('\n$note (@Run, @ToAssistant, @OpenUrl, @Set, @Reset).\n'));
      expect(instructionsOf(library: _textOnly), isNot(contains('ActionExpression')));
    });
  });

  group('actions', () {
    const toAssistant =
        '- @ToAssistant(message: string, context?: any) — Send a message to the assistant (for conversational '
        'buttons like "Tell me more", "Explain this"). The optional context is any value (object, array, string, '
        'number) passed to the assistant as hidden data, e.g. @ToAssistant("Show details", {orderId: 42})\n';
    const openUrl = '- @OpenUrl(url: string) — Navigate to a URL\n';

    test('without tools send messages and open links', () {
      final section = sectionOf(_plain, 'Action — Button Behavior');

      expect(section, contains('Available steps:\n$toAssistant$openUrl\nExample — simple nav:\n'));
      expect(section, isNot(contains('@Run(')));
    });

    test('with tools also run queries and mutations and set variables', () {
      final section = sectionOf(_withTools, 'Action — Button Behavior');

      expect(
        section,
        contains(
          'Available steps:\n'
          '- @Run(ref: Query | Mutation) — Execute a Mutation or re-fetch a Query (ref must be a declared '
          'Query/Mutation)\n'
          '$toAssistant$openUrl'
          r'- @Set(variable: $variable, value: any) — Set a $variable to a specific value'
          '\n'
          r'- @Reset(variable: $variable) — Reset $variables to their declared defaults; pass several to reset each '
          r'(e.g. @Reset($title, $priority) restores $title="" and $priority="medium")'
          '\n'
          '\nExample — mutation + refresh + reset (PREFERRED pattern):\n',
        ),
      );
      expect(section, contains('\nExample — simple nav:\n'));
      expect(
        section,
        endsWith(
          '\n- If a @Run(mutation) step fails, remaining steps are skipped (halt on failure)\n'
          '- @Run(queryRef) re-fetches the query (fire-and-forget, cannot fail)\n',
        ),
      );
    });
  });

  test('with tools every built-in function is listed, to use on Query results', () {
    const value = 'value: any) → any[]';
    final section = sectionOf(_withTools, 'Built-in Functions');

    expect(section, contains('(@Count, @Sum, @Avg, @Min, @Max, @Round) on Query results. '));
    expect(section, contains('\n@Count(array: any[]) → number — Returns array length\n'));
    expect(
      [
        for (final line in section.split('\n'))
          if (line.startsWith('@')) line.split(' — ').first,
      ],
      [
        '@Count(array: any[]) → number',
        '@First(array: any[]) → any',
        '@Last(array: any[]) → any',
        '@Sum(numbers: number[]) → number',
        '@Avg(numbers: number[]) → number',
        '@Min(numbers: number[]) → number',
        '@Max(numbers: number[]) → number',
        '@Sort(array: any[], field: string, direction?: "asc" | "desc") → any[]',
        '@Filter(array: any[], field: string, operator: "==" | "!=" | ">" | "<" | ">=" | "<=" | "contains", $value',
        '@Round(number: number, decimals?: number) → number',
        '@Abs(number: number) → number',
        '@Floor(number: number) → number',
        '@Ceil(number: number) → number',
        '@Each(array: any[], varName: string, template: any)',
      ],
    );
  });

  group('the order to write statements in', () {
    test('without tools is the root, the components and the data', () {
      expect(
        sectionOf(_plain, 'Hoisting & Streaming (CRITICAL)'),
        contains(
          '\n1. `root = Card(...)` — UI shell appears immediately\n'
          '2. Component definitions — fill in as they stream\n'
          '3. Data values — leaf content last\n\n',
        ),
      );
    });

    test('with tools has the variables and queries before the components', () {
      expect(
        sectionOf(_withTools, 'Hoisting & Streaming (CRITICAL)'),
        contains(
          '\n1. `root = Card(...)` — UI shell appears immediately\n'
          '2. \$variable declarations — state ready for bindings\n'
          '3. Query statements — defaults resolve immediately so components render with data\n'
          '4. Component definitions — fill in with data already available\n'
          '5. Data values — leaf content last\n\n',
        ),
      );
    });
  });

  test("the library's examples are written as they are, in order, one blank line apart", () {
    final examples = sectionOf(_plain, 'Examples');

    expect(examples, startsWith('\nExample 1 — Informational response'));
    expect(
      [for (final match in RegExp(r'\n\nExample (\d) — ').allMatches('\n$examples')) match[1]],
      ['1', '2', '3', '4', '5'],
    );
    expect(
      examples,
      endsWith(
        '\n\nExample 5 — Table with follow-ups:\n'
        '\n'
        'root = Card([title, tbl, followUps])\n'
        'title = TextContent("Top Languages", "large-heavy")\n'
        'tbl = Table([Col("Language", langs), Col("Users (M)", users), Col("Year", years)])\n'
        'langs = ["Python", "JavaScript", "Java"]\n'
        'users = [15.7, 14.2, 12.1]\n'
        'years = [1991, 1995, 1995]\n'
        'followUps = FollowUpBlock([fu1, fu2])\n'
        'fu1 = FollowUpItem("Tell me more about Python")\n'
        'fu2 = FollowUpItem("Show me a JavaScript comparison")\n',
      ),
    );
  });

  group('the closing checks', () {
    const checks =
        '\n1. root = Card(...) is the FIRST line (for optimal streaming).\n'
        '2. Every referenced name is defined. Every defined name (other than root) is reachable from root.\n';
    const firstRules =
        '\n- When asked about data, generate realistic/plausible data\n- Every response is a single Card';

    test("without tools are two, followed by the library's rules", () {
      expect(sectionOf(_plain, 'Final Verification'), contains('$checks$firstRules'));
    });

    test("with tools also cover queries, bindings and filters, followed by the library's rules", () {
      expect(
        sectionOf(_withTools, 'Final Verification'),
        contains(
          '$checks'
          '3. Every Query result is referenced by at least one component.\n'
          '4. Every \$binding appears in at least one component or expression.\n'
          '5. Every visible filter \$binding appears in at least one Query args object.\n'
          '$firstRules',
        ),
      );
    });

    test("end the instructions with the library's last rule", () {
      expect(
        _plain,
        endsWith(
          '\n- Pass sources on Card ONLY when the answer relies on real references you actually have, and cite '
          'them inline in TextContent as [1], [2] (1-based index into sources).',
        ),
      );
    });
  });
}
