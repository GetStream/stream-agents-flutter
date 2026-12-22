// A gallery of OpenUI programs, shown by the package's `OpenUIRenderer`. Each
// action an agent would get is listed below them, and so is each link that
// would open.
//
// The app has one component of its own, `place_card`, which the agent places
// as `PlaceCard` in the Ohrid reply. Its other components there, `TripMap` and
// `CalendarCheck`, aren't the app's, so they are listed as unknown.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamButton;

void main() => runApp(const GalleryApp());

class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  ThemeMode _mode = ThemeMode.system;

  void _toggleMode(Brightness current) {
    setState(() => _mode = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenUI gallery',
      themeMode: _mode,
      theme: ThemeData(brightness: Brightness.light, extensions: [StreamTheme.light()]),
      darkTheme: ThemeData(brightness: Brightness.dark, extensions: [StreamTheme.dark()]),
      home: Builder(
        builder: (context) => _Toggles(
          onToggleMode: () => _toggleMode(Theme.of(context).brightness),
          child: const ExamplesPage(),
        ),
      ),
    );
  }
}

/// One example: its name, and the OpenUI program an agent would write.
class Example {
  Example({required this.name, required this.file, required this.program})
    : missing = _missingOf(program);

  final String name;
  final String file;
  final String program;

  /// The component types the program uses that neither the library nor the
  /// app's own components draw.
  final List<String> missing;

  static final _call = RegExp(r'(?<![@\w])([A-Z]\w*)\(');

  static List<String> _missingOf(String program) {
    // `Action` is a call of the language itself, not a component.
    final known = {...OpenUILibrary.chat.types, PlaceCardComponent.type, 'Action'};
    return {
      for (final match in _call.allMatches(program))
        if (!known.contains(match[1])) match[1]!,
    }.toList()..sort();
  }
}

// `02_analytics.oui` reads as "Analytics".
String _nameOf(String file) {
  final words = file.split('.').first.split('_').skip(1).join(' ');
  return words[0].toUpperCase() + words.substring(1);
}

Future<List<Example>> _loadExamples() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final files = manifest.listAssets().where((path) => path.startsWith('assets/gallery/')).toList()
    ..sort();
  return [
    Example(
      name: 'A weekend in Ohrid',
      file: 'ohrid_prompt_example.oui',
      program: await rootBundle.loadString('assets/ohrid_prompt_example.oui'),
    ),
    for (final path in files)
      Example(
        name: _nameOf(path.split('/').last),
        file: path.split('/').last,
        program: await rootBundle.loadString(path),
      ),
  ];
}

// The app's light-or-dark switch, for every page's app bar.
class _Toggles extends InheritedWidget {
  const _Toggles({required this.onToggleMode, required super.child});

  final VoidCallback onToggleMode;

  static List<Widget> actionsOf(BuildContext context) {
    final toggles = context.getInheritedWidgetOfExactType<_Toggles>()!;
    return [
      IconButton(
        onPressed: toggles.onToggleMode,
        icon: const Icon(Icons.brightness_6),
        tooltip: 'Light or dark',
      ),
    ];
  }

  @override
  bool updateShouldNotify(_Toggles oldWidget) => false;
}

class ExamplesPage extends StatefulWidget {
  const ExamplesPage({super.key});

  @override
  State<ExamplesPage> createState() => _ExamplesPageState();
}

class _ExamplesPageState extends State<ExamplesPage> {
  late final Future<List<Example>> _examples = _loadExamples();

  Future<void> _open(Widget page) async {
    final toggles = context.getInheritedWidgetOfExactType<_Toggles>()!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _Toggles(onToggleMode: toggles.onToggleMode, child: page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return Scaffold(
      backgroundColor: colors.backgroundApp,
      appBar: AppBar(title: const Text('OpenUI gallery'), actions: _Toggles.actionsOf(context)),
      body: FutureBuilder(
        future: _examples,
        builder: (context, snapshot) {
          final examples = snapshot.data;
          if (examples == null) return const Center(child: CircularProgressIndicator());
          return ListView.separated(
            itemCount: examples.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final example = examples[index];
              final missing = example.missing;
              return ListTile(
                title: Text(example.name),
                subtitle: Text(
                  [
                    example.file,
                    if (missing.isNotEmpty) 'unknown: ${missing.join(', ')}',
                  ].join(' · '),
                ),
                onTap: () => _open(ExamplePage(example: example)),
              );
            },
          );
        },
      ),
    );
  }
}

// What a person's actions did, newest last, as lines to show.
class _ActionLog extends ChangeNotifier {
  final lines = <String>[];

  void add(String line) {
    lines.add(line);
    notifyListeners();
  }

