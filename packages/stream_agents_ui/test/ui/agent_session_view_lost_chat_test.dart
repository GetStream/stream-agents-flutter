import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/session_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a chat lost with messages on screen shows a banner with Retry only', (tester) async {
    await _showLostChat(tester, page: const ['Where is my order?']);

    expect(find.text('Where is my order?'), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Dismiss'), findsNothing);
  });

  testWidgets('Retry on a lost chat takes the banner away', (tester) async {
    final (:controller, router: _) = await _showLostChat(
      tester,
      page: const ['Where is my order?'],
    );

    await tester.runAsync(controller.retry);
    await tester.pump();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Where is my order?'), findsOneWidget);
  });

  testWidgets('a chat lost before anything was asked keeps the composer', (tester) async {
    await _showLostChat(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('Retry on a chat lost before anything was asked takes the banner away', (
    tester,
  ) async {
    final (:controller, :router) = await _showLostChat(tester);
    router.queryGate = Completer<void>();

    await tester.runAsync(() async => unawaited(controller.retry()));
    await tester.pump();

    expect(find.text('Retry'), findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
    router.queryGate!.complete();
    await pumpUntilReady(tester, controller);
  });
}

// An open conversation on screen, whose chat Stream then refused for good.
Future<({AgentSessionController controller, FakeTestRouter router})> _showLostChat(
  WidgetTester tester, {
  List<String> page = const [],
}) async {
  final (:router, :agents) = await startRouterFor(tester);
  router.page = page;
  final chat = await keepConversationFor(
    tester,
    router,
    agents,
    answersNext: const [ChatAnswer.refuse(code: 43, status: 401)],
  );
  final controller = await openController(tester, agents);
  await show(tester, AgentSessionView(controller: controller));
  chat.server.drop();
  await pumpUntil(
    tester,
    () => controller.connection.value is SessionConnectionFailed,
    timeout: const Duration(seconds: 15),
  );
  await tester.pump();
  return (controller: controller, router: router);
}
