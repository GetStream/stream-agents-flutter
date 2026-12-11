import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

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
/// Thumbnail"): a 72 photo with a 12 corner and a hairline edge, 4 inside its slot, and a remove
/// control on the slot's corner, so the control stands 4 past the photo's top and right edges.
class _AttachmentThumbnail extends StatelessWidget {
  const _AttachmentThumbnail({required this.attachment, required this.onRemove});

  static const slotSize = 80.0;
  static const _inset = 4.0;
  static const _photoSize = slotSize - 2 * _inset;
  static const _radius = BorderRadius.all(Radius.circular(12));

  final ComposerAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final edge = AITheme.of(context).composerAttachmentBorderColor!;
    return SizedBox.square(
      dimension: slotSize,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(_inset),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: _radius,
                border: Border.all(color: edge),
              ),
              child: ClipRRect(
                borderRadius: _radius,
                child: _AttachmentPreview(attachment: attachment, size: _photoSize),
              ),
            ),
          ),
          Positioned(top: 0, right: 0, child: _RemoveAttachmentButton(onPressed: onRemove)),
        ],
      ),
    );
  }
}

/// The design's remove control ("Core / Mobile / Attachment / Remove Button"): a 20 circle with a
/// 2 ring and a small cross, pinned to the top right of a 48 target.
///
/// Its colors come from [AITheme]: by default it is solid and inverts with the appearance (black
/// on white in light, white on black in dark), so its ring sets it apart from any photo under it.
class _RemoveAttachmentButton extends StatelessWidget {
  const _RemoveAttachmentButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final aiTheme = AITheme.of(context);
    final fill = aiTheme.composerAttachmentRemoveBackgroundColor!;
    final ring = aiTheme.composerAttachmentRemoveBorderColor!;
    final cross = aiTheme.composerAttachmentRemoveIconColor!;
    return Semantics(
      button: true,
      label: 'Remove attachment',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 48,
          child: Align(
            alignment: Alignment.topRight,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: ring, width: 2),
              ),
              alignment: Alignment.center,
              child: CustomPaint(size: const Size.square(16), painter: _SmallCrossPainter(cross)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The design's "Icon/xmark-small": two 1.5 strokes with round caps from 5.2 to 10.8 in a 16 box.
class _SmallCrossPainter extends CustomPainter {
  const _SmallCrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 16;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * scale
      ..strokeCap = StrokeCap.round;
    const near = 5.2;
    const far = 10.8;
    canvas
      ..drawLine(const Offset(far, near) * scale, const Offset(near, far) * scale, paint)
      ..drawLine(const Offset(far, far) * scale, const Offset(near, near) * scale, paint);
  }

  @override
  bool shouldRepaint(_SmallCrossPainter oldDelegate) => oldDelegate.color != color;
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
