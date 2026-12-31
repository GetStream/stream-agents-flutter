// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice_internal/stream_agents_voice_internal.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _blue = Color(0xFF0000FF);

Widget _app({VoiceTheme? voiceTheme, StreamColorScheme? colors, required Widget child}) =>
    MaterialApp(
      // Its own key, so that a new theme is there at once rather than animated to.
      key: UniqueKey(),
      theme: ThemeData(
        extensions: [
          StreamTheme(colorScheme: colors ?? StreamColorScheme.light()),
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

    testWidgets('the palette is the accent, and the same while listening', (tester) async {
      final colors = StreamColorScheme.light();
      await tester.pumpWidget(_app(child: const SizedBox()));
      expect(palette(tester), [colors.accentPrimary]);
      expect(palette(tester, listening: true), [colors.accentPrimary]);

      await tester.pumpWidget(
        _app(
          child: const VoiceVisualizationTheme(
            data: VoiceVisualizationThemeData(colors: [_blue]),
            child: SizedBox(),
          ),
        ),
      );
      expect(palette(tester, listening: true), [_blue]);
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

    Color? icon(WidgetTester tester, String tooltip) {
      final button = tester.widget<IconButton>(
        find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)),
      );
      return button.onPressed == null ? button.disabledColor : button.color;
    }

    for (final (name, colors) in [
      ('light', StreamColorScheme.light()),
      ('dark', StreamColorScheme.dark()),
    ]) {
      testWidgets('the buttons take the colors of the $name design', (tester) async {
        Future<void> pump({bool isJoined = true, bool isOn = false}) {
          final voice = VoiceController.preview(
            isJoined: isJoined,
            isStarting: !isJoined,
            isMuted: isOn,
            isCameraEnabled: isOn,
          );
          addTearDown(voice.dispose);
          return tester.pumpWidget(
            _app(
              colors: colors,
              child: VoiceControls(voice: voice, showCamera: true, onOpenChat: () {}),
            ),
          );
        }

        void expectButton(String tooltip, Color background, Color foreground) {
          expect(button(tester, tooltip).color, background, reason: tooltip);
          expect(icon(tester, tooltip), foreground, reason: tooltip);
        }

        await pump();
        for (final tooltip in ['Mute', 'Turn camera on', 'Open chat']) {
          expectButton(tooltip, colors.backgroundSurface, colors.textPrimary);
        }
        expectButton('Hang up', colors.accentError, colors.textOnAccent);

        await pump(isOn: true);
        expectButton('Unmute', colors.backgroundInverse, colors.textOnInverse);
        expectButton('Turn camera off', colors.backgroundInverse, colors.textOnInverse);

        await pump(isJoined: false);
        expectButton('Mute', colors.backgroundSurface, colors.textPrimary);
        expectButton('Turn camera on', colors.backgroundDisabled, colors.textDisabled);
        expectButton('Open chat', colors.backgroundDisabled, colors.textDisabled);
      });

      testWidgets('the captions and the approval card take the colors of the $name design', (
        tester,
      ) async {
        Container surface(Finder inside) => tester.widget<Container>(
          find.ancestor(of: inside, matching: find.byType(Container)).first,
        );
        BoxDecoration fill(Finder inside) => surface(inside).decoration! as BoxDecoration;
        Color? textColor(String text) => tester.widget<Text>(find.text(text)).style?.color;

        final voice = VoiceController.preview(
          isJoined: true,
          isMuted: true,
          pendingApproval: ToolApprovalRequest.preview(
            call: const ToolCall(id: 'c1', name: 'get_location', arguments: '{}'),
            approval: const ToolApproval('Allow Weather?', message: 'It checks the forecast.'),
          ),
        );
        addTearDown(voice.dispose);
        await tester.pumpWidget(
          _app(
            colors: colors,
            child: Column(
              children: [
                VoiceToolApprovalCard(voice: voice),
                const VoiceCaptions(caption: VoiceCaption(text: 'Hello there', isUser: false)),
                VoiceCaptions.controller(voice),
              ],
            ),
          ),
        );

        expect(fill(find.text('Hello there')).color, colors.backgroundSurfaceSubtle);
        expect(textColor('Hello there'), colors.textPrimary);
        expect(textColor("You're muted"), colors.textSecondary);

        final card = find.text('Allow Weather?');
        expect(fill(card).color, colors.backgroundElevation1);
        final edge = surface(card).foregroundDecoration! as BoxDecoration;
        expect(edge.border!.top.color, colors.borderSubtle);
        expect(textColor('Allow Weather?'), colors.textPrimary);
        expect(textColor('It checks the forecast.'), colors.textSecondary);
      });
    }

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

    testWidgets('an end-call color of its own leaves the muted microphone as it is', (
      tester,
    ) async {
      final voice = VoiceController.preview(isJoined: true, isMuted: true);
      addTearDown(voice.dispose);
      await tester.pumpWidget(
        _app(
          child: VoiceControlsTheme(
            data: const VoiceControlsThemeData(endCallBackgroundColor: _green),
            child: VoiceControls(voice: voice),
          ),
        ),
      );
      expect(button(tester, 'Hang up').color, _green);
      expect(button(tester, 'Unmute').color, StreamColorScheme.light().backgroundInverse);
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
