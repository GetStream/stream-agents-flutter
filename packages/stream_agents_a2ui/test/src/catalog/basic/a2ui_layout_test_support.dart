import 'package:flutter_test/flutter_test.dart';

// An image with [id], in a box of [variant]'s size: 24 by 24 for the default
// `icon`, 48 by 48 for `avatar`, described as [id]. It loads nothing when the
// test's `mediaUrl` gives no URL.
Map<String, Object?> iconImage(String id, {String variant = 'icon'}) => {
  'id': id,
  'component': 'Image',
  'url': 'https://example.com/$id.png',
  'description': id,
  'variant': variant,
};

// The box of the image with [id].
Finder imageBox(String id) => find.bySemanticsLabel(id);

// Where the box of the image with [id] is, from the top left of [of].
Offset imageOffset(WidgetTester tester, String id, Finder of) =>
    tester.getTopLeft(imageBox(id)) - tester.getTopLeft(of);
