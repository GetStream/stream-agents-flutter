import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/src/catalog/a2ui_theme.dart';

// A value for each field of A2UIThemeData, and one that differs from it.
final _fields =
    <
      ({
        String name,
        A2UIThemeData Function() one,
        A2UIThemeData Function() other,
        Object? Function(A2UIThemeData) read,
      })
    >[
      (
        name: 'accent',
        one: () => const A2UIThemeData(accent: _a),
        other: () => const A2UIThemeData(accent: _b),
        read: (t) => t.accent,
      ),
      (
        name: 'onAccent',
        one: () => const A2UIThemeData(onAccent: _a),
        other: () => const A2UIThemeData(onAccent: _b),
        read: (t) => t.onAccent,
      ),
      (
        name: 'text',
        one: () => const A2UIThemeData(text: _a),
        other: () => const A2UIThemeData(text: _b),
        read: (t) => t.text,
      ),
      (
        name: 'secondaryText',
        one: () => const A2UIThemeData(secondaryText: _a),
        other: () => const A2UIThemeData(secondaryText: _b),
        read: (t) => t.secondaryText,
      ),
      (
        name: 'surface',
        one: () => const A2UIThemeData(surface: _a),
        other: () => const A2UIThemeData(surface: _b),
        read: (t) => t.surface,
      ),
      (
        name: 'subtleSurface',
        one: () => const A2UIThemeData(subtleSurface: _a),
        other: () => const A2UIThemeData(subtleSurface: _b),
        read: (t) => t.subtleSurface,
      ),
      (
        name: 'border',
        one: () => const A2UIThemeData(border: _a),
        other: () => const A2UIThemeData(border: _b),
        read: (t) => t.border,
      ),
      (
        name: 'error',
        one: () => const A2UIThemeData(error: _a),
        other: () => const A2UIThemeData(error: _b),
        read: (t) => t.error,
      ),
      (
        name: 'warning',
        one: () => const A2UIThemeData(warning: _a),
        other: () => const A2UIThemeData(warning: _b),
        read: (t) => t.warning,
      ),
      (
        name: 'body',
        one: () => const A2UIThemeData(body: _small),
        other: () => const A2UIThemeData(body: _large),
        read: (t) => t.body,
      ),
      (
        name: 'caption',
        one: () => const A2UIThemeData(caption: _small),
        other: () => const A2UIThemeData(caption: _large),
        read: (t) => t.caption,
      ),
      (
        name: 'label',
        one: () => const A2UIThemeData(label: _small),
        other: () => const A2UIThemeData(label: _large),
        read: (t) => t.label,
      ),
      (
        name: 'headings',
        one: () => const A2UIThemeData(headings: [_small]),
        other: () => const A2UIThemeData(headings: [_large]),
        read: (t) => t.headings,
      ),
      (
        name: 'cornerRadius',
        one: () => const A2UIThemeData(cornerRadius: 2),
        other: () => const A2UIThemeData(cornerRadius: 4),
        read: (t) => t.cornerRadius,
      ),
      (
        name: 'buttonCornerRadius',
        one: () => const A2UIThemeData(buttonCornerRadius: 2),
        other: () => const A2UIThemeData(buttonCornerRadius: 4),
        read: (t) => t.buttonCornerRadius,
      ),
      (
        name: 'controlCornerRadius',
        one: () => const A2UIThemeData(controlCornerRadius: 2),
        other: () => const A2UIThemeData(controlCornerRadius: 4),
        read: (t) => t.controlCornerRadius,
      ),
    ];

const _a = Color(0xFF000000);
const _b = Color(0xFFFFFFFF);
const _small = TextStyle(fontSize: 10);
const _large = TextStyle(fontSize: 20);

