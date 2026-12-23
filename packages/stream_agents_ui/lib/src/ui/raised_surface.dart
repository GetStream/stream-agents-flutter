// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;

/// A bordered surface raised over the conversation, which casts a shadow in [shadowColor].
@internal
class RaisedSurface extends StatelessWidget {
  const RaisedSurface({
    super.key,
    required this.color,
    required this.borderColor,
    required this.borderRadius,
    required this.elevation,
    required this.shadowColor,
    this.clipBehavior = Clip.none,
    required this.child,
  });

  final Color color;
  final Color borderColor;
  final BorderRadius borderRadius;
  final double elevation;
  final Color shadowColor;
  final Clip clipBehavior;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor),
      ),
      child: Material(
        color: color,
        borderRadius: borderRadius,
        elevation: elevation,
        shadowColor: shadowColor,
        textStyle: DefaultTextStyle.of(context).style,
        clipBehavior: clipBehavior,
        child: child,
      ),
    );
  }
}
