import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../a2ui_test_app.dart';

// A theme that sets nothing takes each value from the Stream design token it
// maps; a value the theme sets wins. Each value is checked where a component
// draws with it.
void main() {
  testWidgets('a value the theme sets wins over the Stream token', (tester) async {
    await pumpSurface(
      tester,
      components: _cardAndSlider,
      data: _size,
      theme: const A2UIThemeData(accent: Color(0xFFE65100), cornerRadius: 3),
    );

    expect(_slider(tester).activeTrackColor, const Color(0xFFE65100));
    expect(_card(tester).borderRadius, BorderRadius.circular(3));
  });

  testWidgets('heading styles the theme sets win over the Stream ones', (tester) async {
    await _pumpText(tester, '# Ohrid', theme: const A2UIThemeData(headings: [TextStyle(fontSize: 40)]));

    expect(_styleSheet(tester).h1!.fontSize, 40);
  });

  testWidgets('an empty list of heading styles gives the defaults', (tester) async {
    await _pumpText(tester, '# Ohrid', theme: const A2UIThemeData(headings: []));

    expect(_styleSheet(tester).h1!.fontSize, _light.typography.fontSize.xxl);
  });

  testWidgets('a level 1 heading is in the first heading style', (tester) async {
    await _pumpText(tester, '# Ohrid', theme: _threeHeadings);

    expect(_styleSheet(tester).h1!.fontSize, 30);
  });

  testWidgets('a level 3 heading is in the third heading style', (tester) async {
    await _pumpText(tester, '# Ohrid', theme: _threeHeadings);

    expect(_styleSheet(tester).h3!.fontSize, 10);
  });

  testWidgets('a heading level past the last heading style is in the last one', (tester) async {
    await _pumpText(tester, '# Ohrid', theme: _threeHeadings);

    expect(_styleSheet(tester).h6!.fontSize, 10);
  });

  testWidgets("the renderer's theme is laid over the nearest A2UITheme over the Stream theme", (tester) async {
    await _pumpUnderA2UITheme(
      tester,
      const A2UIThemeData(accent: Color(0xFF000001), cornerRadius: 3),
      renderer: const A2UIThemeData(cornerRadius: 5),
    );

    expect(_slider(tester).activeTrackColor, const Color(0xFF000001));
    expect(_card(tester).borderRadius, BorderRadius.circular(5));
    expect(_drawnStyle(tester, 'Ohrid').color, _light.colorScheme.textPrimary);
  });

  testWidgets('the accent is the accent primary color', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_slider(tester).activeTrackColor, _light.colorScheme.accentPrimary);
  });

  testWidgets('the color on the accent is the text on accent color', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_slider(tester).activeTickMarkColor, _light.colorScheme.textOnAccent);
  });

  testWidgets('the text color is the primary text color', (tester) async {
    await _pumpText(tester, 'Ohrid');

    expect(_drawnStyle(tester, 'Ohrid').color, _light.colorScheme.textPrimary);
  });

  testWidgets('the secondary text color is the secondary text color', (tester) async {
    await _pumpText(tester, 'Ohrid', variant: 'caption');

    expect(_drawnStyle(tester, 'Ohrid').color, _light.colorScheme.textSecondary);
  });

  testWidgets('the surface is the card background', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_card(tester).color, _light.colorScheme.backgroundSurfaceCard);
  });

  testWidgets('the subtle surface is the surface background', (tester) async {
    await _pumpText(tester, '`ohrid`');

    expect(_styleSheet(tester).code!.backgroundColor, _light.colorScheme.backgroundSurface);
  });

  testWidgets('the border is the default border color', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_slider(tester).inactiveTrackColor, _light.colorScheme.borderDefault);
  });

  testWidgets('the error color is the error accent', (tester) async {
    await _pumpCheckedSlider(tester, severity: 'error');

    expect(_drawnStyle(tester, 'Too many.').color, _light.colorScheme.accentError);
  });

  testWidgets('the warning color is the warning accent', (tester) async {
    await _pumpCheckedSlider(tester, severity: 'warning');

    expect(_drawnStyle(tester, 'Too many.').color, _light.colorScheme.accentWarning);
  });

  testWidgets('the body style is the default body style', (tester) async {
    await _pumpText(tester, 'Ohrid');

    expect(_style(tester, 'Ohrid'), _sameButColor(_appText(tester).bodyDefault));
  });

  testWidgets('the caption style is the default metadata style', (tester) async {
    await _pumpText(tester, 'Ohrid', variant: 'caption');

    expect(_style(tester, 'Ohrid'), _sameButColor(_appText(tester).metadataDefault));
  });

  testWidgets('the label style is the default caption style', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_style(tester, 'Party size'), _sameButColor(_appText(tester).captionDefault));
  });

  testWidgets(
    "the first heading is the largest heading style at the largest text size, with that style's line spacing",
    (tester) async {
      await _pumpText(tester, '# Ohrid');
      final heading = _styleSheet(tester).h1!;

      expect(heading.fontSize, _light.typography.fontSize.xxl);
      expect(heading.fontWeight, _appText(tester).headingLg.fontWeight);
      expect(heading.height, _appText(tester).headingLg.height);
      expect(heading.height, greaterThan(1));
    },
  );

  testWidgets('the headings below the first are the heading styles, largest first, the small one twice', (
    tester,
  ) async {
    await _pumpText(tester, '# Ohrid');
    final sheet = _styleSheet(tester);
    final text = _appText(tester);

    expect(
      [sheet.h2, sheet.h3, sheet.h4, sheet.h5, sheet.h6],
      [
        _sameButColor(text.headingLg),
        _sameButColor(text.headingMd),
        _sameButColor(text.headingSm),
        _sameButColor(text.headingSm),
        _sameButColor(text.headingXs),
      ],
    );
  });

  testWidgets("the text styles drop the color of the design system's styles", (tester) async {
    const red = Color(0xFFFF0000);
    final stream = StreamTheme(
      textTheme: StreamTextTheme(
        bodyDefault: _light.textTheme.bodyDefault.copyWith(color: red),
        headingLg: _light.textTheme.headingLg.copyWith(color: red),
      ),
    );
    await _pumpText(tester, 'Ohrid', streamTheme: stream);
    final plain = _style(tester, 'Ohrid');
    await _pumpText(tester, '## Ohrid', streamTheme: stream);

    expect(plain.color, isNull);
    expect(_styleSheet(tester).h2!.color, isNot(red));
  });

  testWidgets("a text style keeps every value of the design system's style but its color", (tester) async {
    final style = _styleWithEveryValue();
    await _pumpText(
      tester,
      'Ohrid',
      streamTheme: StreamTheme(textTheme: StreamTextTheme(bodyDefault: style)),
    );

    expect(_style(tester, 'Ohrid'), _sameButColor(style));
  });

  testWidgets('cards have the extra large radius', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size);

    expect(_card(tester).borderRadius, BorderRadius.circular(_light.radius.xl.x));
  });

  testWidgets('code blocks have the extra large radius of fields', (tester) async {
    await _pumpText(tester, '```\nohrid\n```');

    expect(
      (_styleSheet(tester).codeblockDecoration! as BoxDecoration).borderRadius,
      BorderRadius.circular(_light.radius.xl.x),
    );
  });

  testWidgets('the dark theme takes the dark card background', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size, brightness: Brightness.dark);

    expect(_card(tester).color, _dark.colorScheme.backgroundSurfaceCard);
  });

  testWidgets('the dark card background differs from the light one', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size, brightness: Brightness.dark);

    expect(_card(tester).color, isNot(_light.colorScheme.backgroundSurfaceCard));
  });

  testWidgets('the dark theme takes the dark text on accent color', (tester) async {
    await pumpSurface(tester, components: _cardAndSlider, data: _size, brightness: Brightness.dark);

    expect(_slider(tester).activeTickMarkColor, _dark.colorScheme.textOnAccent);
  });

  testWidgets('a theme with a custom accent takes it', (tester) async {
    await pumpSurface(
      tester,
      components: _cardAndSlider,
      data: _size,
      streamTheme: StreamTheme(colorScheme: StreamColorScheme.light(accentPrimary: const Color(0xFFE65100))),
    );

    expect(_slider(tester).activeTrackColor, const Color(0xFFE65100));
  });
}

