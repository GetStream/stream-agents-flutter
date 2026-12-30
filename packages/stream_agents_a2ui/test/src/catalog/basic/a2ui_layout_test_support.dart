import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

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

// The nearest render box that holds both [a] and [b]: the row, column or list
// they are children of.
RenderBox flexHolding(WidgetTester tester, Finder a, Finder b) {
  final aboveB = <RenderObject>{};
  for (RenderObject? node = tester.renderObject(b); node != null; node = node.parent) {
    aboveB.add(node);
  }
  RenderObject? node = tester.renderObject(a);
  while (!aboveB.contains(node)) {
    node = node!.parent;
  }
  return node! as RenderBox;
}

// The basic catalog with `Icon` and `TextField` drawn as boxes: see [box].
final A2UICatalog boxCatalog = A2UICatalog.basic.replacing('Icon', _buildBox).replacing('TextField', _buildBox);

// A component of [boxCatalog] with [id], drawn as a box [width] by [height]
// that takes the whole length it is given where that length has a limit, and
// can be as narrow as [least], or [width] without it. As a `TextField`
// ([fills]), it fills the width it is given as a text field does.
Map<String, Object?> box(
  String id, {
  double width = 0,
  double height = 0,
  double? least,
  num? weight,
  bool fills = false,
}) => {
  'id': id,
  if (fills) ...{'component': 'TextField', 'label': id, 'value': ''} else ...{'component': 'Icon', 'name': 'star'},
  'width': width,
  'height': height,
  'least': ?least,
  'weight': ?weight,
};

// Where the box with [id] is.
Rect boxRect(WidgetTester tester, String id) => tester.getRect(find.byKey(_BoxKey(id)));

Widget _buildBox(BuildContext context, A2UIComponentScope scope) {
  final width = scope.number('width') ?? 0;
  return _Box(
    key: _BoxKey(scope.id),
    size: Size(width, scope.number('height') ?? 0),
    least: scope.number('least') ?? width,
  );
}

class _BoxKey extends ValueKey<String> {
  const _BoxKey(super.value);
}

class _Box extends LeafRenderObjectWidget {
  const _Box({super.key, required this.size, required this.least});

  final Size size;
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBox(size, least);
}

class _RenderBox extends RenderBox {
  _RenderBox(this._natural, this._least);

  final Size _natural;
  final double _least;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : _natural.width,
      constraints.hasBoundedHeight ? constraints.maxHeight : _natural.height,
    ),
  );

  @override
  double computeMinIntrinsicWidth(double height) => _least;

  @override
  double computeMaxIntrinsicWidth(double height) => _natural.width;

  @override
  double computeMinIntrinsicHeight(double width) => _natural.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _natural.height;

  @override
  void performLayout() => size = computeDryLayout(constraints);
}
