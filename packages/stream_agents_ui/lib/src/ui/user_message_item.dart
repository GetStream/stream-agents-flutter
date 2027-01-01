// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamNetworkImage, StreamThemeExtension;

import 'ai_translations.dart';
import 'conversation_theme.dart';
import 'message_attachments_theme.dart';
import 'message_media/message_media_view.dart';
import 'token_text_selection.dart';

/// A message the person sent, at the trailing edge: its images, then its other attachments, then
/// its text in a bubble.
///
/// One image shows in its own shape. Several show as a stack of cards to swipe through, over a
/// label that counts them.
///
/// A message with one image can't go in a parent that asks for intrinsic sizes, such as
/// [IntrinsicWidth].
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

  /// Whether the message is still being sent: a photo with neither bytes nor a URL is then still
  /// being read, and shows a photo placeholder rather than a broken image.
  final bool isPending;

  /// Optional tap handler for attachments. A tap on a stack of images gives the one in front.
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  @override
  Widget build(BuildContext context) {
    final images = [
      for (final attachment in attachments)
        if (attachment.kind == MessageAttachmentKind.image) attachment,
    ];
    final files = [
      for (final attachment in attachments)
        if (attachment.kind != MessageAttachmentKind.image) attachment,
    ];
    final hasText = text.trim().isNotEmpty;
    final theme = ConversationTheme.of(context);
    final colors = context.streamColorScheme;
    final spacing = context.streamSpacing;
    final radius = context.streamRadius.xxl;
    final bubbleColor = theme.userMessageBackgroundColor ?? colors.brand.shade100;
    final textStyle = context.streamTextTheme.bodyDefault
        .copyWith(color: colors.brand.shade900)
        .merge(theme.userMessageTextStyle);

    return Padding(
      padding: EdgeInsetsDirectional.only(start: spacing.xxxl),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            if (images.isNotEmpty)
              Padding(
                // An image alone stands further from what follows than a stack, which has its
                // label between them.
                padding: EdgeInsets.only(
                  bottom: images.length == 1 && (files.isNotEmpty || hasText) ? spacing.md : 0,
                ),
                child: MessageMediaView(
                  images: images,
                  isPending: isPending,
                  onImageTap: onAttachmentTap,
                ),
              ),
            if (files.isNotEmpty)
              MessageAttachmentsView(attachments: files, onAttachmentTap: onAttachmentTap),
            if (hasText)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadiusDirectional.only(
                    topStart: radius,
                    topEnd: radius,
                    bottomStart: radius,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
                  child: TokenTextSelection(child: SelectableText(text, style: textStyle)),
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
  const MessageAttachmentsView({super.key, required this.attachments, this.onAttachmentTap});

  /// Attachments to render.
  final List<MessageAttachment> attachments;

  /// Optional tap callback for attachments.
  final ValueChanged<MessageAttachment>? onAttachmentTap;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();

    final style = _AttachmentsStyle(context);
    final spacing = context.streamSpacing.xs;

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final attachment in attachments) _buildAttachment(context, attachment, style),
      ],
    );
  }

  Widget _buildAttachment(
    BuildContext context,
    MessageAttachment attachment,
    _AttachmentsStyle style,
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
          errorBuilder: (_, _, _) => _brokenImage(style),
        );
      } else if (attachment.url case final url?) {
        image = StreamNetworkImage(
          url.toString(),
          width: _photoSide,
          height: _photoSide,
          cacheWidth: decodeSize,
          cacheHeight: decodeSize,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _brokenImage(style),
        );
      } else {
        image = _brokenImage(style);
      }

      return GestureDetector(
        onTap: onAttachmentTap == null ? null : () => onAttachmentTap!(attachment),
        child: ClipRRect(borderRadius: style.radius, child: image),
      );
    }

    final lastSegment = attachment.url?.pathSegments.lastOrNull?.trim();
    final label = attachment.name?.trim().isNotEmpty ?? false
        ? attachment.name!.trim()
        : (lastSegment != null && lastSegment.isNotEmpty
              ? lastSegment
              : AITranslations.of(context).attachment);

    final icons = context.streamIcons;
    final icon = switch (attachment.kind) {
      MessageAttachmentKind.video => icons.video,
      MessageAttachmentKind.audio => icons.audio,
      _ => icons.file,
    };

    return Material(
      color: style.backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: style.radius,
        side: BorderSide(color: style.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAttachmentTap == null ? null : () => onAttachmentTap!(attachment),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.streamSpacing.sm,
            vertical: context.streamSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: context.streamSpacing.xs,
            children: [
              Icon(icon, size: 16, color: style.iconColor),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.nameStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _photoSide = 140.0;

  Widget _brokenImage(_AttachmentsStyle style) => _photoTile(style, Icons.broken_image_outlined);

  Widget _photoTile(_AttachmentsStyle style, IconData icon) => Container(
    width: _photoSide,
    height: _photoSide,
    color: style.placeholderColor,
    alignment: Alignment.center,
    child: Icon(icon, color: style.iconColor),
  );
}

class _AttachmentsStyle {
  factory _AttachmentsStyle(BuildContext context) {
    final theme = MessageAttachmentsTheme.of(context);
    final colors = context.streamColorScheme;
    return _AttachmentsStyle._(
      placeholderColor: theme.imagePlaceholderColor ?? colors.backgroundSurfaceSubtle,
      backgroundColor: theme.backgroundColor ?? colors.backgroundElevation1,
      borderColor: theme.borderColor ?? colors.borderDefault,
      iconColor: theme.iconColor ?? colors.textSecondary,
      nameStyle: context.streamTextTheme.captionEmphasis
          .copyWith(color: colors.textPrimary)
          .merge(theme.nameStyle),
      radius: BorderRadius.all(context.streamRadius.xl),
    );
  }

  const _AttachmentsStyle._({
    required this.placeholderColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.iconColor,
    required this.nameStyle,
    required this.radius,
  });

  final Color placeholderColor;
  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;
  final TextStyle nameStyle;
  final BorderRadius radius;
}
