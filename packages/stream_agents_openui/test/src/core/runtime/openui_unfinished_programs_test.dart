import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

void main() {
  // Each library draws its root as nothing, as only reading and evaluating
  // the programs is tested here.
  OpenUILibrary undrawn(OpenUILibrary library, String root) =>
      library.replacing(root, (context, scope) => const SizedBox());

  // The example programs that [library]'s instructions give the agent.
  List<String> examples(OpenUILibrary library) {
    final instructions = OpenUIRenderer(library: library).capabilities(const [], const [])['instructions']! as String;
    final section = instructions.split('\n## Examples\n').last.split('\n## ').first;
    return [
      for (final example in section.split(RegExp(r'^Example \d+.*$', multiLine: true)).skip(1)) example.trim(),
    ];
  }

  for (final (name, library, count) in [
    ('chat', undrawn(OpenUILibrary.chat, 'Card'), 5),
    ('standard', undrawn(OpenUILibrary.standard, 'Stack'), 6),
  ]) {
    final programs = examples(library);

    test('the $name library has $count example programs', () {
      expect(programs, hasLength(count));
      expect(programs, everyElement(startsWith('root = ')));
    });

    for (final (index, program) in programs.indexed) {
      testWidgets('example ${index + 1} of the $name library reads without a failure wherever it is cut', (
        tester,
      ) async {
        for (var step = 0; step <= 20; step += 1) {
          final cut = program.substring(0, program.length * step ~/ 20);
          await pumpReply(tester, cut, library: library, isStreaming: step.isEven);

          expect(tester.takeException(), isNull, reason: cut);
        }
      });
    }
  }
}
