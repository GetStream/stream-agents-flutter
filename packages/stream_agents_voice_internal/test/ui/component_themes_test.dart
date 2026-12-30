// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice_internal/stream_agents_voice_internal.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _blue = Color(0xFF0000FF);

Widget _app({VoiceTheme? voiceTheme, required Widget child}) => MaterialApp(
  theme: ThemeData(
    extensions: [
      StreamTheme(colorScheme: StreamColorScheme.light()),
      ?voiceTheme,
    ],
  ),
  home: Scaffold(body: child),
);

void main() {
  group('visualization', () {
    List<Color> palette(WidgetTester tester, {bool listening = false}) =>
        VoiceVisualizationTheme.paletteOf(
          tester.element(find.byType(SizedBox)),
          listening: listening,
        );

    testWidgets('the palettes default to the accent, and to warm accents while listening', (
      tester,
    ) async {
      final colors = StreamColorScheme.light();
      await tester.pumpWidget(_app(child: const SizedBox()));
      expect(palette(tester), [colors.accentPrimary]);
      expect(palette(tester, listening: true), [colors.accentError, colors.accentWarning]);
    });

    testWidgets('an empty palette falls back to the default', (tester) async {
      await tester.pumpWidget(
        _app(
          child: const VoiceVisualizationTheme(
            data: VoiceVisualizationThemeData(colors: [], listeningColors: [_green]),
            child: SizedBox(),
          ),
        ),
      );
      expect(palette(tester), [StreamColorScheme.light().accentPrimary]);
      expect(palette(tester, listening: true), [_green]);
    });
  });

  group('captions', () {
    const caption = VoiceCaption(text: 'Hello there', isUser: false);

    Color? fill(WidgetTester tester) =>
        (tester
                    .widget<Container>(
                      find
                          .ancestor(of: find.text('Hello there'), matching: find.byType(Container))
                          .first,
                    )
                    .decoration!
                as BoxDecoration)
            .color;

    testWidgets('a parameter beats a local theme, which beats VoiceTheme', (tester) async {
      const global = VoiceTheme(captionsTheme: VoiceCaptionsThemeData(backgroundColor: _red));

      await tester.pumpWidget(
        _app(
          voiceTheme: global,
          child: const VoiceCaptionsTheme(
            data: VoiceCaptionsThemeData(backgroundColor: _green),
            child: VoiceCaptions(caption: caption, backgroundColor: _blue),
          ),
        ),
      );
      expect(fill(tester), _blue);

      await tester.pumpWidget(
        _app(
          voiceTheme: global,
          child: const VoiceCaptionsTheme(
            data: VoiceCaptionsThemeData(backgroundColor: _green),
            child: VoiceCaptions(caption: caption),
          ),
        ),
      );
      expect(fill(tester), _green);

      await tester.pumpWidget(
        _app(
          voiceTheme: global,
          child: const VoiceCaptions(caption: caption),
        ),
      );
      expect(fill(tester), _red);
    });
  });

  group('visualization theme', () {
    test('equal palettes make equal themes, and a lerp blends them color by color', () {
      expect(
        const VoiceVisualizationThemeData(colors: [Color(0xFF000000)]),
        VoiceVisualizationThemeData(colors: List.of(const [Color(0xFF000000)])),
      );
      final mid = VoiceVisualizationThemeData.lerp(
        const VoiceVisualizationThemeData(colors: [Color(0xFF000000)]),
        const VoiceVisualizationThemeData(colors: [Color(0xFFFFFFFF)]),
        0.5,
      );
      expect(
        mid?.colors?.single,
        Color.lerp(const Color(0xFF000000), const Color(0xFFFFFFFF), 0.5),
      );
    });
  });

  test('a lerp between palettes of different lengths switches halfway', () {
    const one = VoiceTheme(visualizationTheme: VoiceVisualizationThemeData(colors: [_red]));
    const two = VoiceTheme(
      visualizationTheme: VoiceVisualizationThemeData(colors: [_green, _blue]),
    );
    expect((one.lerp(two, 0.4) as VoiceTheme).visualizationTheme.colors, [_red]);
    expect((one.lerp(two, 0.6) as VoiceTheme).visualizationTheme.colors, [_green, _blue]);
  });

  testWidgets('with no StreamTheme, the palette follows Material dark mode', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: ThemeData.dark(), home: const SizedBox()));
    expect(
      VoiceVisualizationTheme.paletteOf(tester.element(find.byType(SizedBox))).single.toARGB32(),
      StreamColorScheme.dark().accentPrimary.toARGB32(),
    );
  });

  group('controls', () {
    Material button(WidgetTester tester, String tooltip) => tester.widget<Material>(
      find
          .ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byWidgetPredicate((w) => w is Material && w.shape is CircleBorder),
          )
          .first,
    );

    testWidgets('a local theme beats VoiceTheme, which beats the default', (tester) async {
      final voice = VoiceController.preview(isJoined: true);
      addTearDown(voice.dispose);
      const global = VoiceTheme(controlsTheme: VoiceControlsThemeData(backgroundColor: _red));

      await tester.pumpWidget(_app(child: VoiceControls(voice: voice)));
      expect(button(tester, 'Mute').color, StreamColorScheme.light().backgroundSurface);

      await tester.pumpWidget(
        _app(
          voiceTheme: global,
          child: VoiceControls(voice: voice),
        ),
      );
      await tester.pumpAndSettle();
      expect(button(tester, 'Mute').color, _red);

      await tester.pumpWidget(
        _app(
          voiceTheme: global,
          child: VoiceControlsTheme(
            data: const VoiceControlsThemeData(backgroundColor: _green),
            child: VoiceControls(voice: voice),
          ),
        ),
      );
      expect(button(tester, 'Mute').color, _green);
    });

    testWidgets('the buttons are spacing apart, or spacingXl', (tester) async {
      final voice = VoiceController.preview(isJoined: true);
      addTearDown(voice.dispose);
      double gap() => tester.widget<Row>(find.byType(Row).first).spacing;

      await tester.pumpWidget(_app(child: VoiceControls(voice: voice)));
      expect(gap(), 24);

      await tester.pumpWidget(
        _app(
          child: VoiceControlsTheme(
            data: const VoiceControlsThemeData(spacing: 40),
            child: VoiceControls(voice: voice),
          ),
        ),
      );
      expect(gap(), 40);
    });

    testWidgets('an end-call color of its own gets an icon that reads on it', (tester) async {
      final voice = VoiceController.preview(isJoined: true);
      addTearDown(voice.dispose);
      await tester.pumpWidget(
        _app(
          child: VoiceControlsTheme(
            data: const VoiceControlsThemeData(endCallBackgroundColor: Color(0xFFFFEB3B)),
            child: VoiceControls(voice: voice),
          ),
        ),
      );
      final icon = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip(const DefaultVoiceTranslations().hangUp),
          matching: find.byType(IconButton),
        ),
      );
      expect(icon.color, Colors.black);
    });
  });
}
