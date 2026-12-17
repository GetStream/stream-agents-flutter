// A page of examples for each component of the basic catalog, and a gallery
// of the examples published with A2UI's basic catalog, all shown by the
// package's `A2UIRenderer`. Each action an agent would get is listed below
// them, and so is each link that would open.
//
// The app has one component of its own, `place_card`, which the agent places
// as `PlaceCard` in the Ohrid reply. Its other components there, `TripMap` and
// `CalendarCheck`, aren't the app's, so they are listed as unknown.

// The SDK's widgets are still built on Material, which Flutter is moving into
// its own package.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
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
  Locale? _locale;

  static const _dutch = Locale('nl', 'NL');

  void _toggleMode(Brightness current) {
    setState(() => _mode = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
  }

  void _toggleLocale(Locale current) {
    setState(() => _locale = current == _dutch ? const Locale('en') : _dutch);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'A2UI gallery',
      themeMode: _mode,
      locale: _locale,
      theme: ThemeData(brightness: Brightness.light, extensions: [StreamTheme.light()]),
      darkTheme: ThemeData(brightness: Brightness.dark, extensions: [StreamTheme.dark()]),
      // A2UI's labels come from its own delegate; an app that translates the
      // SDK's other texts registers AITranslationsDelegate next to it, with
      // keys of the same form. English needs no entry: a locale with no entry
      // falls back to the defaults.
      localizationsDelegates: const [
        A2UITranslationsDelegate({'nl-NL': DutchA2UITranslations()}),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), _dutch],
      home: Builder(
        builder: (context) => _Toggles(
          onToggleMode: () => _toggleMode(Theme.of(context).brightness),
          onToggleLocale: () => _toggleLocale(Localizations.localeOf(context)),
          child: const ExamplesPage(),
        ),
      ),
    );
  }
}

/// The labels of the gallery's A2UI components in Dutch.
class DutchA2UITranslations implements A2UITranslations {
  /// Creates the Dutch labels.
  const DutchA2UITranslations();

  @override
  String get playMedia => 'Afspelen';

  @override
  String get pauseMedia => 'Pauzeren';
}

/// One example: its name, and the A2UI messages an agent would write.
class Example {
  Example({
    required this.name,
    required this.file,
    required this.messages,
    this.description,
    this.isComponent = false,
  }) : missing = _missingOf(messages);

  final String name;
  final String file;
  final List<String> messages;

  /// What the example shows, for the examples of one component.
  final String? description;

  /// Whether this is the example of one component of the basic catalog.
  final bool isComponent;

  /// The component types the example uses that neither the catalog nor the
  /// app's own components draw.
  final List<String> missing;

  static List<String> _missingOf(List<String> messages) {
    final types = <String>{};
    void walk(Object? value) {
      if (value case {'id': String _, 'component': final String type}) types.add(type);
      if (value is Map) value.values.forEach(walk);
      if (value is List) value.forEach(walk);
    }

    messages.map(jsonDecode).forEach(walk);
    return [
      for (final type in types)
        if (A2UICatalog.basic[type] == null && type != PlaceCardComponent.type) type,
    ]..sort();
  }
}

Future<List<Example>> _loadExamples() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final files = manifest.listAssets().where((path) => path.startsWith('assets/examples/')).toList()
    ..sort();
  final components =
      manifest.listAssets().where((path) => path.startsWith('assets/components/')).toList()..sort();
  final ohrid = await rootBundle.loadString('assets/ohrid_prompt_example.jsonl');
  final examples = <Example>[
    Example(
      name: 'A weekend in Ohrid',
      file: 'ohrid_prompt_example.jsonl',
      messages: [
        for (final line in const LineSplitter().convert(ohrid))
          if (line.trim().isNotEmpty) line,
      ],
    ),
  ];
  for (final path in [
    ...files,
    'assets/media_example.json',
    'assets/link_example.json',
    ...components,
  ]) {
    final json = jsonDecode(await rootBundle.loadString(path)) as Map<String, Object?>;
    examples.add(
      Example(
        name: json['name']! as String,
        file: path.split('/').last,
        messages: [for (final message in json['messages']! as List<Object?>) jsonEncode(message)],
        description: json['description'] as String?,
        isComponent: path.startsWith('assets/components/'),
      ),
    );
  }
  return examples;
}

