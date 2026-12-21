import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../openui_test_reply.dart';

// The design system's theme the components of a reply draw with, under the
// app's [stream] theme with [registered] on it, the renderer's [theme], and
// [around] in an OpenUITheme around the reply when given.
Future<StreamTheme> _inside(
  WidgetTester tester, {
  StreamTheme? stream,
  OpenUIThemeData? registered,
  OpenUIThemeData? theme,
  OpenUIThemeData? around,
}) async {
  late StreamTheme inside;
  final library = OpenUILibrary.chat.replacing('CardHeader', (context, scope) {
    inside = StreamTheme.of(context);
    return const SizedBox();
  });
  final reply = await pumpReply(
    tester,
    'root = Card([CardHeader("t")])',
    library: library,
    theme: theme,
    stream: stream,
    appTheme: registered,
  );
  if (around != null) await _pumpAround(tester, reply, around, stream: stream, registered: registered);
  // A change of the app's theme animates in.
  await tester.pumpAndSettle();
  return inside;
}

// Pumps [reply]'s view again, in an OpenUITheme of [data].
Future<void> _pumpAround(
  WidgetTester tester,
  TestReply reply,
  OpenUIThemeData data, {
  StreamTheme? stream,
  OpenUIThemeData? registered,
}) async {
  final view = reply.view();
  await tester.pumpWidget(
    testApp(
      OpenUITheme(data: data, child: view),
      stream: stream,
      openUI: registered,
    ),
  );
}

// The style [text] is drawn in, merged from the spans around it.
TextStyle _styleOf(WidgetTester tester, String text) {
  final paragraph = tester.widget<RichText>(find.text(text, findRichText: true));
  TextStyle? found;
  void visit(InlineSpan span, TextStyle? parent) {
    final style = parent?.merge(span.style) ?? span.style;
    if (span is TextSpan && span.text == text) found = style;
    if (span is TextSpan) span.children?.forEach((child) => visit(child, style));
  }

  visit(paragraph.text, null);
  return found!;
}

// The design system's theme of the app around the reply.
StreamTheme _outside(WidgetTester tester) => StreamTheme.of(tester.element(find.byType(AIUIView)));

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);

// Every color, size and style of an OpenUIThemeData, by field name.
OpenUIThemeData _all({Color color = _red, double size = 1, TextStyle style = const TextStyle(fontSize: 1)}) {
  return OpenUIThemeData(
    accent: color,
    onAccent: color,
    text: color,
    secondaryText: color,
    tertiaryText: color,
    surface: color,
    sunkenSurface: color,
    subtleFill: color,
    border: color,
    success: color,
    warning: color,
    error: color,
    info: color,
    neutral: color,
    chartPalette: [color],
    xsSpacing: size,
    sSpacing: size,
    mSpacing: size,
    lSpacing: size,
    xlSpacing: size,
    xxlSpacing: size,
    smallCornerRadius: size,
    mediumCornerRadius: size,
    cornerRadius: size,
    pillCornerRadius: size,
    title: style,
    heading: style,
    body: style,
    bodyLarge: style,
    bodySmall: style,
    caption: style,
    code: style,
    metric: style,
  );
}

