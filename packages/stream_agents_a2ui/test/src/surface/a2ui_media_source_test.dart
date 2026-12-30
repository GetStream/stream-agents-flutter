import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../a2ui_test_app.dart';

// What a component's media loads from, given the URL the agent wrote.
void main() {
  testWidgets('a missing URL loads nothing, without asking the media function', (tester) async {
    final asked = <Uri>[];

    await _pumpImage(tester, null, _recording(asked));

    expect((source: _source(tester), asked: asked.length), (source: null, asked: 0));
  });

  testWidgets('an empty URL loads nothing, without asking the media function', (tester) async {
    final asked = <Uri>[];

    await _pumpImage(tester, '', _recording(asked));

    expect((source: _source(tester), asked: asked.length), (source: null, asked: 0));
  });

  testWidgets('a URL without a scheme loads nothing, without asking the media function', (tester) async {
    final asked = <Uri>[];

    await _pumpImage(tester, 'clip.png', _recording(asked));

    expect((source: _source(tester), asked: asked.length), (source: null, asked: 0));
  });

  testWidgets('a URL that does not parse loads nothing, without asking the media function', (tester) async {
    final asked = <Uri>[];

    await _pumpImage(tester, 'http://[', _recording(asked));

    expect((source: _source(tester), asked: asked.length), (source: null, asked: 0));
  });

  testWidgets('a URL with a scheme loads from what the media function gives', (tester) async {
    await _pumpImage(tester, 'https://example.com/clip.png', (url) => url.replace(host: 'proxy.example.com'));

    expect(_source(tester), 'https://proxy.example.com/clip.png');
  });

  testWidgets('a URL the media function refuses loads nothing', (tester) async {
    await _pumpImage(tester, 'https://example.com/clip.png', (url) => null);

    expect(_source(tester), isNull);
  });
}

// Shows an image the agent wrote with [url], or without one, loaded through
// [mediaUrl].
Future<void> _pumpImage(WidgetTester tester, String? url, A2UIMediaUrl mediaUrl) {
  return pumpSurface(
    tester,
    components: [
      {'id': 'root', 'component': 'Image', 'url': ?url},
    ],
    mediaUrl: mediaUrl,
  );
}

// The URL the image loads from, or `null` when it loads nothing.
String? _source(WidgetTester tester) {
  final images = tester.widgetList<StreamNetworkImage>(find.byType(StreamNetworkImage));
  return images.isEmpty ? null : images.single.props.url;
}

// A media function that lets every URL through and records it in [asked].
A2UIMediaUrl _recording(List<Uri> asked) {
  return (url) {
    asked.add(url);
    return url;
  };
}
