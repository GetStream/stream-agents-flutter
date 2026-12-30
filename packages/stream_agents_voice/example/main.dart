// Chat and voice with a Stream agent. Pass --dart-define=STREAM_API_KEY=<key>
// and --dart-define=STREAM_TOKEN=<token> (or fetch the token from your backend).
import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  StreamAgentsFlutter.ensureInitialized();
  runApp(
    MaterialApp(
      theme: ThemeData(extensions: [StreamTheme.light()]),
      darkTheme: ThemeData(brightness: Brightness.dark, extensions: [StreamTheme.dark()]),
      home: const Example(),
    ),
  );
}

class Example extends StatefulWidget {
  const Example({super.key});

  @override
  State<Example> createState() => _ExampleState();
}

class _ExampleState extends State<Example> {
  late final _agents = StreamAgents(
    apiKey: const String.fromEnvironment('STREAM_API_KEY', defaultValue: 'your_api_key'),
    user: const StreamUser(id: 'demo-caller'),
    token: () async => const String.fromEnvironment('STREAM_TOKEN'),
  );
  late final _session = AgentSessionController.create(createSession: _agents.chat);

  void _openVoice() {
    unawaited(_session.voice.start());
    unawaited(
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute(
              builder: (route) => Scaffold(
                body: Stack(
                  children: [
                    VoiceView(voice: _session.voice, onHangUp: () => Navigator.pop(route)),
                    // While no call is on, there is no button to hang up.
                    VoiceBuilder(
                      controller: _session.voice,
                      builder: (context, call, _) => call.isStarting || call.isJoined
                          ? const SizedBox.shrink()
                          : const SafeArea(child: CloseButton()),
                    ),
                  ],
                ),
              ),
            ),
          )
          .whenComplete(_session.voice.hangUp),
    );
  }

  @override
  void dispose() {
    unawaited(_session.close().whenComplete(_agents.dispose));
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Stream Agents')),
    body: AgentSessionView(
      controller: _session,
      suggestions: const ['Where is order A-1042?'],
      composerTrailingBuilder: (context, _) => IconButton.filled(
        tooltip: VoiceTranslations.of(context).talk,
        onPressed: _openVoice,
        icon: const Icon(Icons.graphic_eq_rounded),
      ),
    ),
  );
}
