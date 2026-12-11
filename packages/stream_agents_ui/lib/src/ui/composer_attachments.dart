import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/chat.dart' show StreamMessageComposerMediaAttachment;
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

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
/// Thumbnail"), with stream_core_flutter's [StreamMessageComposerMediaAttachment]: a 72 photo
/// with a 12 corner and a hairline edge, 4 inside its 80 slot, and a remove control on the slot's
/// corner. Its colors come from the ambient `StreamTheme`.
class _AttachmentThumbnail extends StatelessWidget {
  const _AttachmentThumbnail({required this.attachment, required this.onRemove});

  static const slotSize = 80.0;
  static const _photoSize = 72.0;

  final ComposerAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return StreamMessageComposerMediaAttachment(
      onRemovePressed: onRemove,
      semanticLabel: attachment.name,
      child: _AttachmentPreview(attachment: attachment, size: _photoSize),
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
    final colors = context.streamColorScheme;
    final placeholder = Container(
      width: widget.size,
      height: widget.size,
      color: colors.backgroundSurfaceSubtle,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: colors.textSecondary),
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
