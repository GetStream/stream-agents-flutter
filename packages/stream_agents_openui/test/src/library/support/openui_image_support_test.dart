import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';

void main() {
  group('the width an image is decoded at', () {
    // Shows [program] on a screen 400 wide of [ratio] device pixels to each
    // logical one.
    Future<void> pump(WidgetTester tester, String program, {double ratio = 2}) async {
      tester.view
        ..devicePixelRatio = ratio
        ..physicalSize = Size(400 * ratio, 800 * ratio);
      addTearDown(tester.view.reset);
      await pumpReply(tester, program);
    }

    // The width each image with [fit] is decoded at.
    List<int?> widths(WidgetTester tester, BoxFit fit) => [
      for (final image in tester.widgetList<StreamNetworkImage>(find.byType(StreamNetworkImage)))
        if (image.props.fit == fit) image.props.cacheWidth,
    ];

    testWidgets('is the box width in device pixels, doubled when the image covers it', (tester) async {
      await pump(tester, 'root = Card([ImageGallery([{src: "https://a.dev/1.png", alt: "One"}])])');

      expect(widths(tester, BoxFit.cover), [400]);
    });

    testWidgets('is the size of a small picture in device pixels, doubled when it covers its box', (tester) async {
      await pump(tester, 'root = Card([ImageText("https://a.dev/1.png", "One", "Title", null, 40)])');

      expect(widths(tester, BoxFit.cover), [160]);
    });

    testWidgets('uses the screen width without a box, once for an image fit whole', (tester) async {
      await pump(tester, 'root = Card([ImageGallery([{src: "https://a.dev/1.png", alt: "One"}])])');

      await tester.tap(find.byType(StreamNetworkImage));
      await tester.pumpAndSettle();

      expect(widths(tester, BoxFit.contain), [800]);
    });

    testWidgets('uses twice the screen width without a box for an image that covers it', (tester) async {
      await pump(tester, 'root = Card([Image("One", "https://a.dev/1.png")])');

      expect(widths(tester, BoxFit.cover), [1600]);
    });

    testWidgets('caps at 2048 pixels', (tester) async {
      await pump(tester, 'root = Card([Image("One", "https://a.dev/1.png")])', ratio: 3);

      expect(widths(tester, BoxFit.cover), [2048]);
    });
  });
}
