import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/chat.dart' show StreamMessageComposerMediaAttachment;
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_translations.dart';

/// The row of photos queued in the composer, scrolling sideways, each with its remove control.
@internal
class ComposerAttachmentStrip extends StatelessWidget {
  const ComposerAttachmentStrip({super.key, required this.composer, required this.attachments});

  final MessageComposerController composer;
  final List<ComposerAttachment> attachments;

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
          key: ObjectKey(attachments[index]),
          attachment: attachments[index],
          onRemove: () => composer.removeAttachmentAt(index),
        ),
      ),
    );
  }
}

class _AttachmentThumbnail extends StatelessWidget {
  const _AttachmentThumbnail({super.key, required this.attachment, required this.onRemove});

  static const slotSize = 80.0;

  final ComposerAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return StreamMessageComposerMediaAttachment(
      onRemovePressed: onRemove,
      semanticLabel: AITranslations.of(context).attachedPhoto,
      child: _AttachmentPreview(attachment: attachment),
    );
  }
}

/// A queued attachment's photo.
///
/// Shows [ComposerAttachment.bytes] at once, and reads an attachment that has only a loader, so
/// a photo picked as a file shows too. A placeholder stands in while it reads, and stays if the
/// read fails or what it read is not a photo.
class _AttachmentPreview extends StatefulWidget {
  const _AttachmentPreview({required this.attachment});

  static const _photoSize = 72.0;

  final ComposerAttachment attachment;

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
        // The placeholder stays and the send reports the photo; this tells the developer why.
        onError: (Object error) {
          if (kDebugMode) debugPrint('Could not read ${attachment.name} for its preview: $error');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final placeholder = Container(
      color: colors.backgroundSurfaceSubtle,
      alignment: Alignment.center,
      child: Icon(context.streamIcons.image, color: colors.textSecondary),
    );
    final bytes = _bytes;
    if (bytes == null) return placeholder;
    // Decoded near the size it is shown rather than at the camera's. The tile crops the photo to
    // a square, so its shorter side has to cover the tile: fitting it in three tiles' worth keeps
    // that sharp up to a 3:1 panorama.
    final decodeSize = (_AttachmentPreview._photoSize * MediaQuery.devicePixelRatioOf(context) * 3)
        .round();
    return Image(
      image: ResizeImage(
        MemoryImage(bytes),
        width: decodeSize,
        height: decodeSize,
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
