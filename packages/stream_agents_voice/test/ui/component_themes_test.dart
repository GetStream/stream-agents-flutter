// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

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
}
