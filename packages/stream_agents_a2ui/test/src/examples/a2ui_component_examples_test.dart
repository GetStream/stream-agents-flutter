import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';

// The gallery's component examples, `example/assets/components/<name>.json`
// (every component has one: see `a2ui_docs_test.dart`), build their
// surfaces and show them. A few of them show an edge case on purpose, so
// what they report is listed here: nothing else may be reported.
void main() {
  final files = Directory('example/assets/components').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final name = _fileName(file);

    testWidgets('$name shows its surfaces and reports only what it shows on purpose', (tester) async {
      final errors = <A2UIError>[];
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

      expect(json['name'], isA<String>());
      expect(json['description'], isA<String>());
      final surfaces = _messagesBySurface(json['messages']! as List<Object?>);

      expect(surfaces, isNotEmpty);
      // The page shows its own component.
      expect(_types(json), contains(_typeOf(name)), reason: name);
      for (final MapEntry(key: surfaceId, value: messages) in surfaces.entries) {
        final surface = await pumpSurface(tester, messages: messages);
        await tester.pump();
        expect(find.byType(AIUIEntrance), findsWidgets, reason: surfaceId);
        errors.addAll(surface.errors);
      }

      expect([for (final error in errors) _reported(error)], unorderedEquals(_expectedReports[name] ?? const []));
    });
  }
}

// What an example reports because it shows an edge case on purpose: the
// component and the problem.
const _expectedReports = <String, List<String>>{
  'check_box': ["Component 'c' of type 'CheckBox': Its 'value' isn't bound to the data model, so it can't be changed."],
  'image': ["Component 'h' of type 'Image': The Image URL 'not a url' is not loaded: it is not a URL with a scheme."],
  'slider': ["Component 's' of type 'Slider': Its 'value' isn't bound to the data model, so it can't be changed."],
  'text_field': [
    "Component 'u' of type 'TextField': Its 'value' isn't bound to the data model, so it can't be changed.",
  ],
};

// The component types the example's messages use.
Set<String> _types(Map<String, Object?> json) {
  final types = <String>{};
  void walk(Object? value) {
    if (value case {'id': String _, 'component': final String type}) types.add(type);
    if (value is Map<String, Object?>) value.values.forEach(walk);
    if (value is List<Object?>) value.forEach(walk);
  }

  walk(json['messages']);
  return types;
}

// `audio_player` as `AudioPlayer`.
String _typeOf(String name) => A2UICatalog.basic.types.singleWhere((type) => _snake(type) == name);

String _snake(String type) {
  return type.replaceAllMapped(RegExp('(?<!^)[A-Z]'), (match) => '_${match[0]}').toLowerCase();
}

// The messages of each surface the agent [messages] write, by the surface's
// id, in the order the surfaces are created.
Map<String, List<String>> _messagesBySurface(List<Object?> messages) {
  final surfaces = <String, List<String>>{};
  for (final message in messages.cast<Map<String, Object?>>()) {
    final body = message.values.whereType<Map<String, Object?>>().single;
    surfaces.putIfAbsent(body['surfaceId']! as String, () => []).add(jsonEncode(message));
  }
  return surfaces;
}

String _reported(A2UIError error) => error.message;

String _fileName(File file) => file.uri.pathSegments.last.replaceFirst('.json', '');