// [data] with the field [name] replaced by [value], through copyWith.
OpenUIThemeData _with(OpenUIThemeData data, String name, Object value) {
  return switch (name) {
        'accent' => data.copyWith(accent: value as Color),
        'onAccent' => data.copyWith(onAccent: value as Color),
        'text' => data.copyWith(text: value as Color),
        'secondaryText' => data.copyWith(secondaryText: value as Color),
        'tertiaryText' => data.copyWith(tertiaryText: value as Color),
        'surface' => data.copyWith(surface: value as Color),
        'sunkenSurface' => data.copyWith(sunkenSurface: value as Color),
        'subtleFill' => data.copyWith(subtleFill: value as Color),
        'border' => data.copyWith(border: value as Color),
        'success' => data.copyWith(success: value as Color),
        'warning' => data.copyWith(warning: value as Color),
        'error' => data.copyWith(error: value as Color),
        'info' => data.copyWith(info: value as Color),
        'neutral' => data.copyWith(neutral: value as Color),
        'chartPalette' => data.copyWith(chartPalette: value as List<Color>),
        'xsSpacing' => data.copyWith(xsSpacing: value as double),
        'sSpacing' => data.copyWith(sSpacing: value as double),
        'mSpacing' => data.copyWith(mSpacing: value as double),
        'lSpacing' => data.copyWith(lSpacing: value as double),
        'xlSpacing' => data.copyWith(xlSpacing: value as double),
        'xxlSpacing' => data.copyWith(xxlSpacing: value as double),
        'smallCornerRadius' => data.copyWith(smallCornerRadius: value as double),
        'mediumCornerRadius' => data.copyWith(mediumCornerRadius: value as double),
        'cornerRadius' => data.copyWith(cornerRadius: value as double),
        'pillCornerRadius' => data.copyWith(pillCornerRadius: value as double),
        'title' => data.copyWith(title: value as TextStyle),
        'heading' => data.copyWith(heading: value as TextStyle),
        'body' => data.copyWith(body: value as TextStyle),
        'bodyLarge' => data.copyWith(bodyLarge: value as TextStyle),
        'bodySmall' => data.copyWith(bodySmall: value as TextStyle),
        'caption' => data.copyWith(caption: value as TextStyle),
        'code' => data.copyWith(code: value as TextStyle),
        'metric' => data.copyWith(metric: value as TextStyle),
        _ => throw ArgumentError(name),
      }
      as OpenUIThemeData;
}

// The value of the field [name] of [data].
Object? _read(OpenUIThemeData d, String name) => switch (name) {
  'accent' => d.accent,
  'onAccent' => d.onAccent,
  'text' => d.text,
  'secondaryText' => d.secondaryText,
  'tertiaryText' => d.tertiaryText,
  'surface' => d.surface,
  'sunkenSurface' => d.sunkenSurface,
  'subtleFill' => d.subtleFill,
  'border' => d.border,
  'success' => d.success,
  'warning' => d.warning,
  'error' => d.error,
  'info' => d.info,
  'neutral' => d.neutral,
  'chartPalette' => d.chartPalette,
  'xsSpacing' => d.xsSpacing,
  'sSpacing' => d.sSpacing,
  'mSpacing' => d.mSpacing,
  'lSpacing' => d.lSpacing,
  'xlSpacing' => d.xlSpacing,
  'xxlSpacing' => d.xxlSpacing,
  'smallCornerRadius' => d.smallCornerRadius,
  'mediumCornerRadius' => d.mediumCornerRadius,
  'cornerRadius' => d.cornerRadius,
  'pillCornerRadius' => d.pillCornerRadius,
  'title' => d.title,
  'heading' => d.heading,
  'body' => d.body,
  'bodyLarge' => d.bodyLarge,
  'bodySmall' => d.bodySmall,
  'caption' => d.caption,
  'code' => d.code,
  'metric' => d.metric,
  _ => throw ArgumentError(name),
};

const _colorNames = [
  'accent', 'onAccent', 'text', 'secondaryText', 'tertiaryText', 'surface', 'sunkenSurface', 'subtleFill', 'border',
  'success', 'warning', 'error', 'info', 'neutral', //
];
const _sizeNames = [
  'xsSpacing', 'sSpacing', 'mSpacing', 'lSpacing', 'xlSpacing', 'xxlSpacing', 'smallCornerRadius',
  'mediumCornerRadius', 'cornerRadius', 'pillCornerRadius', //
];
const _styleNames = ['title', 'heading', 'body', 'bodyLarge', 'bodySmall', 'caption', 'code', 'metric'];