  void addAction(AIUIAction action) {
    final json = const JsonEncoder.withIndent('  ').convert(action.json);
    add('Sent “${action.label}”\n$json');
  }

  void addError(OpenUIError error) => add('${error.code}: ${error.message}');

  void clear() {
    lines.clear();
    notifyListeners();
  }
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({super.key, required this.example});

  final Example example;

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  final _log = _ActionLog();
  late final AIUIHost _host = AIUIHost(
    renderers: [OpenUIRenderer(onError: (error, _) => _log.addError(error))],
    components: const [PlaceCardComponent()],
    send: (action) async => _log.addAction(action),
    // The gallery has nowhere to open a link, so it only shows it.
    open: (link) => _log.add('Opened $link'),
  );

  late final List<String> _lines = const LineSplitter().convert(widget.example.program);

  // How many of the program's lines show, and whether they are being written
  // one by one, as an agent streams them.
  late int _shown = _lines.length;
  bool _isStreaming = false;
  Timer? _replay;

  // The pause between two lines of a replay.
  static const _linePause = Duration(milliseconds: 250);

  @override
  void dispose() {
    _replay?.cancel();
    _host.dispose();
    _log.dispose();
    super.dispose();
  }

  void _replayLines() {
    _replay?.cancel();
    _log.clear();
    setState(() {
      _shown = 0;
      _isStreaming = true;
    });
    _replay = Timer.periodic(_linePause, (timer) {
      setState(() {
        _shown += 1;
        _isStreaming = _shown < _lines.length;
      });
      if (!_isStreaming) timer.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final missing = widget.example.missing;
    final document = AIUIPart(
      format: AIUIFormat.openUI,
      isStreaming: _isStreaming,
      content: _lines.take(_shown).join('\n'),
    );
    final view = AIUIView(host: _host, document: document, messageId: widget.example.file);
    return Scaffold(
      backgroundColor: colors.backgroundApp,
      appBar: AppBar(
        title: Text(widget.example.name),
        actions: [
          IconButton(onPressed: _replayLines, icon: const Icon(Icons.replay), tooltip: 'Replay'),
          ..._Toggles.actionsOf(context),
        ],
      ),
      // Not a lazy list: a form scrolled out of view keeps what the person
      // typed in it.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (missing.isNotEmpty) _Note('Unknown components: ${missing.join(', ')}'),
            if (view.canShow) view else const _Note('Nothing to show yet.'),
            ListenableBuilder(
              listenable: _log,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final line in _log.lines) _Note(line)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: context.streamTextTheme.captionDefault.copyWith(
          color: context.streamColorScheme.textSecondary,
        ),
      ),
    );
  }
}

/// What the agent writes for a place: its title and an optional note.
typedef Place = ({String title, String? note});

// A place on a trip, which the agent places as `PlaceCard`, with a button
// that asks the agent about it.
class PlaceCardComponent extends AIUIComponent<Place> {
  const PlaceCardComponent();

  /// The OpenUI type the agent places it by.
  static const type = 'PlaceCard';

  @override
  AIUIComponentDefinition get definition => const AIUIComponentDefinition(
    name: 'place_card',
    description: 'A place to visit, with a short note such as when to go.',
    parameters: [
      AIUIParameter.required('title', AIUIParameterType.string, description: "The place's name."),
      AIUIParameter.optional(
        'note',
        AIUIParameterType.string,
        description: 'A short tip, such as how long to stay.',
      ),
    ],
    events: [
      AIUIComponentEvent(name: 'ask_about', description: 'The person asks about the place.'),
    ],
  );

  @override
  Place readArguments(AIUIArguments arguments) =>
      (title: arguments.string('title'), note: arguments.optional('note', arguments.string));

  @override
  Widget build(BuildContext context, Place place, AIUIComponentContext ui) {
    final colors = context.streamColorScheme;
    final text = context.streamTextTheme;
    final spacing = context.streamSpacing;
    final icons = context.streamIcons;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSurface,
        borderRadius: BorderRadius.all(context.streamRadius.lg),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(spacing.sm, spacing.xs, spacing.xxs, spacing.xs),
        child: Row(
          spacing: spacing.xs,
          children: [
            Icon(icons.location, color: colors.accentPrimary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.title, style: text.bodyEmphasis.copyWith(color: colors.textPrimary)),
                  if (place.note case final note?)
                    Text(note, style: text.captionDefault.copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
            StreamButton.icon(
              onPressed: () => ui.emit(
                'ask_about',
                label: 'Tell me more about ${place.title}',
                payload: {'title': place.title},
              ),
              style: .secondary,
              type: .ghost,
              icon: Icon(icons.messageBubble),
              tooltip: 'Ask about ${place.title}',
            ),
          ],
        ),
      ),
    );
  }
}
