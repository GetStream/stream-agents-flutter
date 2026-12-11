// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

/// Colors the cursor, selection and handles of the text below it with `accentPrimary`, rather
/// than with the app's Material color scheme.
@internal
class TokenTextSelection extends StatelessWidget {
  const TokenTextSelection({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = context.streamColorScheme.accentPrimary;
    return TextSelectionTheme(
      data: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.3),
        selectionHandleColor: accent,
      ),
      child: child,
    );
  }
}
