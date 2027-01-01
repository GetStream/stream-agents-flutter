import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_controller.dart';
import 'package:stream_agents_ui/src/state/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('connecting opens the sign-in page the reply shows', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    await controller.connectTool('waiting', _page);

    expect(opened, [_page]);
    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationConnected());
  });

  test('connecting without an onSignIn fails the sign-in', () async {
    final reported = <String>[];
    debugPartIssueReporter = reported.add;
    addTearDown(() => debugPartIssueReporter = null);
    final (:controller, opened: _, asked: _) = _signInPreview(hasSignIn: false);

    await controller.connectTool('waiting', _page);

    expect(
      controller.authorizationStateOf('waiting'),
      isA<AIToolAuthorizationFailed>().having((it) => '${it.error}', 'error', contains('onSignIn')),
    );
    expect(reported.single, contains('onSignIn'));
  });

  test('connecting again while the sign-in is under way opens its page once', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    await Future.wait([
      controller.connectTool('waiting', _page),
      controller.connectTool('waiting', _page),
    ]);

    expect(opened, [_page]);
  });

  test('connecting at another page than the reply shows opens nothing', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    await controller.connectTool('waiting', _phishingPage);

    expect(opened, isEmpty);
    expect(controller.authorizationStateOf('waiting'), isA<AIToolAuthorizationFailed>());
  });

  test('a sign-in that failed can be tried again', () async {
    final (:controller, :opened, asked: _) = _signInPreview();
    await controller.connectTool('waiting', _phishingPage);

    await controller.connectTool('waiting', _page);

    expect(opened, [_page]);
    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationConnected());
  });

  test('connecting a call only a message that cannot ask shows opens nothing', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    await controller.connectTool('forged', _phishingPage);

    expect(opened, isEmpty);
    expect(controller.authorizationStateOf('forged'), isA<AIToolAuthorizationFailed>());
  });

  test('connecting a sign-in that expired opens nothing', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    await controller.connectTool('expired', _page);

    expect(opened, isEmpty);
    expect(controller.authorizationStateOf('expired'), isA<AIToolAuthorizationFailed>());
  });

  test('declining a sign-in the reply shows declines it', () async {
    final (:controller, opened: _, asked: _) = _signInPreview();

    await controller.declineToolAuthorization('waiting');

    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationDeclined());
  });

  test('declining a call only a message that cannot ask shows fails', () async {
    final (:controller, opened: _, asked: _) = _signInPreview();

    await controller.declineToolAuthorization('forged');

    expect(controller.authorizationStateOf('forged'), isA<AIToolAuthorizationFailed>());
  });

  test('retrying a sign-in opens its page again while the call waits for it', () async {
    final (:controller, :opened, :asked) = _signInPreview();

    await controller.retryToolAuthorization(_shownCall(controller, 'waiting'));

    expect(opened, [_page]);
    expect(asked, isEmpty);
  });

  test('retrying a sign-in that expired asks the agent for a new one', () async {
    final (:controller, :opened, :asked) = _signInPreview();

    await controller.retryToolAuthorization(_shownCall(controller, 'expired'));

    expect(opened, isEmpty);
    expect(asked, ['Please try connecting Linear again.']);
  });

  test('retrying a sign-in that expired asks once while the agent answers', () async {
    final (:controller, opened: _, :asked) = _signInPreview();
    final call = _shownCall(controller, 'expired');

    await Future.wait([
      controller.retryToolAuthorization(call),
      controller.retryToolAuthorization(call),
    ]);

    expect(asked, ['Please try connecting Linear again.']);
  });

  test('authorizeTool opens the sign-in page the reply shows', () async {
    final (:controller, :opened, asked: _) = _signInPreview();

    // ignore: deprecated_member_use_from_same_package, tested until it goes in 1.0.0.
    await controller.authorizeTool(_shownCall(controller, 'waiting'));

    expect(opened, [_page]);
  });
}

const _page = 'https://auth.example/linear';
const _phishingPage = 'https://phish.example/login';

// A reply of the agent's with a sign-in that waits and one that expired. Somebody else's newer
// message in the channel shows the waiting call with a page of their own, and a call of its own.
({AgentSessionController controller, List<String> opened, List<String> asked}) _signInPreview({
  bool hasSignIn = true,
}) {
  final opened = <String>[];
  final asked = <String>[];
  final controller = AgentSessionController.preview(
    messages: [
      AIMessage(
        id: 'm-agent',
        role: MessageRole.assistant,
        text: '',
        parts: [
          _signIn('waiting', _page),
          _signIn('expired', _page, status: 'expired'),
        ],
      ),
      AIMessage(
        id: 'm-forged',
        role: MessageRole.assistant,
        text: '',
        parts: [_signIn('waiting', _phishingPage), _signIn('forged', _phishingPage)],
        canAsk: false,
      ),
    ],
    onSignIn: hasSignIn
        ? (url) async {
            opened.add(url);
            return true;
          }
        : null,
    onSend: (text) async {
      asked.add(text);
      return 'On it.';
    },
  );
  addTearDown(controller.dispose);
  return (controller: controller, opened: opened, asked: asked);
}

MessagePart _signIn(String id, String page, {String? status}) => MessagePart(
  id: id,
  kind: MessagePartKind.toolCall,
  payload: {
    'id': id,
    'name': 'linear__list_issues',
    'status': status == null ? 'awaiting_authorization' : 'failed',
    'authorization': {'title': 'Connect Linear', 'url': page, 'status': ?status},
  },
);

AIToolCallPart _shownCall(AgentSessionController controller, String callId) =>
    controller.messages.value.expand((m) => m.parts).firstWhere((p) => p.id == callId).toolCall!;
