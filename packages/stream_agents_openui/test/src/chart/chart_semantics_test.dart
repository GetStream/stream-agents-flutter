import 'package:flutter_test/flutter_test.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _twoNamed = '["Jan", "Feb"], [Series("A", [3, 5]), Series("B", [2, 4])]';

// What a screen reader is told about a reply of [program].
Future<String> _summaryOf(WidgetTester tester, String program) async {
  await pumpReply(tester, 'root = $program');
  await tester.pumpAndSettle();
  return chartSummary(tester);
}

// The range a line chart of [values] reads out.
Future<String> _range(WidgetTester tester, List<String> values) async {
  final labels = [for (var i = 0; i < values.length; i++) '"$i"'].join(', ');
  final summary = await _summaryOf(tester, 'LineChart([$labels], [Series("A", [${values.join(', ')}])])');
  return summary.substring(summary.indexOf('values '));
}

void main() {
  group('a chart describes itself in one node', () {
    final kinds = {
      'LineChart(["Jan", "Feb", "Mar"], [Series("Sales", [10, 25, 18])])': 'Line chart, 3 points, values 10 to 25',
      'AreaChart(["Jan", "Feb", "Mar"], [Series("Sales", [10, 25, 18])])': 'Area chart, 3 points, values 10 to 25',
      'BarChart(["Mon", "Tue", "Wed", "Thu", "Fri"], [Series("Messages", [8, 24, 12, 19, 15])])':
          'Bar chart, 5 categories, values 8 to 24',
      'PieChart(["Chrome", "Safari", "Firefox", "Edge"], [60, 20, 15, 5])':
          'Pie chart, 4 slices: Chrome, Safari, Firefox, Edge, largest Chrome at 60 percent',
      'HorizontalBarChart(["North", "South"], [Series("Won", [12, 18]), Series("Lost", [5, 3])], "grouped", "Deals")':
          'Horizontal bar chart, Deals on the x axis, 2 series: Won, Lost, 2 categories, values 3 to 18',
      'RadialChart(["Chat", "None", "Refunds", "Video"], [60, 0, -10, 20])':
          'Radial chart, 2 rings: Chat, Video, values 20 to 60',
    };
    for (final MapEntry(key: program, value: summary) in kinds.entries) {
      testWidgets('a ${program.substring(0, program.indexOf('('))}', (tester) async {
        expect(await _summaryOf(tester, program), summary);
      });
    }
  });

  testWidgets('leaves the axis labels out of the semantics tree', (tester) async {
    await pumpReply(tester, 'root = BarChart(["Jan", "Feb"], [Series("Sales", [10, 25])])');

    expect(find.text('Jan'), findsOneWidget);
    expect(find.bySemanticsLabel('Jan'), findsNothing);
  });

  testWidgets('reads the axis labels the program gives', (tester) async {
    expect(
      await _summaryOf(tester, 'LineChart(["Jan", "Feb"], [Series("A", [1, 2])], "linear", "Month", "Revenue")'),
      'Line chart, Month on the x axis, Revenue on the y axis, 2 points, values 1 to 2',
    );
  });

  testWidgets('names a series the data left unnamed', (tester) async {
    expect(
      await _summaryOf(tester, 'LineChart(["Jan"], [Series("", [1]), Series("Named", [2])])'),
      contains('2 series: Series, Named'),
    );
  });

  testWidgets('names at most eight series and counts the rest', (tester) async {
    final series = [for (var i = 0; i < 10; i++) 'Series("S$i", [1])'].join(', ');

    expect(
      await _summaryOf(tester, 'LineChart(["A"], [$series])'),
      contains('10 series: S0, S1, S2, S3, S4, S5, S6, S7, and 2 more'),
    );
  });

  testWidgets('names at most eight pie slices and counts the rest', (tester) async {
    final labels = [for (var i = 0; i < 11; i++) '"P$i"'].join(', ');
    final values = [for (var i = 0; i < 11; i++) 11 - i].join(', ');

    expect(
      await _summaryOf(tester, 'PieChart([$labels], [$values])'),
      startsWith('Pie chart, 11 slices: P0, P1, P2, P3, P4, P5, P6, P7, and 3 more, largest P0'),
    );
  });

  testWidgets('names only the pie slices it draws, numbering an unnamed one', (tester) async {
    expect(
      await _summaryOf(tester, 'PieChart(["A", "Refund", "Zero", "  "], [5, -3, 0, 5])'),
      'Pie chart, 2 slices: A, Slice 4, largest A at 50 percent',
    );
  });

  testWidgets('counts a single anything in the singular', (tester) async {
    expect(await _summaryOf(tester, 'PieChart(["A"], [1])'), 'Pie chart, 1 slice: A, largest A at 100 percent');
    expect(await _summaryOf(tester, 'BarChart(["A"], [Series("A", [1])])'), 'Bar chart, 1 category, values 1 to 1');
    expect(await _summaryOf(tester, 'LineChart(["A"], [Series("A", [1])])'), 'Line chart, 1 point, values 1 to 1');
  });

  group('stacked bars', () {
    testWidgets('read by their stack totals, as the axis shows them', (tester) async {
      final grouped = await _summaryOf(tester, 'BarChart($_twoNamed)');
      final stacked = await _summaryOf(tester, 'BarChart($_twoNamed, "stacked")');
      final horizontal = await _summaryOf(tester, 'HorizontalBarChart($_twoNamed, "stacked")');

      // Jan stacks 3 + 2, Feb 5 + 4.
      expect(stacked, grouped.replaceFirst('values 2 to 5', 'values 5 to 9'));
      expect(horizontal, contains('values 5 to 9'));
    });

    testWidgets('read by position when a category repeats, as the bars are drawn', (tester) async {
      // Two bars, 3 + 1 and 5 + 2, not one Jan stack of 11.
      expect(
        await _summaryOf(tester, 'BarChart(["Jan", "Jan"], [Series("A", [3, 5]), Series("B", [1, 2])], "stacked")'),
        contains('values 4 to 7'),
      );
    });

    testWidgets('read with mixed signs to the ends of each side', (tester) async {
      // Jan reaches 3 and -2, Feb -5; the value that isn't finite is left out.
      expect(
        await _summaryOf(
          tester,
          'BarChart(["Jan", "Feb", "Mar"], [Series("A", [3, -1]), Series("B", [-2, -4, 1e308 * 10])], "stacked")',
        ),
        contains('values -5 to 3'),
      );
    });
  });

  testWidgets('reads a natural line like a straight one', (tester) async {
    final linear = await _summaryOf(tester, 'LineChart($_twoNamed)');

    expect(await _summaryOf(tester, 'LineChart($_twoNamed, "natural")'), linear);
  });

  testWidgets('reads a donut and a semicircle like a pie', (tester) async {
    const parts = '["Chat", "Video"], [3, 1]';
    final pie = await _summaryOf(tester, 'PieChart($parts)');

    expect(await _summaryOf(tester, 'PieChart($parts, "donut")'), pie);
    expect(await _summaryOf(tester, 'PieChart($parts, "pie", "semiCircular")'), pie);
  });

  group('number formatting', () {
    testWidgets('reads a whole value without its decimal', (tester) async {
      expect(await _range(tester, ['10', '25']), 'values 10 to 25');
    });

    testWidgets('keeps at most two decimals, trimming a trailing zero', (tester) async {
      expect(await _range(tester, ['3.14159', '2.5']), 'values 2.5 to 3.14');
    });

    testWidgets('drops the decimal point when rounding clears the fraction', (tester) async {
      expect(await _range(tester, ['3.999', '99.999']), 'values 4 to 100');
    });

    testWidgets('reads a sub-hundredth value as zero, not a bare point', (tester) async {
      expect(await _range(tester, ['0.001', '0.5']), 'values 0 to 0.5');
    });

    testWidgets('reads a value that rounds to zero as zero, sign and all', (tester) async {
      for (final tiny in ['-0', '-0.001', '-0.004', '-0.000000001']) {
        expect(await _range(tester, [tiny, '1']), 'values 0 to 1', reason: tiny);
      }
    });

    testWidgets('keeps a negative that survives rounding', (tester) async {
      expect(await _range(tester, ['-0.006', '-2']), 'values -2 to -0.01');
    });
  });
}
