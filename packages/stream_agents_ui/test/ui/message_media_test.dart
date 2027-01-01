import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/ui/message_media/image_card.dart';
import 'package:stream_agents_ui/src/ui/message_media/image_stack.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

List<MessageAttachment> _images(int count) => [
  for (var index = 0; index < count; index++) MessageAttachment.image(name: 'photo-$index.jpg'),
];

Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> _pump(
  WidgetTester tester,
  List<MessageAttachment> attachments, {
  String text = '',
  ValueChanged<MessageAttachment>? onTap,
  TextDirection textDirection = TextDirection.ltr,
}) => tester.pumpWidget(
  MaterialApp(
    home: Directionality(
      textDirection: textDirection,
      child: Scaffold(
        body: UserMessageItem(
          text: text,
          attachments: attachments,
          isPending: true,
          onAttachmentTap: onTap,
        ),
      ),
    ),
  ),
);

// The middle of the front card's place, whichever card is there.
Offset _front(WidgetTester tester) =>
    tester.getTopLeft(
      find.descendant(of: find.byType(ImageStack), matching: find.byType(Stack)).first,
    ) +
    const Offset(100, 134);

// The images that show, and where the card of each is: the topmost, where it has several.
Map<String?, Offset> _shown(WidgetTester tester) => {
  for (final card in tester.widgetList<ImageCard>(find.byType(ImageCard)))
    if (tester
            .widget<Opacity>(
              find.ancestor(of: find.byWidget(card), matching: find.byType(Opacity)).first,
            )
            .opacity >
        0.5)
      card.image.name: tester.getCenter(find.byWidget(card)),
};

Future<void> _swipe(WidgetTester tester, double by) async {
  await tester.dragFrom(_front(tester), Offset(by, 0));
  await tester.pumpAndSettle();
}