void main() {
  for (final field in _fields) {
    test('merge takes the ${field.name} the other theme sets', () {
      expect(field.read(field.one().merge(field.other())), field.read(field.other()));
    });

    test("merge keeps the ${field.name} when the other theme doesn't set it", () {
      expect(field.read(field.one().merge(const A2UIThemeData())), field.read(field.one()));
    });

    test('copyWith of nothing keeps the ${field.name}', () {
      expect(field.read(field.one().copyWith() as A2UIThemeData), field.read(field.one()));
    });

    test('themes with another ${field.name} are not equal', () {
      expect(field.one(), isNot(field.other()));
    });

    test('lerp switches the ${field.name} only one theme sets at the midpoint', () {
      const empty = A2UIThemeData();
      expect(field.read(_lerp(field.one(), empty, 0.4)), field.read(field.one()));
      expect(field.read(_lerp(field.one(), empty, 0.6)), isNull);
    });

    test('themes with another ${field.name} have another hash code', () {
      expect(field.one().hashCode, isNot(field.other().hashCode));
    });
  }

  test('merge with null is the theme itself', () {
    const theme = A2UIThemeData(accent: _a);

    expect(theme.merge(null), same(theme));
  });

  test('an empty theme sets nothing', () {
    expect(const A2UIThemeData(), const A2UIThemeData());
  });

  test('lerp blends colors both themes set', () {
    final blended = _lerp(const A2UIThemeData(accent: _a), const A2UIThemeData(accent: _b), 0.5);

    expect(blended.accent, Color.lerp(_a, _b, 0.5));
  });

  test('lerp blends heading lists of the same length style by style', () {
    final blended = _lerp(
      const A2UIThemeData(headings: [_small]),
      const A2UIThemeData(headings: [_large]),
      0.5,
    );

    expect(blended.headings!.single.fontSize, 15);
  });

  test('themes with equal heading lists in different list objects are equal and hash alike', () {
    final one = A2UIThemeData(headings: List.of(const [_small]));
    final other = A2UIThemeData(headings: List.of(const [_small]));

    expect(one, other);
    expect(one.hashCode, other.hashCode);
  });

  test('lerp blends radii both themes set', () {
    final blended = _lerp(const A2UIThemeData(cornerRadius: 2), const A2UIThemeData(cornerRadius: 4), 0.5);

    expect(blended.cornerRadius, 3);
  });

  testWidgets('of gives an empty theme with no A2UITheme above', (tester) async {
    late A2UIThemeData read;
    await tester.pumpWidget(Builder(builder: (context) => _read(context, (theme) => read = theme)));

    expect(read, const A2UIThemeData());
  });

  testWidgets('of gives the nearest A2UITheme', (tester) async {
    late A2UIThemeData read;
    await tester.pumpWidget(
      A2UITheme(
        data: const A2UIThemeData(accent: _a),
        child: A2UITheme(
          data: const A2UIThemeData(cornerRadius: 4),
          child: Builder(builder: (context) => _read(context, (theme) => read = theme)),
        ),
      ),
    );

    expect(read, const A2UIThemeData(cornerRadius: 4));
  });

  testWidgets("of lays the nearest A2UITheme over the theme registered on the app's Theme", (tester) async {
    late A2UIThemeData read;
    await tester.pumpWidget(
      Theme(
        data: ThemeData(extensions: const [A2UIThemeData(accent: _a, cornerRadius: 2)]),
        child: A2UITheme(
          data: const A2UIThemeData(cornerRadius: 4),
          child: Builder(builder: (context) => _read(context, (theme) => read = theme)),
        ),
      ),
    );

    expect(read, const A2UIThemeData(accent: _a, cornerRadius: 4));
  });

  testWidgets('merge layers over the enclosing A2UITheme', (tester) async {
    late A2UIThemeData read;
    await tester.pumpWidget(
      A2UITheme(
        data: const A2UIThemeData(accent: _a),
        child: A2UITheme.merge(
          data: const A2UIThemeData(cornerRadius: 4),
          child: Builder(builder: (context) => _read(context, (theme) => read = theme)),
        ),
      ),
    );

    expect(read, const A2UIThemeData(accent: _a, cornerRadius: 4));
  });
}

A2UIThemeData _lerp(A2UIThemeData a, A2UIThemeData b, double t) => a.lerp(b, t);

Widget _read(BuildContext context, void Function(A2UIThemeData theme) onRead) {
  onRead(A2UITheme.of(context));
  return const SizedBox();
}