// The app's light-or-dark and language switches, for every page's app bar.
class _Toggles extends InheritedWidget {
  const _Toggles({required this.onToggleMode, required this.onToggleLocale, required super.child});

  final VoidCallback onToggleMode;
  final VoidCallback onToggleLocale;

  static List<Widget> actionsOf(BuildContext context) {
    final toggles = context.getInheritedWidgetOfExactType<_Toggles>()!;
    return [
      IconButton(
        onPressed: toggles.onToggleLocale,
        icon: const Icon(Icons.translate),
        tooltip: 'English or Dutch',
      ),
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

  void _open(Widget page) {
    final toggles = context.getInheritedWidgetOfExactType<_Toggles>()!;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _Toggles(
          onToggleMode: toggles.onToggleMode,
          onToggleLocale: toggles.onToggleLocale,
          child: page,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return Scaffold(
      backgroundColor: colors.backgroundApp,
      appBar: AppBar(title: const Text('A2UI gallery'), actions: _Toggles.actionsOf(context)),
      body: FutureBuilder(
        future: _examples,
        builder: (context, snapshot) {
          final examples = snapshot.data;
          if (examples == null) return const Center(child: CircularProgressIndicator());
          final components = [
            for (final example in examples)
              if (example.isComponent) example,
          ];
          final published = [
            for (final example in examples)
              if (!example.isComponent) example,
          ];
          // Each component's examples, then the published ones.
          final rows = <Object>[
            const _Header('Components'),
            ...components,
            const _Header('Examples'),
            ...published,
          ];
          return ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final row = rows[index];
              if (row is _Header) return _SectionHeader(row.title);
              row as Example;
              final missing = row.missing;
              return ListTile(
                title: Text(row.name),
                subtitle: Text(
                  [
                    row.description ?? row.file,
                    if (missing.isNotEmpty) 'unknown: ${missing.join(', ')}',
                  ].join(' · '),
                ),
                onTap: () => _open(ExamplePage(example: row)),
              );
            },
          );
        },
      ),
    );
  }
}

class _Header {
  const _Header(this.title);

  final String title;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: context.streamTextTheme.headingSm.copyWith(
          color: context.streamColorScheme.textPrimary,
        ),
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

  void addError(A2UIError error) => add('${error.code}: ${error.message}');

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
    renderers: [A2UIRenderer(onError: (error, _) => _log.addError(error))],
    components: const [PlaceCardComponent()],
    send: (action) async => _log.addAction(action),
    // The gallery has nowhere to open a link, so it only shows it.
    open: (link) => _log.add('Opened $link'),
  );

  // How many of the example's messages show, and whether they are being
  // written one by one, as an agent streams them.
  late int _shown = widget.example.messages.length;
  bool _isStreaming = false;
  Timer? _replay;

  // The pause between two messages of a replay.
  static const _messagePause = Duration(milliseconds: 600);

  @override
  void dispose() {
    _replay?.cancel();
    _host.dispose();
    _log.dispose();
    super.dispose();
  }

  void _replayMessages() {
    _replay?.cancel();
    _log.clear();
    setState(() {
      _shown = 0;
      _isStreaming = true;
    });
    _replay = Timer.periodic(_messagePause, (timer) {
      setState(() {
        _shown += 1;
        _isStreaming = _shown < widget.example.messages.length;
      });
      if (!_isStreaming) timer.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final missing = widget.example.missing;
    final document = AIUIPart(
      format: AIUIFormat.a2ui,
      version: A2UIRenderer.version,
      isStreaming: _isStreaming,
      content: widget.example.messages.take(_shown).join('\n'),
    );
    final view = AIUIView(host: _host, document: document, messageId: widget.example.file);
    return Scaffold(
      backgroundColor: colors.backgroundApp,
      appBar: AppBar(
        title: Text(widget.example.name),
        actions: [
          IconButton(onPressed: _replayMessages, icon: const Icon(Icons.replay), tooltip: 'Replay'),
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
            if (view.canShow) view else const _Note('No surface yet.'),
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

  /// The A2UI type the agent places it by.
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
