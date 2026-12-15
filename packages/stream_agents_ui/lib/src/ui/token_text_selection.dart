// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoTheme;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

/// Colors the cursor, selection and handles of the text below it with `accentPrimary`, rather
/// than with the app's Material color scheme.
///
/// The handles on iOS and macOS come from the [CupertinoTheme] rather than the
/// [TextSelectionTheme], so both are set.
@internal
class TokenTextSelection extends StatelessWidget {
  const TokenTextSelection({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = context.streamColorScheme.accentPrimary;
    return CupertinoTheme(
      data: CupertinoTheme.of(context).copyWith(selectionHandleColor: accent),
      child: TextSelectionTheme(
        data: TextSelectionThemeData(
          cursorColor: accent,
          selectionColor: accent.withValues(alpha: 0.3),
          selectionHandleColor: accent,
        ),
        child: child,
      ),
    );
  }
}
