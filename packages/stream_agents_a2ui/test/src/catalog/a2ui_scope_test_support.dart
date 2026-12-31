import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

// [catalog] with the builder of [type] replaced by one that calls [read] with
// its scope and draws nothing.
A2UICatalog recording(
  String type,
  void Function(A2UIComponentScope scope) read, {
  A2UICatalog catalog = A2UICatalog.basic,
}) {
  return catalog.replacing(type, (context, scope) {
    read(scope);
    return const SizedBox();
  });
}

// What [read] reads of the root component of [type] among [components], on a
// surface with [data].
Future<T> readComponent<T>(
  WidgetTester tester,
  String type,
  List<Map<String, Object?>> components,
  T Function(A2UIComponentScope scope) read, {
  Map<String, Object?> data = const {},
  A2UICatalog catalog = A2UICatalog.basic,
}) async {
  late T result;
  await pumpSurface(
    tester,
    components: components,
    data: data,
    catalog: recording(type, (scope) => result = read(scope), catalog: catalog),
  );
  return result;
}
