import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/chat.dart'
    show
        StreamMessageComposerAttachmentTheme,
        StreamMessageComposerAttachmentThemeData,
        StreamMessageComposerMediaAttachment,
        StreamMessageComposerMediaAttachmentTheme,
        StreamMessageComposerMediaAttachmentThemeData;
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamComponentBuilders, StreamComponentFactory, StreamTheme;

import 'ai_theme.dart';

/// The row of photos queued in the composer, scrolling sideways, each with its remove control.
@internal
class ComposerAttachmentStrip extends StatelessWidget {
  const ComposerAttachmentStrip({super.key, required this.composer, required this.attachments});

  final MessageComposerController composer;
  final List<ComposerAttachment> attachments;

  // The Agent SDK design's attachments tray: 8 around the strip but below it, 8 between slots.
  static const _trayPadding = EdgeInsets.fromLTRB(8, 8, 8, 0);
  static const _slotGap = 8.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _trayPadding.vertical + _AttachmentThumbnail.slotSize,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: _trayPadding,
        itemCount: attachments.length,
        separatorBuilder: (_, _) => const SizedBox(width: _slotGap),
        itemBuilder: (context, index) => _AttachmentThumbnail(
          attachment: attachments[index],
          onRemove: () => composer.removeAttachmentAt(index),
        ),
      ),
    );
  }
}

/// One queued photo as the Agent SDK design draws it ("Core / Mobile / Attachment / Media
/// Thumbnail"): a 72 photo with a 12 corner and a hairline edge, 4 inside its 80 slot, and a
/// remove control on the slot's corner.
///
/// stream_core_flutter's [StreamMessageComposerMediaAttachment] draws it, as an implementation
/// detail: its colors come from [AITheme], and [_CoreTileScope] keeps the app's own Stream theme
/// and component factory away from it, so nothing an app sets reaches it but [AITheme].
class _AttachmentThumbnail extends StatelessWidget {
  const _AttachmentThumbnail({required this.attachment, required this.onRemove});

  static const slotSize = 80.0;
  static const _photoSize = 72.0;

  final ComposerAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return _CoreTileScope(
      child: StreamMessageComposerMediaAttachment(
        onRemovePressed: onRemove,
        semanticLabel: attachment.name,
        child: _AttachmentPreview(attachment: attachment, size: _photoSize),
      ),
    );
  }
}

/// Gives the stream_core_flutter widgets under it core's defaults for the app's brightness, with
/// the photo edge and remove control colored from [AITheme].
///
/// It shadows any [StreamTheme], [StreamComponentFactory] and composer attachment themes an app
/// has set, so core stays an implementation detail: dropping it for a widget of our own would
/// change nothing an app can see or set.
class _CoreTileScope extends StatelessWidget {
  const _CoreTileScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aiTheme = AITheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = (isDark ? StreamColorScheme.dark() : StreamColorScheme.light()).copyWith(
      borderOpacitySubtle: aiTheme.composerAttachmentBorderColor,
      backgroundInverse: aiTheme.composerAttachmentRemoveBackgroundColor,
      borderOnInverse: aiTheme.composerAttachmentRemoveBorderColor,
      textOnInverse: aiTheme.composerAttachmentRemoveIconColor,
    );
    final streamTheme = StreamTheme(brightness: theme.brightness, colorScheme: colorScheme);
    return Theme(
      data: theme.copyWith(
        extensions: [
          for (final extension in theme.extensions.values)
            if (extension is! StreamTheme) extension,
          streamTheme,
        ],
      ),
      child: StreamComponentFactory(
        builders: StreamComponentBuilders(),
        child: StreamMessageComposerAttachmentTheme(
          data: const StreamMessageComposerAttachmentThemeData(),
          child: StreamMessageComposerMediaAttachmentTheme(
            data: const StreamMessageComposerMediaAttachmentThemeData(),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A queued attachment's photo, [size] square.
///
/// Shows [ComposerAttachment.bytes] at once, and reads an attachment that has only a loader, so
/// a photo picked as a file shows too. A placeholder stands in while it reads, and stays if the
/// read fails or what it read is not a photo.
class _AttachmentPreview extends StatefulWidget {
  const _AttachmentPreview({required this.attachment, required this.size});

  final ComposerAttachment attachment;
  final double size;

  @override
  State<_AttachmentPreview> createState() => _AttachmentPreviewState();
}

class _AttachmentPreviewState extends State<_AttachmentPreview> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_AttachmentPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.attachment, widget.attachment)) _load();
  }

  void _load() {
    final attachment = widget.attachment;
    _bytes = attachment.loadedBytes;
    if (_bytes != null) return;
    unawaited(
      attachment.readAsBytes().then<void>(
        (bytes) {
          if (!mounted || !identical(widget.attachment, attachment) || bytes.isEmpty) return;
          setState(() => _bytes = bytes);
        },
        // The placeholder already says there is a photo here that cannot be shown.
        onError: (Object _) {},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aiTheme = AITheme.of(context);
    final placeholder = Container(
      width: widget.size,
      height: widget.size,
      color: aiTheme.surfaceSubtleColor,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: aiTheme.textSecondaryColor),
    );
    final bytes = _bytes;
    if (bytes == null) return placeholder;
    // Decoded near the size it is shown rather than at the camera's. The tile crops the photo to
    // a square, so its shorter side has to cover the tile: fitting it in three tiles' worth keeps
    // that sharp up to a 3:1 panorama.
    final decodeSize = (widget.size * MediaQuery.devicePixelRatioOf(context) * 3).round();
    return Image(
      image: ResizeImage(
        MemoryImage(bytes),
        width: decodeSize,
        height: decodeSize,
        policy: ResizeImagePolicy.fit,
      ),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
