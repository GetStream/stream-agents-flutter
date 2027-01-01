import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';

import 'showcase.dart';

const _controlUrl = String.fromEnvironment('PICCOLO_SHOWCASE_CONTROL_URL');

void main() => runApp(const ExampleApp());

/// Joins the call of the showcase SFU in `examples/showcase` of GetStream/PiccoloRTC.
class ExampleApp extends StatelessWidget {
  /// Creates the app.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Piccolo',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF005FFF)),
    home: const CallScreen(),
  );
}

/// The one screen: where to join, the call's controls, who is in it and what happened.
class CallScreen extends StatefulWidget {
  /// Creates the screen.
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  // An Android emulator reaches the computer it runs on at 10.0.2.2.
  final _control = TextEditingController(
    text: _controlUrl.isNotEmpty
        ? _controlUrl
        : 'http://${Platform.isAndroid ? '10.0.2.2' : '127.0.0.1'}:14545',
  );
  final _log = <String>[];
  final _pings = <int, Stopwatch>{};

  PiccoloCall? _call;
  PiccoloCallState? _state;
  AudioLevels _levels = AudioLevels.zero;
  bool _busy = false;
  int _pingSeq = 0;

  @override
  void dispose() {
    unawaited(_call?.leave());
    _control.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() => _busy = true);
    final showcase = Showcase(_control.text.trim());
    try {
      final status = await showcase.status();
      final call = PiccoloCall(
        PiccoloCallConfig(
          url: status.nodes.first,
          callCid: status.callCid,
          auth: PiccoloAuth.json({
            'user_id': 'flutter-${Platform.operatingSystem}',
            'name': 'Flutter (${Platform.operatingSystem})',
          }),
          caPem: await showcase.caPem(),
          // The showcase moves calls between its nodes, which listen on different ports.
          allowCrossHostMigrate: true,
        ),
      );
      // Leaving ends the streams, and with them these subscriptions.
      call.states.listen((state) => setState(() => _state = state));
      call.events.listen(_onEvent);
      call.audio.levels.listen((levels) => setState(() => _levels = levels));
      setState(() {
        _call = call;
        _state = call.state;
      });
      _add('Joining ${status.nodes.first}');
      if (Platform.isAndroid && !await PiccoloCall.requestMicrophonePermission()) {
        _add('No microphone: listening only');
      }
      await call.join();
    } on Object catch (error) {
      _add('Join failed: $error');
      await _call?.leave();
      _left();
    } finally {
      showcase.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    setState(() => _busy = true);
    await _call?.leave();
    _left();
  }

  void _left() {
    _pings.clear();
    if (!mounted) return;
    setState(() {
      _call = null;
      _state = null;
      _levels = AudioLevels.zero;
      _busy = false;
    });
  }

  void _onEvent(CallEvent event) {
    if (event case CustomEvent(name: 'metrics.pong', :final data)) {
      final seq = (jsonDecode(utf8.decode(data)) as Map<String, Object?>)['seq'];
      final sent = _pings.remove(seq);
      if (sent != null) _add('Pong $seq after ${sent.elapsedMilliseconds} ms');
    } else if (event case CustomEvent(name: 'call.telemetry') || CallStateEvent()) {
      // Twice a second, and the screen shows what they say.
    } else {
      _add('$event');
    }
  }

  Future<void> _ping() async {
    final seq = ++_pingSeq;
    _pings[seq] = Stopwatch()..start();
    await _call?.sendJson('metrics.ping', {'seq': seq});
  }

  void _add(String line) {
    if (!mounted) return;
    final now = DateTime.now().toIso8601String().substring(11, 23);
    setState(() => _log.insert(0, '$now  $line'));
  }

  @override
  Widget build(BuildContext context) {
    final call = _call;
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('Piccolo showcase')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextField(
                key: const Key('control'),
                controller: _control,
                enabled: call == null,
                decoration: const InputDecoration(labelText: 'Showcase control URL'),
              ),
              FilledButton(
                key: const Key('join'),
                onPressed: _busy ? null : (call == null ? _join : _leave),
                child: Text(call == null ? 'Join' : 'Leave'),
              ),
              if (call != null && state != null) ...[
                Text(
                  key: const Key('status'),
                  '${state.connection.name}'
                  '${state.transport == null ? '' : ' over ${state.transport!.name}'}'
                  ', generation ${state.generation}, ${state.stats.quality.name}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      key: const Key('microphone'),
                      label: const Text('Microphone'),
                      selected: !state.audio.isMuted,
                      onSelected: (on) => call.audio.setMuted(muted: !on),
                    ),
                    FilterChip(
                      key: const Key('speaker'),
                      label: const Text('Speaker'),
                      selected: !state.audio.isOutputMuted,
                      onSelected: (on) => call.audio.setOutputMuted(muted: !on),
                    ),
                    ActionChip(key: const Key('ping'), label: const Text('Ping'), onPressed: _ping),
                  ],
                ),
                _Level(label: 'In', value: _levels.rx),
                _Level(label: 'Out', value: _levels.tx),
                for (final participant in state.participants)
                  Text(
                    '${participant.metadata?.name ?? participant.userId}'
                    '${participant.sessionId == state.sessionId ? ' (you)' : ''}',
                  ),
              ],
              const Divider(),
              Expanded(
                child: ListView(
                  key: const Key('log'),
                  children: [
                    for (final line in _log) Text(line, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Level extends StatelessWidget {
  const _Level({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      SizedBox(width: 32, child: Text(label)),
      // A voice is far below full scale, so the bar shows four times the level.
      Expanded(child: LinearProgressIndicator(value: (value * 4).clamp(0, 1).toDouble())),
    ],
  );
}
