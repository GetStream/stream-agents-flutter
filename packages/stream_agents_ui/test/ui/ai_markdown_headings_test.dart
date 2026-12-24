// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

void main() {
  testWidgets('headings come in three sizes: headingMd, headingSm, then headingXs', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AIMarkdownBody(data: '# h1\n\n## h2\n\n### h3\n\n###### h6')),
      ),
    );

    double? sizeOf(String text) {
      final span = tester
          .widget<RichText>(
            find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text),
          )
          .text;
      double? size;
      void visit(InlineSpan span, TextStyle? inherited) {
        final style = inherited?.merge(span.style) ?? span.style;
        if (span is TextSpan && span.text == text) size = style?.fontSize;
        if (span is TextSpan) span.children?.forEach((child) => visit(child, style));
      }

      visit(span, null);
      return size;
    }

    final textTheme = tester.element(find.byType(AIMarkdownBody)).streamTextTheme;
    expect(sizeOf('h1'), textTheme.headingMd.fontSize);
    expect(sizeOf('h2'), textTheme.headingSm.fontSize);
    expect(sizeOf('h3'), textTheme.headingXs.fontSize);
    expect(sizeOf('h6'), textTheme.headingXs.fontSize);
  });
}