// A value to replace the field [name] with, different from [_all]'s.
Object _other(String name) {
  if (name == 'chartPalette') return [_blue];
  if (_colorNames.contains(name)) return _blue;
  if (_sizeNames.contains(name)) return 9.0;
  return const TextStyle(fontSize: 9);
}

final _allNames = [..._colorNames, 'chartPalette', ..._sizeNames, ..._styleNames];

void main() {
  for (final (name, stream) in [('light', StreamTheme.light()), ('dark', StreamTheme.dark())]) {
    group('defaults ($name)', () {
      testWidgets('the colors come from the color scheme', (tester) async {
        final c = (await _inside(tester, stream: stream)).colorScheme;
        final colors = _outside(tester).colorScheme;
        expect(c.accentPrimary, colors.accentPrimary);
        expect(c.textOnAccent, colors.textOnAccent);
        expect(c.textPrimary, colors.textPrimary);
        expect(c.textSecondary, colors.textSecondary);
        expect(c.textTertiary, colors.textTertiary);
        expect(c.backgroundSurfaceCard, colors.backgroundSurfaceCard);
        expect(c.backgroundSurface, colors.backgroundSurface);
        expect(c.backgroundSurfaceSubtle, colors.backgroundSurfaceSubtle);
        expect(c.borderDefault, colors.borderDefault);
        expect(c.accentSuccess, colors.accentSuccess);
        expect(c.accentWarning, colors.accentWarning);
        expect(c.accentError, colors.accentError);
        expect(c.accentNeutral, colors.accentNeutral);
      });

      testWidgets('info takes the accent', (tester) async {
        await pumpReply(tester, 'root = Card([TextCallout("info", "T", "D")])', stream: stream);
        await tester.pumpAndSettle();

        final accent = _outside(tester).colorScheme.accentPrimary;
        final boxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).map((box) => box.decoration);
        expect(boxes, contains(isA<BoxDecoration>().having((d) => d.color, 'color', accent.withValues(alpha: 0.08))));
      });

      testWidgets('the text styles come from the text theme, keeping its colors', (tester) async {
        final s = (await _inside(tester, stream: stream)).textTheme;
        final text = _outside(tester).textTheme;
        void same(TextStyle actual, TextStyle token) {
          expect(actual.fontSize, token.fontSize);
          expect(actual.fontWeight, token.fontWeight);
          expect(actual.height, token.height);
          expect(actual.fontFamily, token.fontFamily);
          expect(actual.color, token.color);
        }

        same(s.headingMd, text.headingMd);
        same(s.headingSm, text.headingSm);
        same(s.bodyDefault, text.bodyDefault);
        same(s.captionDefault, text.captionDefault);
        same(s.metadataDefault, text.metadataDefault);
      });

      testWidgets('large text is the medium heading at the body weight', (tester) async {
        await pumpReply(tester, 'root = Card([TextContent("Large", "large")])', stream: stream);
        await tester.pumpAndSettle();

        final text = _outside(tester).textTheme;
        final style = _styleOf(tester, 'Large');
        expect(style.fontSize, text.headingMd.fontSize);
        expect(style.fontWeight, text.bodyDefault.fontWeight);
      });

      testWidgets('a metric is 22 point semibold', (tester) async {
        await pumpReply(tester, 'root = Card([MetricIndicatorInline("42")])', stream: stream);
        await tester.pumpAndSettle();

        final style = tester.widget<Text>(find.text('42')).style!;
        expect((style.fontSize, style.fontWeight), (22, FontWeight.w600));
      });
    });
  }

  testWidgets("each text role draws in its Stream token's size, line height and font, in the component's own color", (
    tester,
  ) async {
    final light = StreamTheme.light();
    TextStyle red(TextStyle token) => token.copyWith(color: _red, fontFamily: 'Tokens');
    final tokens = StreamTextTheme(
      headingMd: red(light.textTheme.headingMd),
      headingSm: red(light.textTheme.headingSm),
      bodyDefault: red(light.textTheme.bodyDefault),
      captionDefault: red(light.textTheme.captionDefault),
      metadataDefault: red(light.textTheme.metadataDefault),
    );
    final stream = StreamTheme(textTheme: tokens);
    await pumpReply(
      tester,
      'root = Card([BoldText("text", "Title", "", "text", "lg"), BoldText("text", "Heading", "", "text", "md"), '
      'Text("text", "Large", "", "text", "lg"), Text("text", "Body", "", "text", "md"), '
      'Text("text", "Small", "", "text", "sm"), Text("text", "Caption", "", "text", "xs")])',
      stream: stream,
    );

    for (final (text, token) in [
      ('Title', tokens.headingMd),
      ('Heading', tokens.headingSm),
      ('Large', tokens.headingMd),
      ('Body', tokens.bodyDefault),
      ('Small', tokens.captionDefault),
      ('Caption', tokens.metadataDefault),
    ]) {
      final style = styleOf(tester, text);
      expect(
        (style.fontSize, style.height, style.fontFamily),
        (token.fontSize, token.height, token.fontFamily),
        reason: text,
      );
      expect(style.color, light.colorScheme.textPrimary, reason: text);
    }
  });

  testWidgets('spacing and radii come from the Stream tokens', (tester) async {
    final stream =
        StreamTheme.light().copyWith(
              spacing: const StreamSpacing(xxs: 1, xs: 2, sm: 3, md: 4, xl: 5, xxl: 6),
              radius: const StreamRadius(
                md: Radius.circular(7),
                lg: Radius.circular(8),
                xl: Radius.circular(9),
                max: Radius.circular(10),
              ),
            )
            as StreamTheme;
    final t = await _inside(tester, stream: stream);

    final spacing = t.spacing;
    expect([spacing.xxs, spacing.xs, spacing.sm, spacing.md, spacing.xl, spacing.xxl], [1, 2, 3, 4, 5, 6]);
    expect(
      [t.radius.md, t.radius.lg, t.radius.xl, t.radius.max],
      [
        for (final r in [7.0, 8.0, 9.0, 10.0]) Radius.circular(r),
      ],
    );
  });

  testWidgets('the renderer theme replaces only what it sets', (tester) async {
    final defaults = await _inside(tester);
    final theme = await _inside(
      tester,
      theme: const OpenUIThemeData(accent: _red, mSpacing: 99, body: TextStyle(fontSize: 31)),
    );

    expect(theme.colorScheme.accentPrimary, _red);
    expect(theme.colorScheme.backgroundSurfaceCard, defaults.colorScheme.backgroundSurfaceCard);
    expect(theme.spacing.sm, 99);
    expect(theme.spacing.md, defaults.spacing.md);
    expect(theme.radius.xl, defaults.radius.xl);
    expect(theme.textTheme.bodyDefault.fontSize, 31);
    expect(theme.textTheme.headingMd, defaults.textTheme.headingMd);
  });

  testWidgets('the OpenUITheme around a reply applies, under the renderer theme', (tester) async {
    final defaults = await _inside(tester);
    final theme = await _inside(
      tester,
      around: const OpenUIThemeData(accent: _red, border: _red),
      theme: const OpenUIThemeData(accent: _blue),
    );

    final colors = theme.colorScheme;
    expect((colors.accentPrimary, colors.borderDefault), (_blue, _red));
    expect(colors.backgroundSurfaceCard, defaults.colorScheme.backgroundSurfaceCard);
  });

  testWidgets("an OpenUIThemeData registered on the app's theme applies, under the nearest OpenUITheme", (
    tester,
  ) async {
    const registered = OpenUIThemeData(accent: _red, border: _red);
    final defaults = await _inside(tester);

    final alone = (await _inside(tester, registered: registered)).colorScheme;
    expect(
      (alone.accentPrimary, alone.borderDefault, alone.backgroundSurfaceCard),
      (_red, _red, defaults.colorScheme.backgroundSurfaceCard),
    );

    final under = (await _inside(
      tester,
      registered: registered,
      around: const OpenUIThemeData(accent: _blue),
    )).colorScheme;
    expect((under.accentPrimary, under.borderDefault), (_blue, _red));
  });

  testWidgets('a change of the OpenUITheme around a reply redraws it', (tester) async {
    late StreamTheme inside;
    final library = OpenUILibrary.chat.replacing('CardHeader', (context, scope) {
      inside = StreamTheme.of(context);
      return const SizedBox();
    });
    final reply = await pumpReply(tester, 'root = Card([CardHeader("t")])', library: library);

    await _pumpAround(tester, reply, const OpenUIThemeData(accent: _red));
    expect(inside.colorScheme.accentPrimary, _red);
    await _pumpAround(tester, reply, const OpenUIThemeData(accent: _blue));
    expect(inside.colorScheme.accentPrimary, _blue);
  });

  testWidgets('of gives the nearest OpenUITheme data, and empty data without one', (tester) async {
    late OpenUIThemeData inside;
    late OpenUIThemeData outside;
    const data = OpenUIThemeData(accent: _red);
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) {
            outside = OpenUITheme.of(context);
            return OpenUITheme(
              data: data,
              child: Builder(
                builder: (context) {
                  inside = OpenUITheme.of(context);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      ),
    );

    expect(outside, const OpenUIThemeData());
    expect(inside, data);
    expect(inside.surface, isNull);
  });

  testWidgets('wrap carries the theme to another route', (tester) async {
    late CapturedThemes captured;
    await tester.pumpWidget(
      testApp(
        OpenUITheme(
          data: const OpenUIThemeData(accent: _red),
          child: Builder(
            builder: (context) {
              captured = InheritedTheme.capture(from: context, to: null);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    late OpenUIThemeData resolved;
    await tester.pumpWidget(
      testApp(
        captured.wrap(
          Builder(
            builder: (context) {
              resolved = OpenUITheme.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    expect(resolved.accent, _red);
  });

  group('OpenUITheme.merge', () {
    testWidgets('layers its data over the enclosing theme', (tester) async {
      late OpenUIThemeData resolved;
      await tester.pumpWidget(
        testApp(
          OpenUITheme(
            data: const OpenUIThemeData(accent: _red, border: _red),
            child: OpenUITheme.merge(
              data: const OpenUIThemeData(accent: _blue),
              child: Builder(
                builder: (context) {
                  resolved = OpenUITheme.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );

      expect(resolved.accent, _blue);
      expect(resolved.border, _red);
    });

    testWidgets('stands alone without an enclosing theme', (tester) async {
      late OpenUIThemeData resolved;
      await tester.pumpWidget(
        testApp(
          OpenUITheme.merge(
            data: const OpenUIThemeData(accent: _blue),
            child: Builder(
              builder: (context) {
                resolved = OpenUITheme.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(resolved.accent, _blue);
    });
  });

  test('a theme with no arguments overrides nothing', () {
    for (final name in _allNames) {
      expect(_read(const OpenUIThemeData(), name), isNull, reason: name);
    }
  });

  group('merge', () {
    test('takes what the other sets and keeps the rest', () {
      const a = OpenUIThemeData(
        accent: _red,
        border: _red,
        xsSpacing: 1,
        sSpacing: 2,
        body: TextStyle(fontSize: 1),
      );
      const b = OpenUIThemeData(accent: _blue, sSpacing: 9, cornerRadius: 9);
      final merged = a.merge(b);

      expect(merged.accent, _blue);
      expect(merged.border, _red);
      expect(merged.xsSpacing, 1);
      expect(merged.sSpacing, 9);
      expect(merged.cornerRadius, 9);
      expect(merged.body, a.body);
      expect(const OpenUIThemeData().merge(b), b);
      expect(a.merge(null), same(a));
      expect(a.merge(a), same(a));
    });

    test('replaces each value the other sets', () {
      expect(const OpenUIThemeData().merge(_all(color: _red)), _all(color: _red));
      expect(_all(color: _blue).merge(const OpenUIThemeData()), _all(color: _blue));
    });

    test('replaces a text style as a whole', () {
      final merged = const OpenUIThemeData(
        body: TextStyle(fontWeight: FontWeight.bold),
      ).merge(const OpenUIThemeData(body: TextStyle(fontSize: 5)));

      expect(merged.body, const TextStyle(fontSize: 5));
    });
  });

  group('copyWith', () {
    for (final name in _allNames) {
      test('replaces $name and keeps the others', () {
        final base = _all();
        final copy = _with(base, name, _other(name));

        expect(_read(copy, name), _other(name));
        for (final other in _allNames.where((n) => n != name)) {
          expect(_read(copy, other), _read(base, other), reason: other);
        }
      });
    }

    test('keeps every value for null arguments', () {
      expect(_all().copyWith(), _all());
    });
  });

  group('lerp', () {
    test('blends values set on both sides and switches the others at the middle', () {
      const a = OpenUIThemeData(
        accent: _black,
        border: _red,
        chartPalette: [_black],
        mSpacing: 0,
        lSpacing: 1,
        smallCornerRadius: 0,
        body: TextStyle(fontSize: 10),
      );
      const b = OpenUIThemeData(
        accent: _white,
        chartPalette: [_white],
        mSpacing: 10,
        smallCornerRadius: 10,
        body: TextStyle(fontSize: 20),
      );

      final half = a.lerp(b, 0.5);
      final mid = Color.lerp(_black, _white, 0.5);
      expect(half.accent, mid);
      expect(half.chartPalette, [mid]);
      expect(half.border, isNull);
      expect(a.lerp(b, 0.4).border, _red);
      expect(half.mSpacing, 5);
      expect(half.lSpacing, isNull);
      expect(a.lerp(b, 0.4).lSpacing, 1);
      expect(half.smallCornerRadius, 5);
      expect(half.body!.fontSize, 15);
      expect(a.lerp(a, 0.5), same(a));
    });

    test('a palette whose length changes switches at the middle', () {
      const a = OpenUIThemeData(chartPalette: [_red]);
      const b = OpenUIThemeData(chartPalette: [_blue, _blue]);

      expect(a.lerp(b, 0.4).chartPalette, [_red]);
      expect(a.lerp(b, 0.5).chartPalette, [_blue, _blue]);
    });

    test('every value blends', () {
      final from = _all(color: _black, size: 0, style: const TextStyle(fontSize: 0));
      final to = _all(color: _white, size: 10, style: const TextStyle(fontSize: 10));
      final half = from.lerp(to, 0.5);

      for (final name in _colorNames) {
        expect(_read(half, name), Color.lerp(_black, _white, 0.5), reason: name);
      }
      expect(half.chartPalette, [Color.lerp(_black, _white, 0.5)]);
      for (final name in _sizeNames) {
        expect(_read(half, name), 5, reason: name);
      }
      for (final name in _styleNames) {
        expect((_read(half, name)! as TextStyle).fontSize, 5, reason: name);
      }
    });
  });

  group('equality', () {
    test('equal values are equal and share a hash code', () {
      final (a, b) = (_all().copyWith(chartPalette: [_red, _blue]), _all().copyWith(chartPalette: [_red, _blue]));

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    for (final name in _allNames) {
      test('a different $name makes values unequal', () {
        final base = _all();
        final changed = _with(base, name, _other(name));

        expect(changed, isNot(base));
        expect(changed.hashCode, isNot(base.hashCode));
      });
    }
  });

  test('debugFillProperties lists the set values only', () {
    final builder = DiagnosticPropertiesBuilder();
    const OpenUIThemeData(accent: _red, cornerRadius: 4).debugFillProperties(builder);
    final shown = builder.properties.where((p) => !p.isFiltered(DiagnosticLevel.info)).map((p) => p.name);

    expect(shown, ['accent', 'cornerRadius']);
  });
}
