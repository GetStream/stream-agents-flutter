import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('Retry called while one runs opens the session once', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();
    await stopSocketOf(controller, router);

    await Future.wait([controller.retry(), controller.retry()]);

    expect(router.createdBodies, hasLength(2));
  });

  test('Retry called while one runs ends only once the first has', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();
    await stopSocketOf(controller, router);
    final gate = router.socketGate = Completer<void>();
    final ended = <String>[];

    final first = controller.retry().then((_) => ended.add('first'));
    final second = controller.retry().then((_) => ended.add('second'));
    await waitUntil(() => router.createdBodies.length == 2);
    final endedMeanwhile = [...ended];
    gate.complete();
    await Future.wait([first, second]);

    expect(endedMeanwhile, isEmpty);
    expect(ended, ['first', 'second']);
  });
}
