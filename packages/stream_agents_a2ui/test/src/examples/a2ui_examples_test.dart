import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';

// The examples published with A2UI's basic catalog build their surfaces, and
// show them without reporting anything.
void main() {
  final examples = Directory('test/fixtures/upstream_examples').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('all 43 published examples are here', () {
    expect(examples, hasLength(43));
  });

  test('all 43 of them use only the components the catalog draws', () {
    expect(examples.where(_drawsWhole), hasLength(43));
  });

  for (final file in examples) {
    final name = file.uri.pathSegments.last;
    testWidgets('$name shows a root for its surface', (tester) async {
      await pumpSurface(tester, messages: _encoded(file));

      expect(find.byType(AIUIEntrance), findsWidgets);
    });

    testWidgets('$name shows its surfaces without reporting anything', (tester) async {
      final surface = await pumpSurface(tester, messages: _encoded(file));
      await tester.pump();

      expect(surface.errors, isEmpty);
    });
  }

  for (final file in examples.where(_drawsWhole)) {
    final name = file.uri.pathSegments.last;
    testWidgets('$name draws every component', (tester) async {
      await pumpSurface(tester, messages: _encoded(file));

      expect(find.byType(AIUIEntrance), findsNWidgets(_shownComponents(file)));
    });
  }
}

List<Object?> _messages(File file) =>
    (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['messages']! as List<Object?>;

// The component types [file] uses.
Set<String> _types(File file) {
  final types = <String>{};
  void walk(Object? value) {
    if (value case {'id': String _, 'component': final String type}) types.add(type);
    if (value is Map<String, Object?>) value.values.forEach(walk);
    if (value is List<Object?>) value.forEach(walk);
  }

  walk(_messages(file));
  return types;
}

bool _drawsWhole(File file) => A2UICatalog.basic.types.toSet().containsAll(_types(file));

List<String> _encoded(File file) => [for (final message in _messages(file)) jsonEncode(message)];

// How many components the single surface of [file] shows: one for each place
// a component shows from its root down, a template's once for each item of
// its list.
int _shownComponents(File file) {
  final components = <String, Map<String, Object?>>{};
  Object? data = <String, Object?>{};
  for (final message in _messages(file).cast<Map<String, Object?>>()) {
    if (message['createSurface'] case final Map<String, Object?> create) {
      data = create['dataModel'] ?? <String, Object?>{};
      for (final component in (create['components'] as List<Object?>? ?? const [])) {
        components[(component! as Map<String, Object?>)['id']! as String] = component as Map<String, Object?>;
      }
    }
    if (message['updateComponents'] case {'components': final List<Object?> updated}) {
      for (final component in updated.cast<Map<String, Object?>>()) {
        components[component['id']! as String] = component;
      }
    }
    if (message['updateDataModel'] case final Map<String, Object?> update) {
      data = _written(data, _segments(update['path'] as String? ?? '/'), update['value']);
    }
  }

  var count = 0;
  void walk(String id) {
    final component = components[id];
    if (component == null) return;
    count += 1;
    // A modal's content shows in its sheet, once it is opened.
    for (final name in ['child', 'children', 'trigger']) {
      switch (component[name]) {
        case final String child:
          walk(child);
        case final List<Object?> children:
          children.cast<String>().forEach(walk);
        case {'componentId': final String template, 'path': final String path}:
          final items = _read(data, _segments(path));
          final length = switch (items) {
            final List<Object?> list => list.length,
            final Map<String, Object?> map => map.length,
            _ => 0,
          };
          for (var item = 0; item < length; item += 1) {
            walk(template);
          }
      }
    }
    // Only the selected tab, the first, shows its child.
    if (component['tabs'] case [{'child': final String child}, ...]) walk(child);
  }

  walk('root');
  return count;
}

List<String> _segments(String path) => path.split('/').where((segment) => segment.isNotEmpty).toList();

Object? _read(Object? model, List<String> segments) {
  var data = model;
  for (final segment in segments) {
    data = switch (data) {
      final Map<String, Object?> map => map[segment],
      final List<Object?> list => list.elementAtOrNull(int.tryParse(segment) ?? -1),
      _ => null,
    };
  }
  return data;
}

Object? _written(Object? data, List<String> segments, Object? value) {
  if (segments.isEmpty) return value;
  final [segment, ...rest] = segments;
  if (data case final List<Object?> list) {
    final index = int.parse(segment);
    return [...list.take(index), _written(list.elementAtOrNull(index), rest, value), ...list.skip(index + 1)];
  }
  final map = {...?(data as Map<String, Object?>?)};
  map[segment] = _written(map[segment], rest, value);
  return map;
}
