// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/composer_attach_menu.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamColorScheme, StreamIconData, StreamTheme;

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _blue = Color(0xFF0000FF);

Widget _app({AITheme? aiTheme, StreamColorScheme? colorScheme, required Widget child}) =>
    MaterialApp(
      theme: ThemeData(
        extensions: [
          StreamTheme(colorScheme: colorScheme ?? StreamColorScheme.light()),
          ?aiTheme,
        ],
      ),
      home: Scaffold(body: child),
    );

void main() {
  group('composer', () {
    late MessageComposerController composer;
    setUp(() => composer = MessageComposerController());
    tearDown(() => composer.dispose());

    Widget build({Color? fillColor}) => MessageComposer.standalone(
      controller: composer,
      onSend: (_, _, _) {},
      fillColor: fillColor,
    );

    Color? fill(WidgetTester tester) => tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((decoration) => decoration.boxShadow != null)
        .color;

    testWidgets('a parameter beats a local theme, which beats AITheme, which beats the default', (
      tester,
    ) async {
      const global = AITheme(composerTheme: ComposerThemeData(backgroundColor: _red));
      const local = ComposerThemeData(backgroundColor: _green);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: ComposerTheme(
            data: local,
            child: build(fillColor: _blue),
          ),
        ),
      );
      expect(fill(tester), _blue);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: ComposerTheme(data: local, child: build()),
        ),
      );
      expect(fill(tester), _green);

      await tester.pumpWidget(_app(aiTheme: global, child: build()));
      expect(fill(tester), _red);
    });

    testWidgets('with no StreamTheme, the defaults follow Material dark mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(body: build()),
        ),
      );
      expect(fill(tester)?.toARGB32(), StreamColorScheme.dark().backgroundElevation1.toARGB32());
    });

    testWidgets('a send color of its own gets an icon that reads on it', (tester) async {
      composer.text = 'Hello';
      await tester.pumpWidget(
        _app(
          aiTheme: const AITheme(
            composerTheme: ComposerThemeData(sendButtonBackgroundColor: Color(0xFFFFEB3B)),
          ),
          child: build(),
        ),
      );
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.bySemanticsLabel(const DefaultAITranslations().sendMessage),
          matching: find.byType(Icon),
        ),
      );
      expect(icon.color, Colors.black);
    });

    testWidgets("a local theme recolors the selected chat option's chip", (tester) async {
      const option = ChatOption(id: 'think', title: 'Think harder');
      composer.selectChatOption(option);
      await tester.pumpWidget(
        _app(
          child: ComposerTheme(
            data: const ComposerThemeData(chatOptionBackgroundColor: _green),
            child: build(),
          ),
        ),
      );
      final chip = tester.widget<DecoratedBox>(
        find.ancestor(of: find.text('Think harder'), matching: find.byType(DecoratedBox)).first,
      );
      expect((chip.decoration as ShapeDecoration).color, _green);
    });

    testWidgets('the default follows the StreamTheme', (tester) async {
      await tester.pumpWidget(
        _app(
          colorScheme: StreamColorScheme.light().copyWith(backgroundElevation1: _blue),
          child: build(),
        ),
      );
      expect(fill(tester), _blue);
    });
  });

  group('attach menu', () {
    late MessageComposerController composer;
    setUp(() => composer = MessageComposerController());
    tearDown(() => composer.dispose());

    Widget menu({AttachMenuThemeData? local}) {
      Widget child = Align(
        alignment: Alignment.bottomCenter,
        child: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
      );
      if (local != null) child = AttachMenuTheme(data: local, child: child);
      return child;
    }

    Future<Color?> fill(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Add attachments'));
      await tester.pumpAndSettle();
      final card = tester.widget<Container>(
        find
            .descendant(of: find.byType(ComposerAttachMenu), matching: find.byType(Container))
            .first,
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      return (card.decoration! as BoxDecoration).color;
    }

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      const global = AITheme(attachMenuTheme: AttachMenuThemeData(backgroundColor: _red));

      await tester.pumpWidget(_app(child: menu()));
      expect(await fill(tester), StreamColorScheme.light().backgroundElevation2);

      await tester.pumpWidget(_app(aiTheme: global, child: menu()));
      expect(await fill(tester), _red);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: menu(local: const AttachMenuThemeData(backgroundColor: _green)),
        ),
      );
      expect(await fill(tester), _green);
    });
  });

  group('conversation', () {
    Color? bubble(WidgetTester tester) =>
        (tester
                    .widget<DecoratedBox>(
                      find.ancestor(of: find.text('Hi'), matching: find.byType(DecoratedBox)).first,
                    )
                    .decoration
                as BoxDecoration)
            .color;

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      const global = AITheme(
        conversationTheme: ConversationThemeData(userMessageBackgroundColor: _red),
      );

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const ConversationTheme(
            data: ConversationThemeData(userMessageBackgroundColor: _green),
            child: UserMessageItem(text: 'Hi'),
          ),
        ),
      );
      expect(bubble(tester), _green);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const UserMessageItem(text: 'Hi'),
        ),
      );
      expect(bubble(tester), _red);
    });

    testWidgets('the reply actions take messageActionColor, or textPrimary', (tester) async {
      Color? copyColor() => IconTheme.of(tester.element(find.byIcon(StreamIconData.copy))).color;

      await tester.pumpWidget(_app(child: const AIReplyActionsView(text: 'Hi')));
      expect(copyColor(), StreamColorScheme.light().textPrimary);

      await tester.pumpWidget(
        _app(
          child: const ConversationTheme(
            data: ConversationThemeData(messageActionColor: _green),
            child: AIReplyActionsView(text: 'Hi'),
          ),
        ),
      );
      expect(copyColor(), _green);
    });

    testWidgets("the user's messages take the brand's tint", (tester) async {
      final scheme = StreamColorScheme.fromSeed(brand: _green);
      await tester.pumpWidget(
        _app(
          colorScheme: scheme,
          child: const UserMessageItem(text: 'Hi'),
        ),
      );
      expect(bubble(tester), scheme.brand.shade100);
    });
  });

  group('suggestions', () {
    Widget suggestions() =>
        SuggestionsView(suggestions: const ['Hi'], onSuggestionSelected: (_) {});

    Color? fill(WidgetTester tester) => tester
        .widget<Material>(find.ancestor(of: find.text('Hi'), matching: find.byType(Material)).first)
        .color;

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      const global = AITheme(suggestionsTheme: SuggestionsThemeData(backgroundColor: _red));

      await tester.pumpWidget(_app(child: suggestions()));
      expect(fill(tester), StreamColorScheme.light().backgroundSurface);

      await tester.pumpWidget(_app(aiTheme: global, child: suggestions()));
      await tester.pumpAndSettle();
      expect(fill(tester), _red);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: SuggestionsTheme(
            data: const SuggestionsThemeData(backgroundColor: _green),
            child: suggestions(),
          ),
        ),
      );
      expect(fill(tester), _green);
    });
  });

  group('code block', () {
    Color? fill(WidgetTester tester) =>
        (tester.widget<Container>(find.byType(Container).first).decoration! as BoxDecoration).color;

    testWidgets('a parameter beats a local theme, which beats AITheme, which beats the default', (
      tester,
    ) async {
      const global = AITheme(codeBlockTheme: CodeBlockThemeData(backgroundColor: _red));
      const local = CodeBlockThemeData(backgroundColor: _green);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const CodeBlockTheme(
            data: local,
            child: CodeBlockView(code: 'x', backgroundColor: _blue),
          ),
        ),
      );
      expect(fill(tester), _blue);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const CodeBlockTheme(
            data: local,
            child: CodeBlockView(code: 'x'),
          ),
        ),
      );
      expect(fill(tester), _green);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const CodeBlockView(code: 'x'),
        ),
      );
      expect(fill(tester), _red);
    });

    testWidgets('the highlighter is told the brightness of the StreamTheme', (tester) async {
      final seen = <Brightness>[];
      Widget block() => CodeBlockView(
        code: 'x',
        language: 'dart',
        highlighter: (request) {
          seen.add(request.brightness);
          return null;
        },
      );

      await tester.pumpWidget(_app(child: block()));
      await tester.pumpWidget(_app(colorScheme: StreamColorScheme.dark(), child: block()));
      await tester.pumpAndSettle();
      expect(seen.first, Brightness.light);
      expect(seen.last, Brightness.dark);
    });
  });

  group('reasoning', () {
    Finder rule() => find.descendant(
      of: find.byType(StreamingReasoningView),
      matching: find.byType(PositionedDirectional),
    );

    Color? rail(WidgetTester tester) {
      final box = tester.widget<PositionedDirectional>(rule()).child as DecoratedBox;
      return (box.decoration as BoxDecoration).color;
    }

    testWidgets('folded reasoning shows no rule', (tester) async {
      await tester.pumpWidget(
        _app(child: const StreamingReasoningView(text: 'Hmm', isThinking: false)),
      );
      expect(rule(), findsNothing);
    });

    testWidgets('the rail while thinking takes shimmerColor, or textPrimary', (tester) async {
      const thinking = StreamingReasoningView(text: 'Hmm', isThinking: true);

      await tester.pumpWidget(_app(child: thinking));
      expect(rail(tester), StreamColorScheme.light().textPrimary);

      await tester.pumpWidget(
        _app(
          child: const ReasoningTheme(
            data: ReasoningThemeData(shimmerColor: _green),
            child: thinking,
          ),
        ),
      );
      expect(rail(tester), _green);
    });
  });

  group('tool calls', () {
    const done = AIToolCallPart(id: '1', name: 'search', status: AIToolCallStatus.completed);

    Color? mark(WidgetTester tester) =>
        tester.widget<Icon>(find.byIcon(StreamIconData.checkmark)).color;

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      const global = AITheme(toolCallTheme: ToolCallThemeData(successColor: _red));

      await tester.pumpWidget(_app(child: const AIToolCallView(call: done)));
      expect(mark(tester), StreamColorScheme.light().accentSuccess);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const AIToolCallView(call: done),
        ),
      );
      await tester.pumpAndSettle();
      expect(mark(tester), _red);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: const ToolCallTheme(
            data: ToolCallThemeData(successColor: _green),
            child: AIToolCallView(call: done),
          ),
        ),
      );
      expect(mark(tester), _green);
    });
  });

  group('tool approval', () {
    Widget card() => ToolApprovalCard(
      approval: const AIToolApproval(title: 'Allow search?'),
      onApprove: () {},
      onDecline: () {},
    );

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      Color? fill() =>
          (tester.widget<DecoratedBox>(find.byType(DecoratedBox).first).decoration as BoxDecoration)
              .color;
      const global = AITheme(toolApprovalTheme: ToolApprovalThemeData(backgroundColor: _red));

      await tester.pumpWidget(_app(child: card()));
      expect(fill(), StreamColorScheme.light().backgroundElevation1);

      await tester.pumpWidget(_app(aiTheme: global, child: card()));
      await tester.pumpAndSettle();
      expect(fill(), _red);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: ToolApprovalTheme(
            data: const ToolApprovalThemeData(backgroundColor: _green),
            child: card(),
          ),
        ),
      );
      expect(fill(), _green);
    });

    testWidgets('an accent of its own gets a label that reads on it', (tester) async {
      const yellow = Color(0xFFFFEB3B);
      await tester.pumpWidget(
        _app(
          child: ToolApprovalTheme(
            data: const ToolApprovalThemeData(accentColor: yellow),
            child: card(),
          ),
        ),
      );
      final allow = tester.widget<Material>(
        find.ancestor(of: find.text('Allow'), matching: find.byType(Material)).first,
      );
      expect(allow.color, yellow);
      expect(allow.textStyle?.color, Colors.black);
    });
  });

  group('message attachments', () {
    const file = MessageAttachment(kind: MessageAttachmentKind.file, name: 'report.pdf');

    Color? fill(WidgetTester tester) => tester
        .widget<Material>(
          find.ancestor(of: find.text('report.pdf'), matching: find.byType(Material)).first,
        )
        .color;

    testWidgets('a local theme beats AITheme, which beats the default', (tester) async {
      const global = AITheme(
        messageAttachmentsTheme: MessageAttachmentsThemeData(backgroundColor: _red),
      );
      Widget view() => const MessageAttachmentsView(attachments: [file]);

      await tester.pumpWidget(_app(child: view()));
      expect(fill(tester), StreamColorScheme.light().backgroundElevation1);

      await tester.pumpWidget(_app(aiTheme: global, child: view()));
      await tester.pumpAndSettle();
      expect(fill(tester), _red);

      await tester.pumpWidget(
        _app(
          aiTheme: global,
          child: MessageAttachmentsTheme(
            data: const MessageAttachmentsThemeData(backgroundColor: _green),
            child: view(),
          ),
        ),
      );
      expect(fill(tester), _green);
    });
  });

  testWidgets("the app's Material color scheme does not reach the SDK's buttons", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
          extensions: [
            StreamTheme(colorScheme: StreamColorScheme.light().copyWith(accentPrimary: _blue)),
          ],
        ),
        home: Scaffold(
          body: SessionErrorState(
            failed: const SessionConnectionFailed(message: 'down'),
            onRetry: () {},
          ),
        ),
      ),
    );

    final button = tester.widget<Material>(
      find.ancestor(of: find.text('Retry'), matching: find.byType(Material)).first,
    );
    expect(button.color, _blue);
  });

  testWidgets('a text style that does not inherit draws in the default color', (tester) async {
    const plain = TextStyle(inherit: false, fontSize: 12);
    await tester.pumpWidget(
      _app(
        aiTheme: const AITheme(
          reasoningTheme: ReasoningThemeData(titleStyle: plain),
          toolCallTheme: ToolCallThemeData(detailStyle: plain),
          codeBlockTheme: CodeBlockThemeData(headerTextStyle: plain),
        ),
        child: const Column(
          children: [
            StreamingReasoningView(text: 'Hmm', isThinking: false),
            AIToolCallView(
              call: AIToolCallPart(id: '1', name: 'search', status: AIToolCallStatus.completed),
            ),
            CodeBlockView(code: 'print(1);', language: 'dart'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("a text style that sets only a size keeps the default's color", (tester) async {
    Future<TextStyle> bubble(Widget child) async {
      await tester.pumpWidget(child);
      return tester.widget<SelectableText>(find.byType(SelectableText)).style!;
    }

    const item = UserMessageItem(text: 'Hello');
    final global = await bubble(
      _app(
        aiTheme: const AITheme(
          conversationTheme: ConversationThemeData(userMessageTextStyle: TextStyle(fontSize: 18)),
        ),
        child: item,
      ),
    );
    expect(global.fontSize, 18);
    expect(global.color, StreamColorScheme.light().brand.shade900);

    final local = await bubble(
      _app(
        aiTheme: const AITheme(
          conversationTheme: ConversationThemeData(userMessageTextStyle: TextStyle(fontSize: 18)),
        ),
        child: const ConversationTheme(
          data: ConversationThemeData(userMessageTextStyle: TextStyle(fontStyle: FontStyle.italic)),
          child: item,
        ),
      ),
    );
    expect(local.fontSize, 18);
    expect(local.fontStyle, FontStyle.italic);
    expect(local.color, StreamColorScheme.light().brand.shade900);
  });

  test('AITheme lerps between two themes, component by component', () {
    const a = AITheme(
      composerTheme: ComposerThemeData(backgroundColor: _red),
      codeBlockTheme: CodeBlockThemeData(backgroundColor: _red),
    );
    const b = AITheme(
      composerTheme: ComposerThemeData(backgroundColor: _blue),
      reasoningTheme: ReasoningThemeData(maxExpandedHeight: 100),
    );

    final mid = a.lerp(b, 0.5) as AITheme;
    expect(mid.composerTheme.backgroundColor, Color.lerp(_red, _blue, 0.5));
    expect(mid.codeBlockTheme.backgroundColor, Color.lerp(_red, null, 0.5));
    expect((a.lerp(b, 1) as AITheme).reasoningTheme.maxExpandedHeight, 100);
  });
}