final _light = StreamTheme.light();

final _dark = StreamTheme.dark();

const _threeHeadings = A2UIThemeData(
  headings: [TextStyle(fontSize: 30), TextStyle(fontSize: 20), TextStyle(fontSize: 10)],
);

const _size = {'size': 3};

// A card around the text Ohrid, above a slider labelled Party size, of 1 to
// 8 in 7 steps, bound to `/size`.
final _cardAndSlider = inColumn([
  {'id': 'card', 'component': 'Card', 'child': 'title'},
  {
    'id': 'slider',
    'component': 'Slider',
    'label': 'Party size',
    'min': 1,
    'max': 8,
    'steps': 7,
    'value': {'@path': '/size'},
  },
])..add({'id': 'title', 'component': 'Text', 'text': 'Ohrid'});

Future<void> _pumpText(
  WidgetTester tester,
  String text, {
  String? variant,
  A2UIThemeData? theme,
  StreamTheme? streamTheme,
}) async {
  await pumpSurface(
    tester,
    components: [
      {'id': 'root', 'component': 'Text', 'text': text, 'variant': ?variant},
    ],
    theme: theme,
    streamTheme: streamTheme,
  );
}

// Shows a slider with a check that fails with the message `Too many.` at
// [severity].
Future<void> _pumpCheckedSlider(WidgetTester tester, {required String severity}) async {
  await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Slider',
        'label': 'Party size',
        'min': 1,
        'max': 8,
        'value': {'@path': '/size'},
        'checks': [
          {
            'condition': {'@path': '/verdict'},
          },
        ],
      },
    ],
    data: {
      'size': 3,
      'verdict': {'valid': false, 'severity': severity, 'message': 'Too many.'},
    },
  );
}

