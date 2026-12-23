// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

// Draws an OpenUI document as a card with a button that sends an action.
class _CardRenderer extends AIUIRenderer {
  final received = <String>[];

  @override
  AIUIFormat get format => AIUIFormat.openUI;

  @override
  AIUIEngine makeEngine(AIUIHosting host) => _CardEngine(host, received);
}

class _CardEngine extends AIUIEngine {
  _CardEngine(this.host, this.received);

  final AIUIHosting host;
  final List<String> received;

  @override
  void receive(AIUIPart document, String messageId) => received.add(messageId);

  @override
  Widget? view(AIUIPart document, String messageId) => TextButton(
    onPressed: () => host.send(
      AIUIAction(
        messageId: messageId,
        format: AIUIFormat.openUI,
        name: 'book',
        label: 'Book ${document.content}',
      ),
    ),
    child: Text('Card: ${document.content}'),
  );
}

// Draws an OpenUI document as two tabs, the first selected, which the person can switch, and a
// button that sends an action.
class _TabsRenderer extends AIUIRenderer {
  @override
  AIUIFormat get format => AIUIFormat.openUI;

  @override
  AIUIEngine makeEngine(AIUIHosting host) => _TabsEngine(host);
}

class _TabsEngine extends AIUIEngine {
  _TabsEngine(this.host);

  final AIUIHosting host;

  @override
  void receive(AIUIPart document, String messageId) {}

  @override
  Widget? view(AIUIPart document, String messageId) => _Tabs(host: host, messageId: messageId);
}

class _Tabs extends StatefulWidget {
  const _Tabs({required this.host, required this.messageId});

  final AIUIHosting host;
  final String messageId;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  var _day = 'Saturday';

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('Showing $_day'),
      TextButton(onPressed: () => setState(() => _day = 'Sunday'), child: const Text('Sunday')),
      TextButton(
        onPressed: () => widget.host.send(
          AIUIAction(
            messageId: widget.messageId,
            format: AIUIFormat.openUI,
            name: 'ask',
            label: 'Tell me more',
          ),
        ),
        child: const Text('Ask'),
      ),
    ],
  );
}

AIMessage _reply(String id, AIUIFormat format) => AIMessage(
  id: id,
  role: MessageRole.assistant,
  text: 'The plan in words',
  parts: [MessagePart.ui(AIUIPart(format: format, content: 'Ohrid'))],
);

void main() {
  group('AgentSessionView(ui:)', () {
    late _CardRenderer renderer;
    late AgentSessionController controller;
    late AIUIHost host;
    late List<AIUIAction> sent;

    void start(List<AIMessage> messages) {
      renderer = _CardRenderer();
      controller = AgentSessionController.preview(
        messages: [
          AIMessage(id: 'q1', role: MessageRole.user, text: 'Plan Ohrid'),
          ...messages,
        ],
      );
      sent = [];
      host = AIUIHost(
        renderers: [renderer],
        send: (action) {
          sent.add(action);
          return controller.createResponse(action.label, uiAction: action.json);
        },
      );
      addTearDown(() {
        host.dispose();
        controller.dispose();
      });
    }

    Widget app() => MaterialApp(
      home: Scaffold(
        body: AgentSessionView(controller: controller, ui: host),
      ),
    );

    testWidgets("a reply's card shows in place of its text", (tester) async {
      start([_reply('m1', AIUIFormat.openUI)]);

      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('Card: Ohrid'), findsOneWidget);
      expect(find.text('The plan in words'), findsNothing);
      expect(renderer.received, ['m1']);
    });

    testWidgets("a tap on a reply's card sends its action as the person's question", (
      tester,
    ) async {
      start([_reply('m1', AIUIFormat.openUI)]);
      await tester.pumpWidget(app());
      await tester.pump();

      await tester.tap(find.text('Card: Ohrid'));
      await tester.pump();
      await tester.pump();

      expect(sent, [
        const AIUIAction(
          messageId: 'm1',
          format: AIUIFormat.openUI,
          name: 'book',
          label: 'Book Ohrid',
        ),
      ]);
      expect(
        controller.messages.value.where((message) => message.role == MessageRole.user).last.text,
        'Book Ohrid',
      );
    });

    testWidgets('a reply no renderer reads shows its text as markdown', (tester) async {
      start([_reply('m1', AIUIFormat.a2ui)]);

      await tester.pumpWidget(app());
      await tester.pump();

      expect(find.text('Card: Ohrid'), findsNothing);
      expect(find.text('The plan in words'), findsOneWidget);
    });

    testWidgets("a reply's UI keeps its state when the action it sends starts a new turn", (
      tester,
    ) async {
      controller = AgentSessionController.preview(
        messages: [
          AIMessage(id: 'q1', role: MessageRole.user, text: 'Plan Ohrid'),
          _reply('m1', AIUIFormat.openUI),
        ],
      );
      host = AIUIHost(
        renderers: [_TabsRenderer()],
        send: (action) => controller.createResponse(action.label, uiAction: action.json),
      );
      addTearDown(() {
        host.dispose();
        controller.dispose();
      });
      await tester.pumpWidget(app());
      await tester.pump();

      await tester.tap(find.text('Sunday'));
      await tester.pump();
      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();

      expect(
        controller.messages.value.where((message) => message.role == MessageRole.user).last.text,
        'Tell me more',
      );
      expect(find.text('Showing Sunday', skipOffstage: false), findsOneWidget);
      expect(find.text('Showing Saturday', skipOffstage: false), findsNothing);
    });
  });
}
