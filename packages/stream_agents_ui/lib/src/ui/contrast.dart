// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;

/// Black or white, whichever reads on [background].
///
/// For the foreground of a background an app sets on a component without setting the foreground
/// too. A background left to the design tokens takes the token that pairs with it, such as
/// `textOnAccent` on `accentPrimary`, instead.
@internal
Color contrastingForeground(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : Colors.black;
