// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamNetworkImage, StreamThemeExtension;

import '../message_attachments_theme.dart';

/// One image of a sent message, cropped to fill a card with rounded corners, a hairline edge and a
/// shadow.
class ImageCard extends StatelessWidget {
  /// Creates an [ImageCard].
  const ImageCard({super.key, required this.image, this.size, this.isPending = false});

  /// The image to show.
  final MessageAttachment image;

  /// The card's size. Without one, the card takes the image's own shape, within its constraints,
  /// once the image loads.
  final Size? size;

  /// Whether the message is still being sent: an image with neither bytes nor a URL is then still
  /// being read, and shows a photo placeholder rather than a broken image.
  final bool isPending;

  // An image from bytes, or without a size, is decoded to fit a square of this side. That keeps
  // one up to 1.6:1 sharp in a stack's card, which crops it to fill 256 of height.
  static const _decodeSide = 420.0;

  @override
  Widget build(BuildContext context) {
    final theme = MessageAttachmentsTheme.of(context);
    final colors = context.streamColorScheme;
    final radius = BorderRadius.all(context.streamRadius.xxl);

    return SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.imagePlaceholderColor ?? colors.backgroundSurfaceSubtle,
          borderRadius: radius,
          boxShadow: context.streamBoxShadow.elevation3,
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: colors.borderOpacitySubtle),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: _picture(context, iconColor: theme.iconColor ?? colors.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _picture(BuildContext context, {required Color iconColor}) {
    final decodeSide = (_decodeSide * MediaQuery.devicePixelRatioOf(context)).round();
    Widget placeholder([IconData? icon]) =>
        AspectRatio(aspectRatio: 1, child: icon == null ? null : Icon(icon, color: iconColor));

    if (image.bytes case final bytes?) {
      return Image(
        image: ResizeImage(
          MemoryImage(bytes),
          width: decodeSide,
          height: decodeSide,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
            frame == null && !wasSynchronouslyLoaded ? placeholder() : child,
        errorBuilder: (_, _, _) => placeholder(Icons.broken_image_outlined),
      );
    }
    if (image.url case final url?) {
      return StreamNetworkImage(
        url.toString(),
        // An image that failed as its URL expired loads again from a new one.
        key: ValueKey(url),
        cacheKey: _cacheKeyOf(url),
        width: size?.width,
        height: size?.height,
        cacheWidth: size == null ? decodeSide : null,
        cacheHeight: size == null ? decodeSide : null,
        fit: BoxFit.cover,
        placeholderBuilder: (_) => placeholder(),
        errorBuilder: (_, _, _) => placeholder(Icons.broken_image_outlined),
      );
    }
    return placeholder(isPending ? context.streamIcons.image : Icons.broken_image_outlined);
  }
}

// A Stream image's URL carries a signature that expires. The key leaves it out, so the image is not
// downloaded again once its URL is signed anew.
String _cacheKeyOf(Uri url) {
  if (!isStreamImageUrl(url)) return url.toString();
  return url
      .replace(
        queryParameters: {
          for (final MapEntry(:key, :value) in url.queryParameters.entries)
            if (const {'crop', 'h', 'resize', 'w'}.contains(key)) key: value,
        },
      )
      .toString();
}

/// Whether [url] is of an image Stream stores, whose query holds its size and its signature.
bool isStreamImageUrl(Uri url) => url.host.endsWith('.stream-io-cdn.com');
