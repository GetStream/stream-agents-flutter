import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';

const _generic = Icons.circle_outlined;

// Shows an `Icon` of [name] and [category].
Future<void> _pump(WidgetTester tester, String name, [String? category]) async {
  final arguments = [jsonEncode(name), if (category != null) jsonEncode(category)].join(', ');
  await pumpReply(tester, 'root = Card([Icon($arguments)])');
}

// The icon an `Icon` of [name] and [category] draws.
Future<IconData?> _iconOf(WidgetTester tester, String name, [String? category]) async {
  await _pump(tester, name, category);
  return tester.widget<Icon>(find.byType(Icon)).icon;
}

// What an `Icon` of [name] reads as, or `null` when it is left out of the
// semantics.
Future<String?> _labelOf(WidgetTester tester, String name) async {
  await _pump(tester, name);
  final labelled = find.ancestor(
    of: find.byType(Icon),
    matching: find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.image == true),
  );
  if (labelled.evaluate().isEmpty) return null;
  return tester.widget<Semantics>(labelled.first).properties.label;
}

void main() {
  final icons = StreamTheme.light().icons;

  group('the icon an Icon draws', () {
    testWidgets('finds a name in any case with spaces around it', (tester) async {
      expect(await _iconOf(tester, '  Arrow-Right '), icons.arrowRight);
    });

    testWidgets('drops the numeric parts of a name, and then its last parts one at a time', (tester) async {
      expect(await _iconOf(tester, 'trash-2-big'), icons.delete);
      expect(await _iconOf(tester, 'arrow-up-right-big-thing'), icons.arrowUpRight);
    });

    testWidgets('finds the icons of names that mean the opposite of a shorter one', (tester) async {
      expect(await _iconOf(tester, 'lock-open'), icons.unlock);
      expect(await _iconOf(tester, 'mic-off'), icons.voiceOffFill);
      expect(await _iconOf(tester, 'video-off'), icons.videoOffFill);
      expect(await _iconOf(tester, 'phone-off'), icons.phoneDownFill);
      expect(await _iconOf(tester, 'bell-off'), icons.bellOff);
      expect(await _iconOf(tester, 'folder-open'), icons.folder);
    });

    testWidgets('draws no shorter icon for a name with an off, open, x or minus part', (tester) async {
      expect(await _iconOf(tester, 'eye-off'), _generic);
      expect(await _iconOf(tester, 'lock-keyhole-off'), _generic);
      expect(await _iconOf(tester, 'user-open'), _generic);
      expect(await _iconOf(tester, 'trash-x'), _generic);
      expect(await _iconOf(tester, 'user-circle-minus'), _generic);
      expect(await _iconOf(tester, 'eye-off', 'security'), icons.shield);
    });

    testWidgets(
      'finds the icon of a category when the name finds none, and a generic one for an unknown category',
      (tester) async {
        expect(await _iconOf(tester, 'zzz', 'Mail'), icons.send);
        expect(await _iconOf(tester, 'zzz', 'nope'), _generic);
        expect(await _iconOf(tester, 'zzz'), _generic);
      },
    );

    testWidgets('finds an icon for the category of every one of the categories', (tester) async {
      const categories = [
        'accessibility',
        'account',
        'arrows',
        'buildings',
        'charts',
        'communication',
        'development',
        'files',
        'finance',
        'layout',
        'mail',
        'notifications',
        'people',
        'photography',
        'security',
        'social',
        'sports',
        'text',
        'time',
        'navigation',
        'multimedia',
        'devices',
        'tools',
        'weather',
      ];
      for (final category in categories) {
        // Neither none nor the generic one.
        expect(await _iconOf(tester, 'zzz', category), allOf(isNotNull, isNot(_generic)), reason: category);
      }
    });

    testWidgets('maps the names the design system has an icon for', (tester) async {
      expect(await _iconOf(tester, 'paperclip'), icons.attachment);
      expect(await _iconOf(tester, 'sun'), icons.lightMode);
      expect(await _iconOf(tester, 'moon'), icons.darkMode);
      expect(await _iconOf(tester, 'chart-line'), icons.statsFill);
      expect(await _iconOf(tester, 'chart-pie'), icons.statsFill);
    });

    testWidgets('looks no further than a name of 64 characters', (tester) async {
      expect(await _iconOf(tester, 'check-${'x' * 70}'), _generic);
    });
  });

  group('what an Icon reads as', () {
    testWidgets('its name without its numeric parts', (tester) async {
      expect(await _labelOf(tester, 'Trash-2'), 'trash');
      expect(await _labelOf(tester, 'arrow_up.right'), 'arrow up right');
    });

    testWidgets('nothing when nothing is left of its name', (tester) async {
      expect(await _labelOf(tester, '2'), isNull);
      expect(await _labelOf(tester, ''), isNull);
    });
  });
}
