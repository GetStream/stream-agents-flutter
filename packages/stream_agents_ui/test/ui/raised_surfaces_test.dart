// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/composer_attach_menu.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamColorScheme, StreamTheme;

const _shadowColor = Color(0xFF123456);
const _themeShadowColor = Color(0xFF654321);

const _call = AIToolCallPart(id: '1', name: 'search', status: AIToolCallStatus.completed);

void main() {
  final surfaces =
      <
        String,
        ({Widget Function() build, AITheme Function({double? elevation, Color? shadowColor}) theme})
      >{
        'MessageComposer': (build: _Composer.new, theme: _composerTheme),
        'the attach menu': (
          build: () => const ComposerAttachMenu(sections: [], animation: kAlwaysCompleteAnimation),
          theme: _attachMenuTheme,
        ),
        'AIToolCallView': (build: () => const AIToolCallView(call: _call), theme: _toolCallTheme),
        'ToolCallsPanel': (
          build: () => const ToolCallsPanel(toolCalls: [_call]),
          theme: _toolCallTheme,
        ),
        'ToolApprovalCard': (
          build: () => ToolApprovalCard(
            approval: const AIToolApproval(title: 'Allow search?'),
            onApprove: () {},
            onDecline: () {},
          ),
          theme: _toolApprovalTheme,
        ),
        'ToolAuthorizationCard': (
          build: () => ToolAuthorizationCard(
            authorization: AIToolAuthorization(
              title: 'Connect',
              url: Uri.parse('https://example.com'),
            ),
          ),
          theme: _toolApprovalTheme,
        ),
      };

  for (final MapEntry(key: name, value: surface) in surfaces.entries) {
    testWidgets('$name casts its shadow in StreamColorScheme.shadowColor', (tester) async {
      await tester.pumpWidget(_app(surface.build()));

      expect(_castShadowColors(tester), {_shadowColor});
    });

    testWidgets('$name prefers the shadow color of its theme', (tester) async {
      final theme = surface.theme(shadowColor: _themeShadowColor);

      await tester.pumpWidget(_app(surface.build(), theme: theme));

      expect(_castShadowColors(tester), {_themeShadowColor});
    });

    testWidgets('$name casts no shadow when its theme sets the elevation to 0', (tester) async {
      final theme = surface.theme(elevation: 0);

      await tester.pumpWidget(_app(surface.build(), theme: theme));

      expect(_castShadowColors(tester), isEmpty);
    });
  }

  testWidgets('ToolApprovalCard keeps the letter spacing of the DefaultTextStyle around it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        DefaultTextStyle.merge(
          style: const TextStyle(letterSpacing: 3),
          child: surfaces['ToolApprovalCard']!.build(),
        ),
      ),
    );

    final title = tester.renderObject<RenderParagraph>(find.text('Allow search?'));
    expect(title.text.style?.letterSpacing, 3);
  });

  testWidgets('SuggestionCardDeck casts its shadow in StreamColorScheme.shadowColor', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SuggestionCardDeck(
          cards: const [
            SuggestionCard(
              id: 'inbox',
              icon: Icons.mail,
              title: 'Mail',
              body: 'Summarize it',
              actionTitle: 'Summarize',
              prompt: 'Summarize my inbox',
            ),
          ],
          onSelect: (_) {},
        ),
      ),
    );

    expect(_castShadowColors(tester), {_shadowColor});
  });
}

class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _controller = MessageComposerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      MessageComposer.standalone(controller: _controller, onSend: (_, _, _) {});
}

Widget _app(Widget child, {AITheme? theme}) => MaterialApp(
  theme: ThemeData(
    extensions: [
      StreamTheme(colorScheme: StreamColorScheme.light(shadowColor: _shadowColor)),
      ?theme,
    ],
  ),
  home: Scaffold(body: Center(child: child)),
);

// The colors of every shadow painted at a non-zero elevation.
Set<Color> _castShadowColors(WidgetTester tester) => {
  for (final shape in tester.widgetList<PhysicalShape>(find.byType(PhysicalShape)))
    if (shape.elevation > 0) shape.shadowColor,
  for (final model in tester.widgetList<PhysicalModel>(find.byType(PhysicalModel)))
    if (model.elevation > 0) model.shadowColor,
};

AITheme _composerTheme({double? elevation, Color? shadowColor}) => AITheme(
  composerTheme: ComposerThemeData(elevation: elevation, shadowColor: shadowColor),
);

AITheme _attachMenuTheme({double? elevation, Color? shadowColor}) => AITheme(
  attachMenuTheme: AttachMenuThemeData(elevation: elevation, shadowColor: shadowColor),
);

AITheme _toolCallTheme({double? elevation, Color? shadowColor}) => AITheme(
  toolCallTheme: ToolCallThemeData(elevation: elevation, shadowColor: shadowColor),
);

AITheme _toolApprovalTheme({double? elevation, Color? shadowColor}) => AITheme(
  toolApprovalTheme: ToolApprovalThemeData(elevation: elevation, shadowColor: shadowColor),
);
