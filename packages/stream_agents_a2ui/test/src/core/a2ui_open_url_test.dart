import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets("an action's openUrl opens an https link with the host", (tester) async {
    final surface = await pumpSurface(tester, components: _linkButton('https://example.com/menu'));

    await _open(tester);

    expect(surface.links, [Uri.parse('https://example.com/menu')]);
  });

  testWidgets("an action's openUrl opens an http link", (tester) async {
    final surface = await pumpSurface(tester, components: _linkButton('http://example.com/menu'));

    await _open(tester);

    expect(surface.links, [Uri.parse('http://example.com/menu')]);
  });

  testWidgets("an action's openUrl opens the link the data model holds", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: _linkButton({'@path': '/link'}),
      data: {'link': 'https://example.com/booked'},
    );

    await _open(tester);

    expect(surface.links, [Uri.parse('https://example.com/booked')]);
  });

  // The host decides whether these open, from its link schemes.
  for (final link in ['mailto:ada@example.com', 'mailto:', 'MAILTO:ada@example.com', 'tel:+3590000000']) {
    testWidgets("an action's openUrl hands $link to the host", (tester) async {
      final opened = <Uri>[];
      await _pumpLink(tester, link, opened: opened, linkSchemes: {...AIUIHost.defaultLinkSchemes, 'tel'});

      await _open(tester);

      expect(opened, [Uri.parse(link)]);
    });
  }

  for (final link in ['javascript:alert(1)', 'file:///etc/passwd', 'intent://scan/#Intent;end']) {
    testWidgets("an action's openUrl doesn't open $link, though the host would", (tester) async {
      final opened = <Uri>[];
      await _pumpLink(tester, link, opened: opened, linkSchemes: {'javascript', 'file', 'intent'});

      await _open(tester);

      expect(opened, isEmpty);
    });
  }

  testWidgets("an action's openUrl reports a link it doesn't open", (tester) async {
    final surface = await pumpSurface(tester, components: _linkButton('javascript:alert(1)'));

    await _open(tester);

    expect(surface.errors.single.message, contains('Unsupported URL scheme: javascript'));
  });

  testWidgets("an action opens its own link, not one in another component's property", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['link_text', 'button'],
        },
        {
          'id': 'link_text',
          'component': 'Text',
          'text': {
            '@call': 'openUrl',
            'args': {'url': 'https://example.com/menu'},
          },
        },
        ..._linkButton('https://example.com/other', id: 'button'),
      ],
    );

    await _open(tester);

    expect(surface.links, [Uri.parse('https://example.com/other')]);
  });

  testWidgets("openUrl in a component's property is reported", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Text',
          'text': {
            '@call': 'openUrl',
            'args': {'url': 'https://example.com/menu'},
          },
        },
      ],
    );

    expect(surface.errors.single.message, contains('requires user activation'));
  });

  testWidgets("the format functions use the app's locale", (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    await pumpSurface(tester, components: _price, data: {'price': 1234.5});

    expect(find.text('1.234,5'), findsOneWidget);
  });

  testWidgets('the format functions use en-US by default', (tester) async {
    await pumpSurface(tester, components: _price, data: {'price': 1234.5});

    expect(find.text('1,234.5'), findsOneWidget);
  });
}

const _price = [
  {
    'id': 'root',
    'component': 'Text',
    'text': {
      '@call': 'formatNumber',
      'args': {
        'value': {'@path': '/price'},
        'decimals': 1,
      },
    },
  },
];

// A button saying `Open` whose action opens [url].
List<Map<String, Object?>> _linkButton(Object url, {String id = 'root'}) {
  return [
    {
      'id': id,
      'component': 'Button',
      'child': '${id}_label',
      'action': {
        'functionCall': {
          '@call': 'openUrl',
          'args': {'url': url},
        },
      },
    },
    {'id': '${id}_label', 'component': 'Text', 'text': 'Open'},
  ];
}

// A button opening [link] through a host that opens [linkSchemes] into
// [opened].
Future<void> _pumpLink(
  WidgetTester tester,
  String link, {
  required List<Uri> opened,
  required Set<String> linkSchemes,
}) {
  final host = testHost(linkSchemes: linkSchemes, open: opened.add);
  return showReplies(tester, host, {
    'm': a2uiReply([createSurface(_linkButton(link))]),
  });
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pump();
}
