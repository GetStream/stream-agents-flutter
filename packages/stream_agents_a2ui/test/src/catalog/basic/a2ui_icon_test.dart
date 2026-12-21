import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../a2ui_test_app.dart';

void main() {
  testWidgets("each of the basic catalog's 59 names shows an icon of its own", (tester) async {
    final names = _catalogIconNames();

    await _pumpIcons(tester, names);

    final icons = {for (final name in names) name: _iconOf(tester, name)};
    expect((count: names.length, distinct: icons.values.toSet().length), (count: 59, distinct: 59));
  });

  testWidgets('no catalog name shows the help icon of an unknown name, except help itself', (tester) async {
    final names = _catalogIconNames();

    await _pumpIcons(tester, names);

    final helpless = [
      for (final name in names)
        if (_iconOf(tester, name) == Icons.help_rounded && name != 'help') name,
    ];
    expect(helpless, isEmpty);
  });

  testWidgets('an icon shows the icon of its name', (tester) async {
    await _pumpIcon(tester, 'star');

    expect(tester.widget<Icon>(find.byType(Icon)).icon, Icons.star_rounded);
  });

  testWidgets('a name the catalog does not have shows the help icon', (tester) async {
    await _pumpIcon(tester, 'unicorn');

    expect(tester.widget<Icon>(find.byType(Icon)).icon, Icons.help_rounded);
  });

  testWidgets('an icon is 24 wide', (tester) async {
    await _pumpIcon(tester, 'star');

    expect(tester.getSize(find.byType(Icon)), const Size.square(24));
  });

  testWidgets('an icon is in the text color', (tester) async {
    await _pumpIcon(tester, 'star');

    expect(_iconColor(tester), lightColors.textPrimary);
  });

  testWidgets("an icon's name is its label", (tester) async {
    await _pumpIcon(tester, 'star');

    expect(tester.widget<Icon>(find.byType(Icon)).semanticLabel, 'star');
  });

  testWidgets('an icon bound to the data model shows the icon of its value', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Icon',
          'name': {'@path': '/icon'},
        },
      ],
      data: {'icon': 'home'},
    );

    expect(tester.widget<Icon>(find.byType(Icon)).icon, Icons.home_rounded);
  });

  testWidgets('a name bound to data that is not there shows the help icon', (tester) async {
    await _pumpBoundIcon(tester, data: {});

    expect(tester.widget<Icon>(find.byType(Icon)).icon, Icons.help_rounded);
  });

  testWidgets('a name bound to data that is not text is not the label', (tester) async {
    await _pumpBoundIcon(tester, data: {'icon': 7});

    expect(tester.widget<Icon>(find.byType(Icon)).semanticLabel, isNull);
  });

  testWidgets('an SVG path is drawn as a picture', (tester) async {
    await _pumpPath(tester, 'M6 6h12v12H6z');

    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('an SVG path is 24 wide', (tester) async {
    await _pumpPath(tester, 'M6 6h12v12H6z');

    expect(tester.getSize(find.byType(SvgPicture)), const Size.square(24));
  });

  testWidgets('an SVG path is in the text color', (tester) async {
    await _pumpPath(tester, 'M6 6h12v12H6z');

    expect(
      tester.widget<SvgPicture>(find.byType(SvgPicture)).colorFilter,
      ColorFilter.mode(lightColors.textPrimary, BlendMode.srcIn),
    );
  });

  testWidgets('a quote in a path stays inside the path', (tester) async {
    await _pumpPath(tester, 'M6 6h12" fill="red');

    expect(_svgOf(tester), contains('d="M6 6h12&quot; fill=&quot;red"'));
  });

  testWidgets('angle brackets in a path add no element to the picture', (tester) async {
    await _pumpPath(tester, 'M6 6"/><circle r="9');

    expect(_svgOf(tester), isNot(contains('<circle')));
  });

  testWidgets('an ampersand in a path stays a character', (tester) async {
    await _pumpPath(tester, 'M6&6');

    expect(_svgOf(tester), contains('M6&amp;6'));
  });

  testWidgets('a path that cannot be drawn shows the help icon', (tester) async {
    await _pumpPath(tester, '<not a path>');
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.help_rounded), findsOneWidget);
  });
}

// Shows an icon of [name] in a row, where it keeps its own width.
Future<void> _pumpIcon(WidgetTester tester, String name) async {
  await pumpSurface(tester, components: _inRow({'id': 'icon', 'component': 'Icon', 'name': name}));
}

// Shows an icon whose name is bound to `/icon` in [data].
Future<void> _pumpBoundIcon(WidgetTester tester, {required Map<String, Object?> data}) async {
  await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Icon',
        'name': {'@path': '/icon'},
      },
    ],
    data: data,
  );
}

// Shows an icon drawn from [path] in a row, where it keeps its own width.
Future<void> _pumpPath(WidgetTester tester, String path) async {
  await pumpSurface(
    tester,
    components: _inRow({
      'id': 'icon',
      'component': 'Icon',
      'name': {'svgPath': path},
    }),
  );
}

// A root row of [child].
List<Map<String, Object?>> _inRow(Map<String, Object?> child) => [
  {
    'id': 'root',
    'component': 'Row',
    'children': [child['id']],
  },
  child,
];

// Shows a column of an icon of each of [names].
Future<void> _pumpIcons(WidgetTester tester, Iterable<String> names) async {
  await pumpSurface(
    tester,
    components: inColumn([
      for (final name in names) {'id': name, 'component': 'Icon', 'name': name},
    ]),
  );
}

// The icon the icon labeled [name] shows.
IconData? _iconOf(WidgetTester tester, String name) =>
    tester.widget<Icon>(find.byWidgetPredicate((widget) => widget is Icon && widget.semanticLabel == name)).icon;

// The SVG document the picture of a path is drawn from.
String _svgOf(WidgetTester tester) =>
    (tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader as SvgStringLoader).provideSvg(null);

Color? _iconColor(WidgetTester tester) {
  final element = tester.element(find.byType(Icon));
  return (element.widget as Icon).color ?? IconTheme.of(element).color;
}

// The icon names the basic catalog lists, as vendored with the conformance
// suites in the workspace's `stream_agents_a2ui_conformance` package.
Set<String> _catalogIconNames() {
  final catalog = jsonDecode(
    File('../stream_agents_a2ui_conformance/test/upstream/catalogs/basic/v1/catalog.json').readAsStringSync(),
  );
  final name = (catalog as Map<String, Object?>)['components']! as Map<String, Object?>;
  final icon = (name['Icon']! as Map<String, Object?>)['properties']! as Map<String, Object?>;
  final oneOf = (icon['name']! as Map<String, Object?>)['oneOf']! as List<Object?>;
  final names = (oneOf.first! as Map<String, Object?>)['enum']! as List<Object?>;
  return names.cast<String>().toSet();
}
