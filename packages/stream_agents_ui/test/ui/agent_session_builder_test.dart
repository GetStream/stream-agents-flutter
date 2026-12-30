// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  testWidgets('it builds again as the conversation changes, with its child', (tester) async {
    final controller = previewOf();
    await show(tester, _counting(controller));

    await controller.createResponse('Where is my order?');
    await tester.pump();

    expect(find.text('Messages: 1'), findsOneWidget);
    expect(find.text('Child'), findsOneWidget);
  });

  testWidgets('given another controller, it builds from that one', (tester) async {
    await show(tester, _counting(previewOf(messages: [asking('m1')])));

    await show(tester, _counting(previewOf()));

    expect(find.text('Messages: 0'), findsOneWidget);
  });

  testWidgets('given another controller, it no longer builds as the first changes', (tester) async {
    var builds = 0;
    final first = previewOf();
    Widget built(AgentSessionController controller) => AgentSessionBuilder(
      controller: controller,
      builder: (_, _, _) {
        builds += 1;
        return const SizedBox.shrink();
      },
    );
    await show(tester, built(first));
    await show(tester, built(previewOf()));
    final before = builds;

    await first.createResponse('Where is my order?');
    await tester.pump();

    expect(builds, before);
  });

  test('snapshots of a controller that did not change are equal', () {
    final controller = previewOf(messages: [asking('m1')]);

    final first = AgentSessionSnapshot.fromController(controller);
    final second = AgentSessionSnapshot.fromController(controller);

    expect(first, second);
    expect(first.hashCode, second.hashCode);
  });
}

Widget _counting(AgentSessionController controller) => AgentSessionBuilder(
  controller: controller,
  builder: (_, snapshot, child) =>
      Column(children: [Text('Messages: ${snapshot.messages.length}'), ?child]),
  child: const Text('Child'),
);
