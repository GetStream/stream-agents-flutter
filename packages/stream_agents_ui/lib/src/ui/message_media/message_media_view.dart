import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import '../ai_translations.dart';
import 'image_card.dart';
import 'image_stack.dart';

const _maxWidth = 280.0;
const _maxHeight = 320.0;

// The most of the conversation's width a single image takes.
const _columnShare = 0.8;

// An image flatter than 3:1, or taller than 1:3, is cropped to that.
const _widestRatio = 3.0;

/// The images of a sent message: one alone in its own shape, several as an [ImageStack].
class MessageMediaView extends StatelessWidget {
  /// Creates a [MessageMediaView].
  const MessageMediaView({
    super.key,
    required this.images,
    this.isPending = false,
    this.onImageTap,
  });

  /// The images to show.
  final List<MessageAttachment> images;

  /// Whether the message is still being sent.
  final bool isPending;

  /// Called with the image tapped, which in a stack is the one in front.
  final ValueChanged<MessageAttachment>? onImageTap;

  @override
  Widget build(BuildContext context) {
    if (images.length > 1) {
      return ImageStack(
        // Another message's images, told apart by their URL, start at the first.
        key: ValueKey((images.first.url?.path, images.length)),
        images: images,
        isPending: isPending,
        onImageTap: onImageTap,
      );
    }
    return _SingleImage(
      image: images.single,
      isPending: isPending,
      onTap: switch (onImageTap) {
        final onImageTap? => () => onImageTap(images.single),
        null => null,
      },
    );
  }
}

class _SingleImage extends StatefulWidget {
  const _SingleImage({required this.image, required this.isPending, required this.onTap});

  final MessageAttachment image;
  final bool isPending;
  final VoidCallback? onTap;

  @override
  State<_SingleImage> createState() => _SingleImageState();
}

class _SingleImageState extends State<_SingleImage> {
  // The size of an image held as bytes, read from their header.
  Size? _measured;

  @override
  void initState() {
    super.initState();
    unawaited(_measure(widget.image.bytes));
  }

  @override
  void didUpdateWidget(_SingleImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.image.bytes, oldWidget.image.bytes)) {
      _measured = null;
      unawaited(_measure(widget.image.bytes));
    }
  }

  // Decoding a camera's photo takes long enough to see the card change shape after it.
  Future<void> _measure(Uint8List? bytes) async {
    if (bytes == null) return;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final size = Size(descriptor.width.toDouble(), descriptor.height.toDouble());
      descriptor.dispose();
      buffer.dispose();
      if (mounted && identical(widget.image.bytes, bytes)) setState(() => _measured = size);
    } on Object {
      // The card still shows the image, or that it is broken.
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    final name = image.name?.trim() ?? '';
    return Semantics(
      container: true,
      image: true,
      label: name.isEmpty ? AITranslations.of(context).attachment : name,
      child: GestureDetector(
        onTap: widget.onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The message is inset by this much from the conversation's leading edge.
            final column = constraints.maxWidth + context.streamSpacing.xxxl;
            final maxWidth = math.min(_maxWidth, _columnShare * column);
            final box = BoxConstraints(
              minWidth: math.min(_maxHeight / _widestRatio, maxWidth),
              minHeight: maxWidth / _widestRatio,
              maxWidth: maxWidth,
              maxHeight: _maxHeight,
            );
            final natural = _sizeInUrlOf(image) ?? _measured;
            return ConstrainedBox(
              constraints: box,
              child: ExcludeSemantics(
                child: ImageCard(
                  image: image,
                  size: natural == null
                      ? null
                      : box.constrain(
                          applyBoxFit(BoxFit.contain, natural, box.biggest).destination,
                        ),
                  isPending: widget.isPending,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// Stream puts an image's original width and height in its URL.
Size? _sizeInUrlOf(MessageAttachment image) {
  final url = image.url;
  if (url == null || !isStreamImageUrl(url)) return null;
  final parameters = url.queryParameters;
  final width = double.tryParse(parameters['ow'] ?? '') ?? 0;
  final height = double.tryParse(parameters['oh'] ?? '') ?? 0;
  final size = Size(width, height);
  return size.isFinite && !size.isEmpty ? size : null;
}
