import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

final _library = OpenUILibrary.standard;

const _columns = '[{type: "text", key: "name", header: "Name"}]';

final _loading = find.bySemanticsLabel(const DefaultOpenUITranslations().loading);

void main() {
  group('EditableTable', () {
    testWidgets('counts edits from the rows a query delivers after the reply ended', (tester) async {
      final list = TestTool('list', holds: true);
      await pumpReply(
        tester,
        '''
root = Stack([EditableTable("items", $_columns, q.rows)])
q = Query("list", {}, {rows: []})
''',
        library: _library,
        tools: [list],
      );
      await tester.pump();
      await tester.pump();

      list.runs.single.answer.complete(const {
        'rows': [
          {
            'id': '1',
            'values': ['Pen'],
          },
        ],
      });
      await tester.pump();
      await tester.pump();
      expect(find.text('1 change'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Ink');
      await tester.pump();

      expect(find.text('1 change'), findsOneWidget);
    });
  });

  group('Table', () {
    testWidgets('shows placeholder rows while a query loads, before it has any columns', (tester) async {
      await pumpReply(
        tester,
        'root = Stack([Table([])])\nq = Query("list", {}, null)',
        library: _library,
        tools: [TestTool('list', holds: true)],
      );
      await tester.pump();

      expect(_loading, findsOneWidget);
    });

    testWidgets('draws nothing without columns when no query loads', (tester) async {
      await pumpReply(tester, 'root = Stack([Table([])])', library: _library);

      expect(_loading, findsNothing);
    });
  });

  group('ListBlock', () {
    testWidgets('keeps its rows when an image src is not a string', (tester) async {
      await pumpReply(
        tester,
        r'''
root = Stack([ListBlock([ListItem("Paris", null, $img)], "image")])
$img = {src: 5, alt: 7}
''',
        library: _library,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Paris'), findsOneWidget);
    });
  });
}
