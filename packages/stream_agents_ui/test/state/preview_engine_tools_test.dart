import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/preview_agent_session_engine.dart';

import '../support/preview_engine.dart';
import '../support/turn_state.dart';

void main() {
  test('a decision on a tool call is sent at once', () async {
    final state = previewState(pendingApprovals: [_approval('c1')]);

    await PreviewAgentSessionEngine(state).decideTool('c1', allowed: false);

    expect(
      state.toolApprovalStates.value['c1'],
      const AIToolApprovalSent(AIToolApprovalDecision.declined),
    );
  });

  test('a decision takes away only the request it answers', () async {
    final state = previewState(pendingApprovals: [_approval('c1'), _approval('c2')]);

    await PreviewAgentSessionEngine(state).decideTool('c1', allowed: true);

    expect([for (final request in state.pendingApprovals.value) request.id], ['c2']);
  });

  test('a sign-in opens its page', () async {
    final opened = <String>[];
    final engine = PreviewAgentSessionEngine(
      previewState(),
      onSignIn: (url) async {
        opened.add(url);
        return true;
      },
    );

    await engine.connectTool('c1', _page);

    expect(opened, [_page]);
  });

  test('a sign-in the person finishes shows connected', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state, onSignIn: (_) async => true).connectTool('c1', _page);

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationConnected());
  });

  test('a sign-in the person leaves can be started again', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state, onSignIn: (_) async => false).connectTool('c1', _page);

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationIdle());
  });

  test('a sign-in that throws shows its failure', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSignIn: (_) async => throw sendError);

    await engine.connectTool('c1', _page);

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationFailed(sendError));
  });

  test('declining a sign-in shows it declined', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state).declineToolAuthorization('c1');

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationDeclined());
  });
}

const _page = 'https://example.com/sign-in';

ToolApprovalRequest _approval(String id) => ToolApprovalRequest.preview(
  call: ToolCall(id: id, name: 'send_email', arguments: '{}'),
  approval: const ToolApproval('Send email?'),
);
