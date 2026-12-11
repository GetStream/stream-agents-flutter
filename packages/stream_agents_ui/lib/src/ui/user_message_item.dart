// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamNetworkImage, StreamThemeExtension;

import 'ai_theme.dart';
import 'ai_translations.dart';

/// Displays a user message bubble aligned to the trailing edge, with automatic rendering for image,
/// audio, video, and file attachments.
class UserMessageItem extends StatelessWidget {
  /// Creates an [UserMessageItem].
  const UserMessageItem({
    super.key,
    required this.text,
    this.attachments = const [],
    this.isPending = false,
    this.onAttachmentTap,
  });

  /// User message body text.
  final String text;

  /// Optional media and file attachments sent with the message.
  final List<MessageAttachment> attachments;

  /// Whether the message is still being sent. See [MessageAttachmentsView.isPending].
  final bool isPending;

  /// Optional tap handler for attachments.
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  @override
  Widget build(BuildContext context) {
    final aiTheme = AITheme.of(context);
    final colors = context.streamColorScheme;
    final bubbleColor = aiTheme.userBubbleColor ?? colors.backgroundSurfaceSubtle;
    final textStyle = TextStyle(
      color: colors.textPrimary,
      fontSize: 15,
      height: 1.45,
    ).merge(aiTheme.userBubbleTextStyle);
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.8;

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            if (attachments.isNotEmpty)
              MessageAttachmentsView(
                attachments: attachments,
                isPending: isPending,
                onAttachmentTap: onAttachmentTap,
              ),
            if (text.trim().isNotEmpty)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(6),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: SelectableText(text, style: textStyle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Renders a list of [MessageAttachment] items (images, audio, video, and file chips).
class MessageAttachmentsView extends StatelessWidget {
  /// Creates an [MessageAttachmentsView].
  const MessageAttachmentsView({
    super.key,
    required this.attachments,
    this.isPending = false,
    this.onAttachmentTap,
  });

  /// Attachments to render.
  final List<MessageAttachment> attachments;

  /// Whether the message is still being sent: a photo with neither bytes nor a URL is then still
  /// being read, and shows a photo placeholder rather than a broken image.
  final bool isPending;

  /// Optional tap callback for attachments.
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();

    final colors = context.streamColorScheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final attachment in attachments) _buildAttachment(context, attachment, colors),
      ],
    );
  }

  Widget _buildAttachment(
    BuildContext context,
    MessageAttachment attachment,
    StreamColorScheme colors,
  ) {
    if (attachment.kind == MessageAttachmentKind.image) {
      // Decoded near the size it is shown rather than at the camera's. The tile crops the photo
      // to a square, so its shorter side has to cover it: three tiles' worth keeps a 3:1
      // panorama sharp.
      final decodeSize = (_photoSide * MediaQuery.devicePixelRatioOf(context) * 3).round();
      final Widget image;
      if (attachment.bytes case final bytes?) {
        image = Image(
          image: ResizeImage(
            MemoryImage(bytes),
            width: decodeSize,
            height: decodeSize,
            policy: ResizeImagePolicy.fit,
          ),
          width: _photoSide,
          height: _photoSide,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _brokenImage(colors),
        );
      } else if (attachment.url case final url?) {
        image = StreamNetworkImage(
          url.toString(),
          width: _photoSide,
          height: _photoSide,
          cacheWidth: decodeSize,
          cacheHeight: decodeSize,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _brokenImage(colors),
        );
      } else {
        image = isPending ? _photoTile(colors, Icons.image_outlined) : _brokenImage(colors);
      }

      return GestureDetector(
        onTap: onAttachmentTap == null ? null : () => onAttachmentTap!(attachment),
        child: ClipRRect(borderRadius: BorderRadius.circular(12), child: image),
      );
    }

    final lastSegment = attachment.url?.pathSegments.lastOrNull?.trim();
    final label = attachment.name?.trim().isNotEmpty ?? false
        ? attachment.name!.trim()
        : (lastSegment != null && lastSegment.isNotEmpty
              ? lastSegment
              : AITranslations.of(context).attachment);

    final icon = switch (attachment.kind) {
      MessageAttachmentKind.video => Icons.videocam_outlined,
      MessageAttachmentKind.audio => Icons.audiotrack_outlined,
      _ => Icons.insert_drive_file_outlined,
    };

    return Material(
      color: colors.backgroundSurfaceSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAttachmentTap == null ? null : () => onAttachmentTap!(attachment),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(icon, size: 16, color: colors.textSecondary),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.textPrimary, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _photoSide = 140.0;

  Widget _brokenImage(StreamColorScheme colors) => _photoTile(colors, Icons.broken_image_outlined);

  Widget _photoTile(StreamColorScheme colors, IconData icon) => Container(
    width: _photoSide,
    height: _photoSide,
    color: colors.backgroundSurfaceSubtle,
    alignment: Alignment.center,
    child: Icon(icon, color: colors.textTertiary),
  );
}
