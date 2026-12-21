import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart' show SocketClosedException;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamColorScheme;

void main() {
  Widget composerOfHeight(ValueNotifier<double> height) => ValueListenableBuilder<double>(
    valueListenable: height,
    builder: (_, value, _) => SizedBox(height: value),
  );

  testWidgets('the child keeps clear of the composer as it grows, in the same frame', (
    tester,
  ) async {
    final height = ValueNotifier<double>(80);
    addTearDown(height.dispose);
    late double inset;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: composerOfHeight(height),
            child: Builder(
              builder: (context) {
                inset = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    expect(inset, 80);

    height.value = 200;
    await tester.pump();
    expect(inset, 200);
  });

  testWidgets('a tap above the field reaches the conversation, and one below it does not', (
    tester,
  ) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    var conversationTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: MessageComposer(session: session),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => conversationTaps++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );

    final composer = tester.getRect(find.byType(MessageComposer));
    await tester.tapAt(Offset(composer.left + 4, composer.top + 4));
    expect(conversationTaps, 1);

    await tester.tapAt(Offset(composer.left + 4, composer.bottom - 4));
    expect(conversationTaps, 1);
  });

  testWidgets('MessageList keeps its last message above the composer as it grows and the keyboard '
      'comes up', (tester) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 6; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(
            id: 'a$i',
            role: MessageRole.assistant,
            // The last is taller than the screen, so it ends where the conversation does.
            text: i == 5
                ? 'The last reply runs on. ' * 120
                : 'A reply long enough to fill some lines. ' * 6,
          ),
        ],
      ],
    );
    addTearDown(session.dispose);
    final height = ValueNotifier<double>(120);
    addTearDown(height.dispose);
    final keyboard = ValueNotifier<double>(0);
    addTearDown(keyboard.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: keyboard,
            builder: (_, inset, child) => Padding(
              padding: EdgeInsets.only(bottom: inset),
              child: child,
            ),
            child: FloatingComposer(
              composer: composerOfHeight(height),
              child: MessageList(controller: session),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final screenBottom = tester.getRect(find.byType(FloatingComposer)).bottom;
    double lastBottom() => tester.getRect(find.textContaining('The last reply')).bottom;
    // What lies between the last line and the composer, the list's own padding among it, stays the
    // same: the composer's height is kept clear once, not twice.
    final gap = screenBottom - 120 - lastBottom();
    expect(gap, greaterThanOrEqualTo(0));

    height.value = 300;
    await tester.pumpAndSettle();
    expect(screenBottom - 300 - lastBottom(), closeTo(gap, 1));

    // The keyboard comes up over a few frames, as the body above it shrinks.
    for (var inset = 30.0; inset <= 240; inset += 30) {
      keyboard.value = inset;
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(screenBottom - 240 - 300 - lastBottom(), closeTo(gap, 1));
  });

  testWidgets('MessageList, scrolled up, stays where it is as the composer grows', (tester) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 8; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(id: 'a$i', role: MessageRole.assistant, text: 'Reply $i. ' * 40),
        ],
      ],
    );
    addTearDown(session.dispose);
    final height = ValueNotifier<double>(120);
    addTearDown(height.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: composerOfHeight(height),
            child: MessageList(controller: session),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(MessageList), const Offset(0, 400));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final scrolledTo = position.pixels;
    expect(scrolledTo, lessThan(position.maxScrollExtent));

    height.value = 300;
    await tester.pumpAndSettle();
    expect(position.pixels, scrolledTo);
  });

  testWidgets('MessageList at its end scrolls a new question to the top even as the composer '
      'shrinks in the same frame', (tester) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 8; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(id: 'a$i', role: MessageRole.assistant, text: 'Reply $i. ' * 40),
        ],
      ],
      onSend: (_) => Completer<String>().future,
    );
    addTearDown(session.dispose);
    final height = ValueNotifier<double>(200);
    addTearDown(height.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: composerOfHeight(height),
            child: MessageList(controller: session),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    height.value = 80;
    unawaited(session.createResponse('A new question'));
    // The reply never comes, so its typing indicator never settles: frames are pumped instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Scrolling, rather than snapped to the end by the composer shrinking under it.
    expect(position.pixels, lessThan(position.maxScrollExtent));

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final listTop = tester.getRect(find.byType(MessageList)).top;
    expect(tester.getRect(find.text('A new question')).top - listTop, lessThan(100));
  });

  testWidgets('MessageList outside a FloatingComposer adds the bottom padding once', (
    tester,
  ) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 6; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(
            id: 'a$i',
            role: MessageRole.assistant,
            text: i == 5 ? 'The last reply runs on. ' * 120 : 'Reply $i. ' * 30,
          ),
        ],
      ],
    );
    addTearDown(session.dispose);

    Future<double> gapWithInset(double inset) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(bottom: inset)),
            child: Scaffold(body: MessageList(controller: session)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(MessageList)).bottom -
          tester.getRect(find.textContaining('The last reply')).bottom;
    }

    final withoutInset = await gapWithInset(0);
    expect(await gapWithInset(34), closeTo(withoutInset + 34, 1));
  });

  testWidgets('a MessageComposer outside a FloatingComposer paints no fade and takes no taps '
      'below its field', (tester) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    var conversationTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => conversationTaps++,
                child: const SizedBox.expand(),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: MessageComposer(session: session),
              ),
            ],
          ),
        ),
      ),
    );

    expect(_fadeColor(tester), isNull);
    final composer = tester.getRect(find.byType(MessageComposer));
    await tester.tapAt(Offset(composer.left + 4, composer.bottom - 4));
    expect(conversationTaps, 1);
  });

  testWidgets('the fade takes the page color: ComposerFadeColor, else backgroundApp', (
    tester,
  ) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    Widget screen() => FloatingComposer(
      composer: MessageComposer(session: session),
      child: const SizedBox.expand(),
    );

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: screen())));
    expect(_fadeColor(tester), StreamColorScheme.light().backgroundApp);

    const tint = Color(0xFF123456);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ComposerFadeColor(color: tint, child: screen()),
        ),
      ),
    );
    expect(_fadeColor(tester), tint);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AgentSessionView(controller: session, backgroundColor: tint),
        ),
      ),
    );
    expect(_fadeColor(tester), tint);
  });

  testWidgets('a connection failure shows with Retry tappable and no composer', (tester) async {
    final session = AgentSessionController.preview(
      // ignore: deprecated_member_use_from_same_package, the deprecated member is what this covers.
      isConnected: false,
      // ignore: deprecated_member_use_from_same_package, the deprecated member is what this covers.
      error: const SocketClosedException(1006, 'gone'),
    );
    addTearDown(session.dispose);
    tester.view.physicalSize = Size(
      400 * tester.view.devicePixelRatio,
      520 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AgentSessionView(controller: session)),
      ),
    );
    await tester.pumpAndSettle();

    final retry = find.text('Retry');
    expect(retry.hitTestable(), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);

    // With little room left, such as with a keyboard up, the failure scrolls rather than
    // overflowing.
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(viewInsets: const EdgeInsets.only(bottom: 380)),
          child: Scaffold(body: AgentSessionView(controller: session)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AgentSessionView(controller: session)),
      ),
    );
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
  });
}

// The color the conversation fades into under a floating composer, or null with no fade.
Color? _fadeColor(WidgetTester tester) {
  final fades = find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).gradient is LinearGradient,
  );
  if (fades.evaluate().isEmpty) return null;
  final gradient = (tester.widget<DecoratedBox>(fades.first).decoration as BoxDecoration).gradient!;
  return gradient.colors.last;
}
