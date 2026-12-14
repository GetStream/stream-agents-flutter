import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/composer_media_picker.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

class _FakePicker extends ComposerMediaPicker {
  _FakePicker({this.camera = true});

  final bool camera;
  final pickLimits = <int>[];

  @override
  Future<bool> hasCamera() async => camera;

  @override
  Future<ComposerAttachment?> takePhoto() async =>
      ComposerAttachment.fromBytes(name: 'camera.jpg', bytes: Uint8List(0));

  @override
  Future<List<ComposerAttachment>> pickPhotos({required int limit}) async {
    pickLimits.add(limit);
    return [
      ComposerAttachment.fromBytes(name: 'a.jpg', bytes: Uint8List(0)),
      ComposerAttachment.fromBytes(name: 'b.jpg', bytes: Uint8List(0)),
    ];
  }
}

const _thinkHarder = ChatOption(id: 'think', text: 'Think harder', description: 'Takes longer');

Future<void> _pumpComposer(WidgetTester tester, MessageComposerController composer) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        bottomNavigationBar: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Add attachments'));
  await tester.pumpAndSettle();
}

void main() {
  late _FakePicker picker;
  final realPicker = ComposerMediaPicker.instance;

  setUp(() => ComposerMediaPicker.instance = picker = _FakePicker());
  tearDown(() => ComposerMediaPicker.instance = realPicker);

  testWidgets('the menu opens above the button: Camera, then Photos, then the chat options', (
    tester,
  ) async {
    final composer = MessageComposerController(chatOptions: const [_thinkHarder]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);
    await _openMenu(tester);

    final button = tester.getRect(find.byTooltip('Dismiss'));
    final camera = tester.getRect(find.text('Camera'));
    final photos = tester.getRect(find.text('Photos'));
    final option = tester.getRect(find.text('Think harder'));
    expect(camera.bottom, lessThanOrEqualTo(photos.top));
    expect(photos.bottom, lessThanOrEqualTo(option.top));
    expect(option.bottom, lessThan(button.top));
  });

  testWidgets('tapping outside the menu closes it', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Photos'), findsNothing);
  });

  testWidgets('Photos asks for what the composer still takes and adds the picks', (tester) async {
    final composer = MessageComposerController(maxAttachments: 5)
      ..addAttachments([ComposerAttachment.fromBytes(name: 'first.jpg', bytes: Uint8List(0))]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tap(find.text('Photos'));
    await tester.pumpAndSettle();

    expect(picker.pickLimits, [4]);
    expect(composer.attachments.map((a) => a.name), ['first.jpg', 'a.jpg', 'b.jpg']);
  });

  testWidgets('Camera adds the photo taken, and shows only where there is a camera', (
    tester,
  ) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    expect(composer.attachments.map((a) => a.name), ['camera.jpg']);

    ComposerMediaPicker.instance = _FakePicker(camera: false);
    final withoutCamera = MessageComposerController();
    addTearDown(withoutCamera.dispose);
    await tester.pumpWidget(const SizedBox());
    await _pumpComposer(tester, withoutCamera);
    await _openMenu(tester);
    expect(find.text('Camera'), findsNothing);
  });
}
