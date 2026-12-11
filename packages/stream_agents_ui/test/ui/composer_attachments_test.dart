import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';
import 'package:stream_core_flutter/chat.dart';

// A valid 1x1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
);

Future<void> _pumpComposer(
  WidgetTester tester,
  MessageComposerController composer, {
  Brightness brightness = Brightness.light,
}) => tester.pumpWidget(
  MaterialApp(
    theme: (brightness == Brightness.dark ? AITheme.dark() : AITheme.light()).toThemeData(),
    home: Scaffold(
      body: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
    ),
  ),
);

bool _showsPhoto(WidgetTester tester) =>
    tester.widgetList<Image>(find.byType(Image)).any((image) => image.image is ResizeImage);

void main() {
  test('a loader runs once, and the sent message shows what it read', () async {
    var reads = 0;
    final read = Completer<Uint8List>();
    final attachment = ComposerAttachment.fromLoader(
      name: 'photo.png',
      readBytes: () {
        reads++;
        return read.future;
      },
    );
    expect(attachment.toMessageAttachment().bytes, isNull);

    final first = attachment.readAsBytes();
    final second = attachment.readAsBytes();
    read.complete(_png);
    expect(await first, _png);
    expect(await second, _png);
    expect(await attachment.readAsBytes(), _png);
    expect(reads, 1);
    expect(attachment.toMessageAttachment().bytes, _png);
  });

  test('a read that fails is tried again', () async {
    var reads = 0;
    final attachment = ComposerAttachment.fromLoader(
      name: 'photo.png',
      readBytes: () async {
        reads++;
        if (reads == 1) throw StateError('gone');
        return _png;
      },
    );

    await expectLater(attachment.readAsBytes(), throwsA(isA<StateError>()));
    expect(await attachment.readAsBytes(), _png);
    expect(await attachment.readAsBytes(), _png);
    expect(reads, 2);
    expect(attachment.toMessageAttachment().bytes, _png);
  });

  testWidgets('the composer shows a photo picked as a file once it is read', (tester) async {
    late Completer<Uint8List> read;
    var reads = 0;
    final attachment = ComposerAttachment.fromLoader(
      name: 'photo.png',
      mimeType: 'image/png',
      readBytes: () {
        reads++;
        return (read = Completer<Uint8List>()).future;
      },
    );
    final composer = MessageComposerController()..addAttachments([attachment]);
    addTearDown(composer.dispose);

    await _pumpComposer(tester, composer);
    expect(_showsPhoto(tester), isFalse);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);

    read.complete(_png);
    await tester.pump();
    expect(_showsPhoto(tester), isTrue);
    expect(find.byIcon(Icons.image_outlined), findsNothing);

    // Typing rebuilds the composer; the photo is not read again.
    composer.text = 'What is this?';
    await tester.pump();
    expect(_showsPhoto(tester), isTrue);
    expect(reads, 1);

    // The message sent with it carries the photo already read.
    expect(composer.attachments.single.toMessageAttachment().bytes, _png);
  });

  testWidgets('a photo that cannot be read keeps its placeholder', (tester) async {
    final composer = MessageComposerController()
      ..addAttachments([
        ComposerAttachment.fromLoader(
          name: 'photo.png',
          readBytes: () async => throw StateError('gone'),
        ),
      ]);
    addTearDown(composer.dispose);

    await _pumpComposer(tester, composer);
    await tester.pump();
    expect(_showsPhoto(tester), isFalse);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing a photo keeps the others showing their own', (tester) async {
    final red = Uint8List.fromList([..._png]);
    final blue = Uint8List.fromList([..._png]);
    final composer = MessageComposerController()
      ..addAttachments([
        ComposerAttachment.fromLoader(name: 'red.png', readBytes: () async => red),
        ComposerAttachment.fromLoader(name: 'blue.png', readBytes: () async => blue),
      ]);
    addTearDown(composer.dispose);

    await _pumpComposer(tester, composer);
    await tester.pump();

    composer.removeAttachmentAt(0);
    await tester.pump();
    final shown = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<ResizeImage>()
        .map((image) => (image.imageProvider as MemoryImage).bytes)
        .toList();
    expect(shown, hasLength(1));
    expect(identical(shown.single, blue), isTrue);
  });

  testWidgets('a photo sits 4 inside an 80 slot with its remove control on the corner', (
    tester,
  ) async {
    final composer = MessageComposerController()
      ..addAttachments([ComposerAttachment.fromBytes(name: 'a.png', bytes: _png)]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    final photo = tester.getRect(find.byType(Image));
    expect(photo.size, const Size.square(72));
    final badge = tester.getRect(_removeBadge);
    expect(badge.size, const Size.square(20));
    // The control sits on the slot's corner: 4 past the photo's top and right edges.
    expect(badge.topRight, photo.topRight + const Offset(4, -4));

    // A tap anywhere in its 48 target removes the photo, not only on the 20 circle.
    await tester.tapAt(badge.topRight + const Offset(-44, 44));
    await tester.pump();
    expect(composer.attachments, isEmpty);
  });

  for (final (brightness, fill, ring) in [
    (Brightness.light, const Color(0xFF000000), const Color(0xFFFFFFFF)),
    (Brightness.dark, const Color(0xFFFFFFFF), const Color(0xFF000000)),
  ]) {
    testWidgets('the remove control is solid and inverts in ${brightness.name} mode', (
      tester,
    ) async {
      final composer = MessageComposerController()
        ..addAttachments([ComposerAttachment.fromBytes(name: 'a.png', bytes: _png)]);
      addTearDown(composer.dispose);
      await _pumpComposer(tester, composer, brightness: brightness);

      final circle = _decorationOf(tester, _removeBadge);
      expect(circle.color, fill);
      expect(circle.border, Border.all(color: ring, width: 2));
    });
  }

  testWidgets('an app can recolor the photo edge and the remove control through AITheme', (
    tester,
  ) async {
    const grey = Color(0xFFF2F3F5);
    final theme = AITheme.light().copyWith(
      composerFillColor: grey,
      composerAttachmentBorderColor: const Color(0x14000000),
      composerAttachmentRemoveBackgroundColor: const Color(0xFF1A1B25),
      composerAttachmentRemoveBorderColor: grey,
      composerAttachmentRemoveIconColor: const Color(0xFFFFFFFF),
    );
    expect(theme.lerp(AITheme.light(), 0), theme);
    expect(theme.copyWith(), theme);

    final composer = MessageComposerController()
      ..addAttachments([ComposerAttachment.fromBytes(name: 'a.png', bytes: _png)]);
    addTearDown(composer.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.toThemeData(),
        home: Scaffold(
          body: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
        ),
      ),
    );

    final circle = _decorationOf(tester, _removeBadge);
    expect(circle.color, const Color(0xFF1A1B25));
    expect(circle.border, Border.all(color: grey, width: 2));
    expect(
      tester.widget<Icon>(find.descendant(of: _removeBadge, matching: find.byType(Icon))).color,
      const Color(0xFFFFFFFF),
    );
    expect(_photoEdge(tester).color, const Color(0x14000000));
  });
  testWidgets("an app's Stream theme and component factory do not reach the photo tiles", (
    tester,
  ) async {
    const red = Color(0xFFFF0000);
    final composer = MessageComposerController()
      ..addAttachments([ComposerAttachment.fromBytes(name: 'a.png', bytes: _png)]);
    addTearDown(composer.dispose);
    final base = AITheme.light().toThemeData();
    await tester.pumpWidget(
      MaterialApp(
        theme: base.copyWith(
          extensions: [
            ...base.extensions.values,
            StreamTheme(
              brightness: Brightness.light,
              colorScheme: StreamColorScheme.light().copyWith(
                backgroundInverse: red,
                borderOpacitySubtle: red,
              ),
            ),
          ],
        ),
        home: StreamComponentFactory(
          builders: StreamComponentBuilders(
            messageComposerMediaAttachment: (context, props) => const Text('custom tile'),
          ),
          child: Scaffold(
            body: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
          ),
        ),
      ),
    );

    expect(find.text('custom tile'), findsNothing);
    expect(_decorationOf(tester, _removeBadge).color, const Color(0xFF000000));
    expect(_photoEdge(tester).color, AITheme.light().composerAttachmentBorderColor);
  });

  testWidgets('send shows only with something to send, and stop takes its color', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);
    expect(find.bySemanticsLabel('Send message'), findsNothing);

    composer.text = 'Hello';
    await tester.pump();
    expect(find.bySemanticsLabel('Send message'), findsOneWidget);

    composer.setGenerating(true);
    await tester.pump();
    expect(find.bySemanticsLabel('Send message'), findsNothing);
    final stop = tester.widget<Material>(
      find.descendant(
        of: find.bySemanticsLabel('Stop generating'),
        matching: find.byType(Material),
      ),
    );
    expect(stop.color, AITheme.light().composerSendColor);
  });
}

// The remove control's 20 circle.
final _removeBadge = find.byWidgetPredicate(
  (widget) =>
      widget is Container &&
      widget.decoration is BoxDecoration &&
      (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
);

BoxDecoration _decorationOf(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

// The hairline around the photo: the edge of the shape the photo is clipped to.
BorderSide _photoEdge(WidgetTester tester) => tester
    .widgetList<Material>(find.ancestor(of: find.byType(Image), matching: find.byType(Material)))
    .map((material) => material.shape)
    .whereType<OutlinedBorder>()
    .first
    .side;
