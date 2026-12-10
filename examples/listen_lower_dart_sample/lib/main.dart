import 'package:flutter/material.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

void main() => runApp(const SampleApp());

class SampleApp extends StatefulWidget {
  const SampleApp({super.key});

  @override
  State<SampleApp> createState() => _SampleAppState();
}

class _SampleAppState extends State<SampleApp> {
  // A preview session: answers locally, no router needed.
  final _controller = AgentSessionController.preview(onSend: (text) async => 'echo: $text');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('listen sample')),
          body: MessageList(controller: _controller),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _controller.send('ping'),
            child: const Icon(Icons.send),
          ),
        ),
      );
}

/// The usual way an app shows the SDK's state: Flutter's ValueListenableBuilder on one of the
/// controller's listenables.
class MessageList extends StatelessWidget {
  const MessageList({super.key, required this.controller});

  final AgentSessionController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<AIMessage>>(
        valueListenable: controller.messages,
        builder: (context, messages, _) => ListView(
          children: [
            Text('${messages.length} messages'),
            for (final message in messages) ListTile(title: Text(message.text)),
          ],
        ),
      );
}
