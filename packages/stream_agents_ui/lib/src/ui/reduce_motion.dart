import 'package:flutter/widgets.dart';

/// Whether the device asks for less motion.
///
/// Android's "Remove animations" and iOS's Reduce Motion arrive through different flags.
bool isMotionReduced(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
    (View.maybeOf(context)?.platformDispatcher.accessibilityFeatures.reduceMotion ?? false);