void main() {
  group('one image', () {
    MessageAttachment sized(int width, int height) => MessageAttachment.image(
      url: Uri.parse('https://us-east.stream-io-cdn.com/p.jpg?ow=$width&oh=$height'),
    );

    testWidgets('shows in its own shape, cropped past 3:1', (tester) async {
      await _pump(tester, [sized(4000, 3000)]);
      expect(tester.getSize(find.byType(ImageCard)), const Size(280, 210));

      await _pump(tester, [sized(900, 1600)]);
      expect(tester.getSize(find.byType(ImageCard)), const Size(180, 320));

      await _pump(tester, [sized(4000, 1000)]);
      expect(tester.getSize(find.byType(ImageCard)).height, closeTo(93, 1));

      await _pump(tester, [sized(1000, 4000)]);
      expect(tester.getSize(find.byType(ImageCard)).width, closeTo(107, 1));
    });

    testWidgets('shows as one with no size in its URL where that size is infinite', (tester) async {
      Future<Size> sizeOf(String query) async {
        final url = Uri.parse('https://us-east.stream-io-cdn.com/p.jpg$query');
        await _pump(tester, [MessageAttachment.image(url: url)]);
        return tester.getSize(find.byType(ImageCard));
      }

      expect(await sizeOf('?ow=1e400&oh=1e400'), await sizeOf(''));
    });

    testWidgets('shows in its own shape before it is sent too', (tester) async {
      await tester.runAsync(() async {
        await _pump(tester, [MessageAttachment.image(bytes: await _png(40, 20))]);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(tester.getSize(find.byType(ImageCard)), const Size(280, 140));
    });

    testWidgets('a screen reader opens it by its name', (tester) async {
      final tapped = <String?>[];
      await tester.runAsync(() async {
        await _pump(tester, [
          MessageAttachment.image(name: 'photo.png', bytes: await _png(40, 20)),
        ], onTap: (image) => tapped.add(image.name));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      tester.semantics.tap(find.semantics.byLabel('photo.png'));
      expect(tapped, ['photo.png']);
    });
  });

  group('several images', () {
    testWidgets('stack over their count, with files under them', (tester) async {
      await _pump(tester, [
        ..._images(5),
        const MessageAttachment(kind: MessageAttachmentKind.file, name: 'report.pdf'),
      ], text: 'Hi');

      expect(find.text('5 images'), findsOneWidget);
      expect(find.byType(ImageCard), findsNWidgets(3));
      expect(
        tester.widget<MessageAttachmentsView>(find.byType(MessageAttachmentsView)).attachments,
        hasLength(1),
      );
      final file = tester.getTopLeft(find.text('report.pdf')).dy;
      expect(tester.getBottomLeft(find.text('5 images')).dy, lessThan(file));
      expect(file, lessThan(tester.getTopLeft(find.text('Hi')).dy));
    });

    testWidgets('a swipe brings the next to the front, one at a time', (tester) async {
      final tapped = <String?>[];
      await _pump(tester, _images(3), onTap: (image) => tapped.add(image.name));

      await tester.tapAt(_front(tester));
      await _swipe(tester, -600);
      expect(find.text('2 of 3'), findsOneWidget);
      await tester.tapAt(_front(tester));
      await _swipe(tester, 600);
      await tester.tapAt(_front(tester));

      expect(tapped, ['photo-0.jpg', 'photo-1.jpg', 'photo-0.jpg']);
    });

    testWidgets('a short drag goes back, and the ends do not go round', (tester) async {
      await _pump(tester, _images(2));

      await _swipe(tester, -40);
      expect(find.text('2 images'), findsOneWidget);
      await _swipe(tester, 300);
      expect(find.text('2 images'), findsOneWidget);
      await _swipe(tester, -300);
      await _swipe(tester, -300);
      expect(find.text('2 of 2'), findsOneWidget);
    });

    testWidgets('a hard flick does not carry the next past its place', (tester) async {
      await _pump(tester, _images(5));
      final next = find.byWidgetPredicate(
        (widget) => widget is ImageCard && widget.image.name == 'photo-1.jpg',
      );
      final place = _front(tester).dx;

      await tester.flingFrom(_front(tester), const Offset(-140, 0), 5000);
      var furthest = 0.0;
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(const Duration(milliseconds: 16));
        furthest = math.max(furthest, place - tester.getCenter(next).dx);
      }

      expect(furthest, lessThan(1));
      expect(find.text('2 of 5'), findsOneWidget);
    });

    testWidgets('a hard flick past the last only nudges it', (tester) async {
      await _pump(tester, _images(2));
      await _swipe(tester, -300);
      final last = find.byWidgetPredicate(
        (widget) => widget is ImageCard && widget.image.name == 'photo-1.jpg',
      );
      final rest = tester.getCenter(last).dx;

      await tester.flingFrom(_front(tester), const Offset(-120, 0), 5000);
      var furthest = 0.0;
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(const Duration(milliseconds: 16));
        furthest = math.max(furthest, rest - tester.getCenter(last).dx);
      }

      // Half a card, past which it would fade out.
      expect(furthest, inExclusiveRange(0, 84));
      expect(tester.getCenter(last).dx, rest);
    });

    testWidgets('the one swiped away shows behind only as it fades out', (tester) async {
      await _pump(tester, _images(2));
      List<double> opacities() => [
        for (final opacity in tester.widgetList<Opacity>(
          find.ancestor(
            of: find.byWidgetPredicate(
              (widget) => widget is ImageCard && widget.image.name == 'photo-0.jpg',
            ),
            matching: find.byType(Opacity),
          ),
        ))
          opacity.opacity,
      ];

      final gesture = await tester.startGesture(_front(tester));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      expect(opacities(), unorderedEquals([0, 1]));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(opacities(), unorderedEquals([0, 1]));
    });

    testWidgets('swipe the other way where text reads right to left', (tester) async {
      await _pump(tester, _images(3), textDirection: TextDirection.rtl);
      await _swipe(tester, 300);
      expect(find.text('2 of 3'), findsOneWidget);
    });

    for (final (name, setting) in [
      ('animations removed', const FakeAccessibilityFeatures(disableAnimations: true)),
      ('Reduce Motion on', const FakeAccessibilityFeatures(reduceMotion: true)),
    ]) {
      testWidgets('only fade with $name', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue = setting;
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await _pump(tester, _images(5));
        final front = find.byWidgetPredicate(
          (widget) => widget is ImageCard && widget.image.name == 'photo-0.jpg',
        );
        final rest = tester.getCenter(front);
        final atRest = _shown(tester);
        expect(atRest, hasLength(3));

        final gesture = await tester.startGesture(rest);
        await gesture.moveBy(const Offset(-30, 0));
        await gesture.moveBy(const Offset(-2, 0));
        await tester.pump();
        final touched = _shown(tester);
        expect({for (final image in atRest.keys) image: touched[image]}, atRest);

        await gesture.moveBy(const Offset(-78, 0));
        await tester.pump();
        expect(tester.getCenter(front), rest);
        final opacity = tester
            .widget<Opacity>(find.ancestor(of: front, matching: find.byType(Opacity)).first)
            .opacity;
        expect(opacity, inExclusiveRange(0, 1));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_shown(tester).keys, unorderedEquals(['photo-1.jpg', 'photo-2.jpg', 'photo-3.jpg']));
      });
    }

    testWidgets('the arrow keys move through them, and Enter taps the one in front', (
      tester,
    ) async {
      final tapped = <String?>[];
      await _pump(tester, _images(3), onTap: (image) => tapped.add(image.name));
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.tab);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.arrowRight);
      expect(find.text('3 of 3'), findsOneWidget);
      await press(LogicalKeyboardKey.enter);
      await press(LogicalKeyboardKey.arrowLeft);
      await press(LogicalKeyboardKey.enter);

      expect(tapped, ['photo-2.jpg', 'photo-1.jpg']);
    });

    testWidgets('a screen reader moves through them on Android', (tester) async {
      await _pump(tester, _images(3));

      tester.semantics.customAction(
        find.semantics.byLabel('3 images'),
        const CustomSemanticsAction(label: 'Next image'),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      tester.semantics.customAction(
        find.semantics.byLabel('Image 2 of 3'),
        const CustomSemanticsAction(label: 'Previous image'),
      );
      await tester.pumpAndSettle();
      expect(find.text('3 images'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a screen reader moves through them on iOS', (tester) async {
      await _pump(tester, _images(3));

      tester.semantics.increase(find.semantics.byValue('3 images'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      tester.semantics.decrease(find.semantics.byValue('Image 2 of 3'));
      await tester.pumpAndSettle();
      expect(find.text('3 images'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
