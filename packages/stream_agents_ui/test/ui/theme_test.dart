// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/composer_controls.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamColorScheme, StreamTheme;

const _yellow = Color(0xFFFFEB3B);
const _navy = Color(0xFF0D1B3E);

Future<void> _pumpComposer(WidgetTester tester, {AITheme? aiTheme, Color? fillColor}) async {
  final composer = MessageComposerController();
  addTearDown(composer.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [?aiTheme]),
      home: Scaffold(
        body: MessageComposer.standalone(
          controller: composer,
          fillColor: fillColor,
          onSend: (_, _, _) {},
        ),
      ),
    ),
  );
  // A new theme animates in.
  await tester.pumpAndSettle();
}

Color _sendIconColor(WidgetTester tester) =>
    tester.widget<ComposerActionButton>(find.byType(ComposerActionButton)).foregroundColor;

Finder _decoratedWith(Color color) => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color?.toARGB32() == color.toARGB32(),
);

void main() {
  test('ComposerThemeData copies, merges, lerps and compares by value', () {
    const theme = ComposerThemeData(backgroundColor: Colors.white, iconColor: Colors.black);

    expect(theme.copyWith(iconColor: Colors.red).iconColor, Colors.red);
    expect(theme.copyWith(iconColor: Colors.red).backgroundColor, Colors.white);
    expect(theme.merge(const ComposerThemeData(borderColor: Colors.grey)).borderColor, Colors.grey);
    expect(theme.merge(const ComposerThemeData(borderColor: Colors.grey)).iconColor, Colors.black);
    expect(
      ComposerThemeData.lerp(theme, theme.copyWith(iconColor: Colors.white), 0.5).iconColor,
      Color.lerp(Colors.black, Colors.white, 0.5),
    );
    expect(theme, const ComposerThemeData(backgroundColor: Colors.white, iconColor: Colors.black));
    expect(theme, isNot(theme.copyWith(iconColor: Colors.red)));
  });

  test('AITheme copies, lerps and compares by value', () {
    const theme = AITheme(
      userBubbleColor: Colors.white,
      composerTheme: ComposerThemeData(iconColor: Colors.black),
    );

    expect(theme.copyWith(userBubbleColor: Colors.red).userBubbleColor, Colors.red);
    expect(theme.copyWith(userBubbleColor: Colors.red).composerTheme, theme.composerTheme);
    expect(
      theme.lerp(theme.copyWith(userBubbleColor: Colors.black), 0.5).userBubbleColor,
      Color.lerp(Colors.white, Colors.black, 0.5),
    );
    expect(
      theme,
      const AITheme(
        userBubbleColor: Colors.white,
        composerTheme: ComposerThemeData(iconColor: Colors.black),
      ),
    );
    expect(theme, isNot(theme.copyWith(userBubbleColor: Colors.red)));
  });

  testWidgets('the send icon reads on the send button color', (tester) async {
    await _pumpComposer(tester);
    expect(_sendIconColor(tester), StreamColorScheme.light().textOnAccent);

    await _pumpComposer(
      tester,
      aiTheme: const AITheme(composerTheme: ComposerThemeData(sendButtonBackgroundColor: _yellow)),
    );
    expect(_sendIconColor(tester), Colors.black);

    await _pumpComposer(
      tester,
      aiTheme: const AITheme(composerTheme: ComposerThemeData(sendButtonBackgroundColor: _navy)),
    );
    expect(_sendIconColor(tester), Colors.white);
  });

  testWidgets('the composer fill comes from the widget, then the theme, then the token', (
    tester,
  ) async {
    await _pumpComposer(tester);
    expect(_decoratedWith(StreamColorScheme.light().backgroundElevation1), findsWidgets);

    const themed = AITheme(composerTheme: ComposerThemeData(backgroundColor: _yellow));
    await _pumpComposer(tester, aiTheme: themed);
    expect(_decoratedWith(_yellow), findsWidgets);

    await _pumpComposer(tester, aiTheme: themed, fillColor: _navy);
    expect(_decoratedWith(_navy), findsWidgets);
    expect(_decoratedWith(_yellow), findsNothing);
  });

  testWidgets('a text style from the theme is laid over the default one', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: [
            StreamTheme.dark(),
            const AITheme(userBubbleTextStyle: TextStyle(fontSize: 18)),
          ],
        ),
        home: const Scaffold(body: UserMessageItem(text: 'Hello')),
      ),
    );

    final style = tester.widget<SelectableText>(find.byType(SelectableText)).style!;
    expect(style.fontSize, 18);
    expect(style.color, StreamColorScheme.dark().textPrimary);
  });
}
