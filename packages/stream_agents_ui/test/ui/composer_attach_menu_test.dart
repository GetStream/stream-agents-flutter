import 'dart:async';

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/composer_attach_menu.dart';
import 'package:stream_agents_ui/src/ui/composer_media_picker.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

class _FakePicker extends ComposerMediaPicker {
  _FakePicker({this.camera = true, this.photo});

  final bool camera;
  final Future<ComposerAttachment?> Function()? photo;
  final pickLimits = <int>[];

  @override
  Future<bool> hasCamera() async => camera;

  @override
  Future<ComposerAttachment?> takePhoto() async =>
      await photo?.call() ?? ComposerAttachment.fromBytes(name: 'camera.jpg', bytes: Uint8List(0));

  @override
  Future<List<ComposerAttachment>> pickPhotos({required int limit}) async {
    pickLimits.add(limit);
    return [
      ComposerAttachment.fromBytes(name: 'a.jpg', bytes: Uint8List(0)),
      ComposerAttachment.fromBytes(name: 'b.jpg', bytes: Uint8List(0)),
    ];
  }
}

const _thinkHarder = ChatOption(id: 'think', title: 'Think harder', description: 'Takes longer');

Future<void> _pumpComposer(
  WidgetTester tester,
  MessageComposerController composer, {
  bool enabled = true,
  AIAttachmentPicker? onPickAttachments,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        bottomNavigationBar: MessageComposer.standalone(
          controller: composer,
          onSend: (_, _, _) {},
          enabled: enabled,
          onPickAttachments: onPickAttachments,
        ),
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

  testWidgets('an option shows its title in the menu and its short title once picked', (
    tester,
  ) async {
    final composer = MessageComposerController(
      chatOptions: const [ChatOption(id: 'think', title: 'Think harder', shortTitle: 'Think')],
    );
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);
    await _openMenu(tester);
    expect(find.text('Think harder'), findsOneWidget);

    await tester.tap(find.text('Think harder'));
    await tester.pumpAndSettle();

    expect(find.text('Think harder'), findsNothing);
    expect(find.text('Think'), findsOneWidget);
  });

  testWidgets('an option with no short title shows its title once picked', (tester) async {
    final composer = MessageComposerController(chatOptions: const [_thinkHarder]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    composer.selectChatOption(_thinkHarder);
    await tester.pumpAndSettle();

    expect(find.text('Think harder'), findsOneWidget);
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

  testWidgets('closing the menu fades it out over a moment instead of removing it at once', (
    tester,
  ) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    final fades = find.ancestor(of: find.text('Photos'), matching: find.byType(FadeTransition));
    final opacities = tester.widgetList<FadeTransition>(fades).map((fade) => fade.opacity.value);
    expect(opacities, contains(inExclusiveRange(0, 1)));

    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsNothing);
  });

  testWidgets('with animations disabled the menu still fades out, without shrinking', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);
    await _openMenu(tester);
    final photos = find.text('Photos');
    final open = tester.getRect(photos);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(tester.getRect(photos), open);
    final fades = find.ancestor(of: photos, matching: find.byType(FadeTransition));
    final opacities = tester.widgetList<FadeTransition>(fades).map((fade) => fade.opacity.value);
    expect(opacities, contains(inExclusiveRange(0, 1)));

    await tester.pumpAndSettle();
    expect(photos, findsNothing);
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

  testWidgets('the menu closes when the composer is disabled', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await _pumpComposer(tester, composer, enabled: false);
    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the menu opens and stays open while the agent replies', (tester) async {
    final composer = MessageComposerController(chatOptions: const [_thinkHarder]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);
    composer.setGenerating(true);
    await tester.pump();

    await _openMenu(tester);
    expect(find.text('Photos'), findsOneWidget);

    composer.setGenerating(false);
    await tester.pumpAndSettle();
    composer.setGenerating(true);
    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsOneWidget);

    await tester.tap(find.text('Think harder'));
    await tester.pumpAndSettle();
    expect(composer.selectedChatOption, _thinkHarder);
  });

  testWidgets('with the composer full, Photos and Camera add nothing', (tester) async {
    final composer = MessageComposerController(maxAttachments: 1)
      ..addAttachments([ComposerAttachment.fromBytes(name: 'first.jpg', bytes: Uint8List(0))]);
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tap(find.text('Photos'));
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();

    expect(picker.pickLimits, isEmpty);
    expect(composer.attachments.map((a) => a.name), ['first.jpg']);
  });

  testWidgets('back closes the menu, and a second back leaves the screen', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const SizedBox()));
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          bottomNavigationBar: MessageComposer.standalone(
            controller: composer,
            onSend: (_, _, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openMenu(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsNothing);
    expect(find.byTooltip('Add attachments'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add attachments'), findsNothing);
  });

  testWidgets('an app picker gets the room left, and one that picks nothing adds nothing', (
    tester,
  ) async {
    final composer = MessageComposerController(maxAttachments: 3);
    addTearDown(composer.dispose);
    final limits = <int>[];
    for (final result in [null, const <ComposerAttachment>[]]) {
      await _pumpComposer(
        tester,
        composer,
        onPickAttachments: (_, limit) async {
          limits.add(limit);
          return result;
        },
      );
      await _openMenu(tester);
      await tester.tap(find.text('Photos'));
      await tester.pumpAndSettle();
    }

    expect(limits, [3, 3]);
    expect(composer.attachments, isEmpty);
  });

  testWidgets("the send button's place shows the slot, send, or stop", (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    Future<void> pump() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MessageComposer.standalone(
              controller: composer,
              onSend: (_, _, _) {},
              onStop: () {},
              trailingBuilder: (_, _) => const Icon(Icons.graphic_eq, key: Key('voice')),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump();
    expect(find.byKey(const Key('voice')), findsOneWidget);

    composer.text = 'Hi';
    await tester.pump();
    expect(find.byKey(const Key('voice')), findsNothing);
    expect(find.byTooltip('Send'), findsOneWidget);

    composer
      ..text = ''
      ..setGenerating(true);
    await tester.pump();
    expect(find.byTooltip('Stop generating'), findsOneWidget);
  });

  testWidgets('Escape closes the menu', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Photos'), findsNothing);
  });

  testWidgets('the menu opens below a field with no room above it, and opens above one taller '
      'than the room', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Align(
            alignment: Alignment.topCenter,
            // The field starts at the top of the screen, with no room above it.
            child: Transform.translate(
              offset: const Offset(0, -8),
              child: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await _openMenu(tester);
    final field = tester.getRect(find.byTooltip('Dismiss'));
    expect(tester.getRect(find.text('Photos')).top, greaterThan(field.bottom));

    // The keyboard stops 6 under the field, less than the menu's gap: no room on either side.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    tester.view.viewInsets = FakeViewPadding(bottom: 600 - field.bottom - 6);
    await tester.pumpAndSettle();
    await _openMenu(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clicking the ✕ with a mouse keeps the field focused', (tester) async {
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await _openMenu(tester);
    await tester.tap(find.byTooltip('Dismiss'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(find.text('Photos'), findsNothing);
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
  });

  testWidgets('a themed item changes while disabled, and the check takes checkmarkColor', (
    tester,
  ) async {
    const enabled = Color(0xFF00FF00);
    const disabled = Color(0xFFFF0000);
    const check = Color(0xFF0000FF);
    Color byState(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled) ? disabled : enabled;
    final composer = MessageComposerController(maxAttachments: 1, chatOptions: const [_thinkHarder])
      ..addAttachments([ComposerAttachment.fromBytes(name: 'first.jpg', bytes: Uint8List(0))])
      ..toggleChatOption(_thinkHarder);
    addTearDown(composer.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AttachMenuTheme(
            data: AttachMenuThemeData(
              iconColor: WidgetStateProperty.resolveWith(byState),
              optionTitleStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(color: byState(states)),
              ),
              checkmarkColor: check,
            ),
            child: MessageComposer.standalone(controller: composer, onSend: (_, _, _) {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await _openMenu(tester);

    Finder inMenu(Finder finder) =>
        find.descendant(of: find.byType(ComposerAttachMenu), matching: finder);
    Finder row(String title) =>
        inMenu(find.ancestor(of: find.text(title), matching: find.byType(Row))).first;
    Color? iconIn(String title) => tester
        .widget<Icon>(find.descendant(of: row(title), matching: find.byType(Icon)).first)
        .color;
    Color? titleIn(String title) => tester.widget<Text>(inMenu(find.text(title))).style?.color;
    expect(iconIn('Photos'), disabled);
    expect(titleIn('Photos'), disabled);
    expect(iconIn('Think harder'), enabled);
    expect(titleIn('Think harder'), enabled);
    expect(find.byWidgetPredicate((w) => w is Icon && w.color == check), findsOneWidget);
  });

  testWidgets('a photo taken still lands in the composer once its button is gone', (tester) async {
    final taken = Completer<ComposerAttachment?>();
    ComposerMediaPicker.instance = _FakePicker(photo: () => taken.future);
    final composer = MessageComposerController();
    addTearDown(composer.dispose);
    await _pumpComposer(tester, composer);

    await _openMenu(tester);
    await tester.tap(find.text('Camera'));
    await tester.pumpWidget(const SizedBox());
    taken.complete(ComposerAttachment.fromBytes(name: 'late.jpg', bytes: Uint8List(0)));
    await tester.pump();

    expect(composer.attachments.map((a) => a.name), ['late.jpg']);
  });

  testWidgets('a camera check that fails is tried again', (tester) async {
    const channel = MethodChannel('dev.fluttercommunity.plus/device_info');
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async {
      if (calls++ == 0) throw PlatformException(code: 'unavailable');
      return _iosDevice;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );
    final picker = ComposerMediaPicker();

    expect(await picker.hasCamera(), isFalse);
    expect(await picker.hasCamera(), isTrue);
    expect(await picker.hasCamera(), isTrue);
    expect(calls, 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

const _iosDevice = <String, Object?>{
  'name': 'iPhone',
  'systemName': 'iOS',
  'systemVersion': '26.0',
  'model': 'iPhone',
  'modelName': 'iPhone 18 Pro',
  'localizedModel': 'iPhone',
  'identifierForVendor': null,
  'freeDiskSize': 0,
  'totalDiskSize': 0,
  'isPhysicalDevice': true,
  'physicalRamSize': 0,
  'availableRamSize': 0,
  'isiOSAppOnMac': false,
  'isiOSAppOnVision': false,
  'utsname': {'sysname': '', 'nodename': '', 'release': '', 'version': '', 'machine': ''},
};
