import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamIconData;

import '../support/fake_speech.dart';

void main() {
  testWidgets('OfflineBanner and SessionErrorState render offline vs generic errors and retry', (
    tester,
  ) async {
    var bannerRetries = 0;
    var viewRetries = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              OfflineBanner(onRetry: () => bannerRetries++),
              Expanded(
                child: SessionErrorState(
                  failed: const SessionConnectionFailed(
                    message: 'failed host lookup',
                    isOffline: true,
                  ),
                  onRetry: () => viewRetries++,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text("You're offline"), findsNWidgets(2));
    expect(find.byIcon(Icons.wifi_off_rounded), findsNWidgets(2));

    await tester.tap(find.text('Retry').first);
    await tester.tap(find.text('Retry').last);
    expect(bannerRetries, 1);
    expect(viewRetries, 1);

    // Non-offline RouterException switches to generic connection error copy & icon.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionErrorState(
            failed: const SessionConnectionFailed(
              message: 'service unavailable',
              cause: RouterException(503, 'service unavailable'),
            ),
            onRetry: () => viewRetries++,
          ),
        ),
      ),
    );

    expect(find.text("Couldn't connect"), findsOneWidget);
    expect(find.textContaining('service unavailable'), findsOneWidget);
    expect(find.byIcon(StreamIconData.exclamationCircle), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(viewRetries, 2);
  });

  testWidgets('a tool call that waits for the person says so, over what it says of itself, and '
      'counts down to the limit the app set', (tester) async {
    final start = DateTime(2026, 1, 1, 12);
    var now = start;
    Future<void> pump(AIToolCallPart call) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolCallsPanel(toolCalls: [call], clock: () => now),
        ),
      ),
    );
    final location = AIToolCallPart(
      id: '1',
      name: 'get_location',
      status: AIToolCallStatus.awaitingApproval,
      summary: 'Checking where you are',
      startedAt: start,
    );

    await pump(location);
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Checking where you are'), findsNothing);

    // Rounded up, so that the last second shows as one, and gone once none are left.
    now = start.add(const Duration(milliseconds: 4200));
    await pump(location.copyWith(timeout: const Duration(seconds: 30)));
    expect(find.text('Waiting for approval · 26s left'), findsOneWidget);
    now = start.add(const Duration(milliseconds: 29900));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Waiting for approval · 1s left'), findsOneWidget);
    now = start.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Waiting for approval'), findsOneWidget);

    // No countdown without a limit the router can be sent.
    now = start;
    for (final timeout in [Duration.zero, const Duration(days: 30)]) {
      await pump(location.copyWith(timeout: timeout));
      expect(find.text('Waiting for approval'), findsOneWidget, reason: '$timeout');
    }
    final long = location.copyWith(timeout: const Duration(days: 30)).deadline;
    expect(long?.date, start.add(const Duration(days: 30)));

    final signIn = AIToolCallPart(
      id: '2',
      name: 'github_auth',
      status: AIToolCallStatus.awaitingAuthorization,
      startedAt: start,
      timeout: const Duration(seconds: 30),
    );
    await pump(signIn);
    expect(find.text('Waiting for you to sign in · 30s left'), findsOneWidget);
    await pump(signIn.copyWith(summary: 'GitHub needs you'));
    expect(find.text('GitHub needs you · 30s left'), findsOneWidget);

    final running = location.copyWith(
      status: AIToolCallStatus.running,
      timeout: const Duration(seconds: 30),
    );
    expect(running.deadline, isNull);
    await pump(running);
    expect(find.text('Checking where you are'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a tool call shows no time while it waits for the person', (tester) async {
    final startedAt = DateTime(2026, 1, 1, 12);
    for (final (status, time) in [
      (AIToolCallStatus.running, findsNWidgets(2)),
      (AIToolCallStatus.awaitingApproval, findsNothing),
      (AIToolCallStatus.awaitingAuthorization, findsNothing),
      (AIToolCallStatus.completed, findsNWidgets(2)),
    ]) {
      final call = AIToolCallPart(
        id: '1',
        name: 'add_reminder',
        status: status,
        startedAt: startedAt,
        durationMs: 3000,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ToolCallsPanel(toolCalls: [call], clock: () => startedAt),
                AIToolCallView(call: call),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Add reminder'), findsNWidgets(2));
      expect(find.text('3.0s'), time, reason: '$status');
    }
  });

  testWidgets('SessionErrorState shows the message of a failure without a cause', (tester) async {
    const failure = SessionConnectionFailed(message: 'The agent is not available.');

    for (final view in [
      SessionErrorState(failed: failure, onRetry: () {}),
      // ignore: deprecated_member_use_from_same_package, still supported.
      SessionErrorState(error: failure, onRetry: () {}),
    ]) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));

      expect(find.text("Couldn't connect"), findsOneWidget);
      expect(find.text('The agent is not available.'), findsOneWidget);
    }
  });

  testWidgets('ToolCallsPanel renders statuses, ticks while running, and respects ShowToolCalls', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 12);
    final runningCall = AIToolCallPart(
      id: '1',
      name: 'search_docs',
      summary: 'Querying index',
      startedAt: now,
    );
    const completedCall = AIToolCallPart(
      id: '2',
      name: 'fetch_profile',
      status: AIToolCallStatus.completed,
      durationMs: 250,
    );
    final failedCall = AIToolCallPart(
      id: '3',
      name: 'send_webhook',
      summary: 'HTTP 500',
      status: AIToolCallStatus.failed,
      durationMs: 42,
      authorization: AIToolAuthorization(
        provider: 'gmail',
        title: 'Connect Gmail',
        url: Uri.parse('https://example.com/oauth'),
        status: AIToolAuthorizationStatus.expired,
      ),
    );
    AIToolCallPart? retriedCall;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolCallsPanel(
            toolCalls: [runningCall, completedCall, failedCall],
            clock: () => now,
            onRetryAuthorization: (call) => retriedCall = call,
          ),
        ),
      ),
    );

    expect(find.text('Search docs'), findsOneWidget);
    expect(find.text('Querying index'), findsOneWidget);
    expect(find.text('Fetch profile'), findsOneWidget);
    expect(find.text('Send webhook'), findsOneWidget);
    expect(find.text('HTTP 500'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(StreamIconData.checkmark), findsOneWidget);
    expect(find.byIcon(StreamIconData.exclamationCircle), findsOneWidget);
    expect(find.text('0.0s'), findsOneWidget);
    expect(find.text('0.3s'), findsOneWidget);
    expect(find.text('42ms'), findsOneWidget);

    // Expired authorization surfaces "Try again" action.
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(retriedCall, failedCall);

    // Advance deterministic clock and pump 100ms ticker.
    now = now.add(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('0.5s'), findsOneWidget);

    // ShowToolCalls(showToolCalls: false) hides panel and cancels ticker cleanly.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShowToolCalls(
            showToolCalls: false,
            child: ToolCallsPanel(toolCalls: [runningCall, completedCall], clock: () => now),
          ),
        ),
      ),
    );
    expect(find.text('Search docs'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets(
    'AIMathView, AIMarkdownBody (math + code + fenceBuilder), StreamingReasoningView, and MessageComposer',
    (tester) async {
      expect(AIMathView.formatTeX(r'\alpha + \beta \leq \infty'), 'α + β ≤ ∞');
      expect(AIMathView.formatTeX(r'\frac{a + b}{c}'), '(a + b)/c');
      expect(AIMathView.formatTeX(r'\sqrt{x^2 + y_0}'), '√(x² + y₀)');
      expect(AIMathView.formatTeX(r'\sum_{i=1}^{n} x_i \rightarrow \pi'), '∑ᵢ₌₁ⁿ xᵢ → π');
      expect(AIMathView.formatTeX(r'a \pm b \times c \neq d \approx e'), 'a ± b × c ≠ d ≈ e');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const AIMathView(tex: 'E = mc^2'),
                  const AIMathView(tex: r'\int_0^\infty e^{-x} dx = 1', isDisplay: true),
                  AIMarkdownBody(
                    data:
                        'Formula \$E = mc^2\$\n\n```dart\nfinal x = 1;\n```\n\n```chart\n{"v":1}\n```',
                    useDollarDelimitersForMath: true,
                    fenceBuilder: (context, language, code) =>
                        language == 'chart' ? Text('ChartFence:$code') : null,
                  ),
                  const StreamingReasoningView(
                    text: 'First step\nSecond step',
                    isThinking: false,
                    duration: Duration(seconds: 3),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('E = mc²'), findsWidgets);
      expect(find.text('∫₀^∞ e⁻ˣ dx = 1'), findsOneWidget);
      expect(find.byType(CodeBlockView), findsOneWidget);
      expect(find.text('ChartFence:{"v":1}'), findsOneWidget);
      expect(find.text('Thought for 3s'), findsOneWidget);

      // MessageComposer supports chatOptions, onPickAttachments, dictation, and attachment chips.
      final composer = MessageComposerController(
        chatOptions: const [ChatOption(id: 'think', title: 'Think harder')],
      );
      final session = AgentSessionController.preview(
        composer: composer,
        onSend: (t) async => 'Echo:$t',
      );
      final speech = installFakeSpeech();
      // Valid 1x1 transparent PNG so the composer thumbnail renders cleanly.
      final png1x1 = Uint8List.fromList(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);
      final pickedAttachment = ComposerAttachment.fromBytes(
        bytes: png1x1,
        name: 'receipt.png',
        mimeType: 'image/png',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MessageComposer(
              session: session,
              onPickAttachments: (_, _) async => [pickedAttachment],
            ),
          ),
        ),
      );
      await tester.pump();

      // Open the attach menu -> select Think harder.
      await tester.tap(find.byTooltip('Add attachments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Think harder'));
      await tester.pumpAndSettle();
      expect(session.composer.selectedChatOption?.id, 'think');
      expect(find.text('Think harder'), findsOneWidget);

      // Open the attach menu -> tap Photos.
      await tester.tap(find.byTooltip('Add attachments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos'));
      await tester.pumpAndSettle();
      expect(session.composer.attachments.map((a) => a.name), ['receipt.png']);

      await tester.tap(find.byTooltip('Dictate'));
      await tester.pump();
      expect(speech.listens, 1);

      // MessageList invokes onShare on replies.
      String? sharedText;
      final uiSession = AgentSessionController.preview(
        messages: [
          AIMessage(id: 'u1', role: MessageRole.user, text: 'Show flight card'),
          AIMessage(id: 'a1', role: MessageRole.assistant, text: 'Here is your flight.'),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageList(
              controller: uiSession,
              onShare: (message) => sharedText = message.text,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('Share'));
      await tester.pump();
      expect(sharedText, 'Here is your flight.');

      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
      composer.dispose();
      uiSession.dispose();
    },
  );

  testWidgets(
    'AIMarkdownBody caches highlighted code fences, and StreamingMessageView honors reduce-motion',
    (tester) async {
      // 1. AIMarkdownBody caches highlighted CodeBlockView across streaming updates.
      var highlightCalls = 0;
      TextSpan? highlighter(CodeHighlightRequest req) {
        highlightCalls++;
        return TextSpan(text: req.code, style: req.baseStyle);
      }

      const fence = '```dart\nfinal answer = 42;\n```\n\n';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AIMarkdownBody(data: '${fence}First sentence.', codeHighlighter: highlighter),
          ),
        ),
      );
      await tester.pump();
      expect(highlightCalls, 1);

      // Append streaming prose below the finished fence; fence must hit LRU cache without
      // re-highlighting.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AIMarkdownBody(
              data: '${fence}First sentence. Second sentence streaming in.',
              codeHighlighter: highlighter,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(highlightCalls, 1);

      // 2. StreamingMessageView respects MediaQuery.disableAnimations by revealing immediately.
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: StreamingMessageView(
                text: 'Revealed immediately under reduce motion',
                expectMoreText: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Revealed immediately under reduce motion'), findsOneWidget);
    },
  );

  testWidgets('ToolApprovalCard and ToolAuthorizationCard handle states and callbacks', (
    tester,
  ) async {
    // Null request renders SizedBox.shrink.
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ToolApprovalCard.fromRequest(request: null))),
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);

    var approveCount = 0;
    var declineCount = 0;
    const approval = AIToolApproval(
      title: 'Issue refund?',
      reason: 'to refund the damaged order',
      message: r'Refunds $42.00 to the card on file.',
      allowTitle: 'Approve refund',
      declineTitle: 'Decline refund',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolApprovalCard(
            approval: approval,
            onApprove: () => approveCount++,
            onDecline: () => declineCount++,
          ),
        ),
      ),
    );
    expect(find.text('Issue refund?'), findsOneWidget);
    expect(find.text('to refund the damaged order'), findsOneWidget);
    expect(find.text(r'Refunds $42.00 to the card on file.'), findsOneWidget);

    await tester.tap(find.text('Approve refund'));
    await tester.tap(find.text('Decline refund'));
    await tester.pump();
    expect(approveCount, 1);
    expect(declineCount, 1);

    // Sending state disables buttons.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolApprovalCard(
            approval: approval,
            state: const AIToolApprovalSending(AIToolApprovalDecision.allowed),
            onApprove: () => approveCount++,
            onDecline: () => declineCount++,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Decline refund'));
    await tester.pump();
    expect(declineCount, 1);

    // Sent state shows Allowed indicator.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolApprovalCard(
            approval: approval,
            state: const AIToolApprovalSent(AIToolApprovalDecision.allowed),
            onApprove: () => approveCount++,
            onDecline: () => declineCount++,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Allowed'), findsOneWidget);
    expect(find.text('Decline refund'), findsNothing);

    // Failed state shows retry message and re-enables buttons.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolApprovalCard(
            approval: approval,
            state: const AIToolApprovalFailed(AIToolApprovalDecision.allowed, 'offline'),
            onApprove: () => approveCount++,
            onDecline: () => declineCount++,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text("Your answer couldn't be sent. Try again."), findsOneWidget);
    await tester.tap(find.text('Approve refund'));
    await tester.pump();
    expect(approveCount, 2);

    // ToolAuthorizationCard handles connect, decline, and failed states.
    var connects = 0;
    var declines = 0;
    final auth = AIToolAuthorization(
      title: 'Connect Google Calendar',
      message: 'Sign in to check your availability.',
      url: Uri.parse('https://example.com/oauth'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolAuthorizationCard(
            authorization: auth,
            onConnect: () => connects++,
            onDecline: () => declines++,
          ),
        ),
      ),
    );
    expect(find.text('Connect Google Calendar'), findsOneWidget);
    await tester.tap(find.text('Connect'));
    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(connects, 1);
    expect(declines, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolAuthorizationCard(
            authorization: auth,
            state: const AIToolAuthorizationFailed('denied'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text("Authorization didn't complete. Please try again."), findsOneWidget);
  });

  testWidgets(
    'AIToolCallPart elapsedAt, started_at parsing, authorization retry targeting, and trailing-slash attachments',
    (tester) async {
      final startedAt = DateTime.utc(2026, 12, 8, 12);
      final later = startedAt.add(const Duration(seconds: 5));

      // Parsing started_at + copyWith + finished call without durationMs must not grow with clock.
      final parsed = AIToolCallPart.fromJson({
        'name': 'check_calendar',
        'status': 'completed',
        'started_at': startedAt.toIso8601String(),
      }, id: 'tc-started');
      expect(parsed.startedAt, startedAt);
      expect(parsed.isRunning, isFalse);
      expect(parsed.elapsedAt(later), Duration.zero);

      final copied = parsed.copyWith(status: AIToolCallStatus.running, durationMs: 250);
      expect(copied.isRunning, isTrue);
      expect(copied.elapsedAt(later), const Duration(seconds: 5));

      // Finished call without durationMs hides duration text in ToolCallsPanel.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ToolCallsPanel(toolCalls: [parsed], clock: () => later),
          ),
        ),
      );
      expect(find.text('Check calendar'), findsOneWidget);
      expect(find.text('0ms'), findsNothing);
      expect(find.text('5.0s'), findsNothing);

      // AIToolAuthorization.canRetry across all statuses.
      AIToolAuthorization authWith(AIToolAuthorizationStatus? status) => AIToolAuthorization(
        provider: 'gmail',
        title: 'Connect Gmail',
        url: Uri.parse('https://example.com/oauth'),
        status: status,
      );
      expect(authWith(AIToolAuthorizationStatus.expired).canRetry, isTrue);
      expect(authWith(AIToolAuthorizationStatus.failed).canRetry, isTrue);
      expect(authWith(null).canRetry, isFalse);
      expect(authWith(AIToolAuthorizationStatus.connected).canRetry, isFalse);
      expect(authWith(AIToolAuthorizationStatus.declined).canRetry, isFalse);

      // AIToolCallPart.canRetryAuthorization enforces targetUserId, and AIMessagePartsView wires retry.
      final targetedRetryCall = AIToolCallPart(
        id: 'tc-auth-retry',
        name: 'send_email',
        status: AIToolCallStatus.failed,
        targetUserId: 'user-a',
        authorization: authWith(AIToolAuthorizationStatus.expired),
      );
      expect(targetedRetryCall.canRetryAuthorization(userId: 'user-b'), isFalse);
      expect(targetedRetryCall.canRetryAuthorization(userId: 'user-a'), isTrue);
      expect(targetedRetryCall.canRetryAuthorization(), isTrue);

      // Only a call that failed or was cancelled offers it, and one whose sign-in has no status
      // says so in its summary.
      AIToolCallPart signInCall(
        AIToolCallStatus status,
        AIToolAuthorizationStatus? signIn, {
        String? summary,
      }) => AIToolCallPart(
        id: 'tc',
        name: 'send_email',
        status: status,
        summary: summary,
        authorization: authWith(signIn),
      );
      const expired = AIToolAuthorizationStatus.expired;
      expect(signInCall(AIToolCallStatus.cancelled, expired).canRetryAuthorization(), isTrue);
      expect(signInCall(AIToolCallStatus.running, expired).canRetryAuthorization(), isFalse);
      expect(
        signInCall(
          AIToolCallStatus.failed,
          null,
          summary: 'The sign-in expired',
        ).canRetryAuthorization(),
        isTrue,
      );
      expect(
        signInCall(
          AIToolCallStatus.failed,
          null,
          summary: 'The sign-in did not go through',
        ).canRetryAuthorization(),
        isTrue,
      );
      expect(signInCall(AIToolCallStatus.failed, null).canRetryAuthorization(), isFalse);

      // A call that still waits keeps its sign-in card until the sign-in is connected or declined.
      AIToolCallPart waiting(AIToolAuthorizationStatus? signIn) => AIToolCallPart(
        id: 'tc',
        name: 'send_email',
        status: AIToolCallStatus.awaitingAuthorization,
        authorization: authWith(signIn),
      );
      expect(waiting(null).isAwaitingAuthorization(), isTrue);
      expect(waiting(expired).isAwaitingAuthorization(), isTrue);
      expect(waiting(AIToolAuthorizationStatus.failed).isAwaitingAuthorization(), isTrue);
      expect(waiting(expired).canRetryAuthorization(), isFalse);
      expect(waiting(AIToolAuthorizationStatus.connected).isAwaitingAuthorization(), isFalse);
      expect(waiting(AIToolAuthorizationStatus.declined).isAwaitingAuthorization(), isFalse);

      final retryPart = MessagePart(
        id: 'tc-auth-retry',
        kind: MessagePartKind.toolCall,
        payload: const {
          'id': 'tc-auth-retry',
          'name': 'send_email',
          'status': 'failed',
          'authorization': {
            'provider': 'gmail',
            'title': 'Connect Gmail',
            'url': 'https://example.com/oauth',
            'status': 'expired',
          },
        },
      );
      AIToolCallPart? retriedFromParts;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AIMessagePartsView(
              parts: [retryPart],
              onAuthorizeTool: (c) => retriedFromParts = c,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(retriedFromParts?.id, 'tc-auth-retry');

      // With tool calls hidden, a failed sign-in stays only when it can be retried.
      retriedFromParts = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AIMessagePartsView(
              parts: [retryPart],
              showToolCalls: false,
              onAuthorizeTool: (c) => retriedFromParts = c,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(retriedFromParts?.id, 'tc-auth-retry');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AIMessagePartsView(parts: [retryPart], showToolCalls: false)),
        ),
      );
      expect(find.byType(AIToolCallView), findsNothing);

      // Trailing-slash URL attachment falls back to 'Attachment' instead of empty string.
      MessageAttachment? tappedAttachment;
      final trailingSlashAudio = MessageAttachment(
        kind: MessageAttachmentKind.audio,
        url: Uri.parse('https://example.com/'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageAttachmentsView(
              attachments: [trailingSlashAudio],
              onAttachmentTap: (a) => tappedAttachment = a,
            ),
          ),
        ),
      );
      expect(find.text('Attachment'), findsOneWidget);
      await tester.tap(find.text('Attachment'));
      await tester.pump();
      expect(tappedAttachment, trailingSlashAudio);
    },
  );

  testWidgets('an empty state taller than the room scrolls rather than overflows', (tester) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 200,
            child: MessageList(
              controller: session,
              emptyContent: const SizedBox(height: 600, child: Text('Welcome')),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final top = tester.getTopLeft(find.text('Welcome')).dy;
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -300));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Welcome')).dy, lessThan(top));
  });

  testWidgets('Try again on a sign-in that expired asks the agent to start a new one', (
    tester,
  ) async {
    final asked = <String>[];
    final opened = <String>[];
    final controller = AgentSessionController.preview(
      messages: [
        AIMessage(
          id: 'm1',
          role: MessageRole.assistant,
          text: '',
          parts: [
            MessagePart(
              id: 'c1',
              kind: MessagePartKind.toolCall,
              payload: const {
                'id': 'c1',
                'name': 'send_email',
                'status': 'failed',
                'authorization': {
                  'provider': 'gmail',
                  'provider_name': 'Gmail',
                  'title': 'Connect Gmail',
                  'url': 'https://example.com/oauth',
                  'status': 'expired',
                },
              },
            ),
          ],
        ),
      ],
      onSignIn: (url) async {
        opened.add(url);
        return true;
      },
      onSend: (text) async {
        asked.add(text);
        return 'On it.';
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AIMessagePartsView(
            parts: controller.messages.value.single.parts,
            controller: controller,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(asked, ['Please try connecting Gmail again.']);
    expect(opened, isEmpty);
  });

  testWidgets('without an onSignIn, Connect fails and Try again still shows', (tester) async {
    MessagePart signIn(String id, {required String status, String? outcome}) => MessagePart(
      id: id,
      kind: MessagePartKind.toolCall,
      payload: {
        'id': id,
        'name': 'send_email',
        'status': status,
        'authorization': {
          'provider': 'gmail',
          'title': 'Connect Gmail',
          'url': 'https://example.com/oauth',
          'status': ?outcome,
        },
      },
    );
    final controller = AgentSessionController.preview(
      messages: [
        AIMessage(
          id: 'm1',
          role: MessageRole.assistant,
          text: '',
          parts: [
            signIn('waiting', status: 'awaiting_authorization'),
            signIn('expired', status: 'failed', outcome: 'expired'),
          ],
        ),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AIMessagePartsView(
            parts: controller.messages.value.single.parts,
            controller: controller,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Connect'));
    await tester.pump();

    expect(find.text(const DefaultAITranslations().signInFailed), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('a tool call that has not failed offers no Try again for its expired sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToolCallsPanel(
            toolCalls: [
              AIToolCallPart(
                id: 'c1',
                name: 'send_email',
                status: AIToolCallStatus.completed,
                authorization: AIToolAuthorization(
                  provider: 'gmail',
                  title: 'Connect Gmail',
                  url: Uri.parse('https://example.com/oauth'),
                  status: AIToolAuthorizationStatus.expired,
                ),
              ),
            ],
            onRetryAuthorization: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Send email'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a call that still waits keeps its sign-in card once the sign-in failed', (
    tester,
  ) async {
    final controller = AgentSessionController.preview(
      messages: [
        AIMessage(
          id: 'm1',
          role: MessageRole.assistant,
          text: '',
          parts: [
            MessagePart(
              id: 'c1',
              kind: MessagePartKind.toolCall,
              payload: const {
                'id': 'c1',
                'name': 'send_email',
                'status': 'awaiting_authorization',
                'authorization': {
                  'provider': 'gmail',
                  'title': 'Connect Gmail',
                  'url': 'https://example.com/oauth',
                  'status': 'failed',
                },
              },
            ),
          ],
        ),
      ],
      onSignIn: (_) async => true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AIMessagePartsView(
            parts: controller.messages.value.single.parts,
            controller: controller,
          ),
        ),
      ),
    );

    expect(find.byType(ToolAuthorizationCard), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });
}