// Shows [_cardAndSlider] under an [A2UITheme] of [data], through a renderer
// whose own theme is [renderer].
Future<void> _pumpUnderA2UITheme(WidgetTester tester, A2UIThemeData data, {required A2UIThemeData renderer}) async {
  final host = AIUIHost(
    renderers: [A2UIRenderer(theme: renderer)],
    send: (action) async {},
  );
  addTearDown(host.dispose);
  final document = AIUIPart(
    format: AIUIFormat.a2ui,
    version: A2UIRenderer.version,
    isStreaming: false,
    content: createSurface(_cardAndSlider, data: _size),
  );
  host.receive([
    AIMessage(id: 'reply', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
  ]);
  await tester.pumpWidget(
    surfaceApp(
      A2UITheme(
        data: data,
        child: AIUIView(host: host, document: document, messageId: 'reply'),
      ),
    ),
  );
}

// The text styles of the app's Stream theme.
StreamTextTheme _appText(WidgetTester tester) => StreamTheme.of(tester.element(find.byType(AIUIView))).textTheme;

// The theme the slider is drawn with.
SliderThemeData _slider(WidgetTester tester) => SliderTheme.of(tester.element(find.byType(Slider)));

// The box the card draws: the nearest around its text.
BoxDecoration _card(WidgetTester tester) {
  final box = find.ancestor(of: find.text('Ohrid'), matching: find.byType(DecoratedBox)).first;
  return tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
}

// The style sheet the Markdown of a Text is drawn with.
MarkdownStyleSheet _styleSheet(WidgetTester tester) =>
    tester.widget<MarkdownBody>(find.byType(MarkdownBody)).styleSheet!;

// The style plain [text] is given.
TextStyle _style(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style!;

// The style plain [text] is drawn in, with the style around it.
TextStyle _drawnStyle(WidgetTester tester, String text) {
  final element = tester.element(find.text(text));
  return DefaultTextStyle.of(element).style.merge((element.widget as Text).style);
}

// A style equal to [style] once given its color: the theme's copy of a design
// system style keeps all of it but the color.
Matcher _sameButColor(TextStyle style) {
  return isA<TextStyle>().having((it) => it.copyWith(color: style.color), 'the style with its color', style);
}

// A style that sets every value a text style has but a foreground and a
// background paint, which a style with a color can't have.
TextStyle _styleWithEveryValue() {
  return const TextStyle(
    inherit: false,
    color: Color(0xFF101010),
    backgroundColor: Color(0xFF202020),
    fontSize: 15,
    fontWeight: FontWeight.w500,
    fontStyle: FontStyle.italic,
    letterSpacing: 0.5,
    wordSpacing: 2,
    textBaseline: TextBaseline.ideographic,
    height: 1.4,
    leadingDistribution: TextLeadingDistribution.even,
    locale: Locale('mk'),
    shadows: [Shadow(blurRadius: 3)],
    fontFeatures: [FontFeature.tabularFigures()],
    fontVariations: [FontVariation.weight(500)],
    decoration: TextDecoration.underline,
    decorationColor: Color(0xFF303030),
    decorationStyle: TextDecorationStyle.dotted,
    decorationThickness: 2,
    debugLabel: 'every value',
    fontFamily: 'Serif',
    fontFamilyFallback: ['Sans'],
    overflow: TextOverflow.fade,
  );
}
