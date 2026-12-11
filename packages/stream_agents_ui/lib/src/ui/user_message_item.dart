// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamNetworkImage, StreamThemeExtension;

import 'ai_translations.dart';
import 'conversation_theme.dart';
import 'message_attachments_theme.dart';
import 'token_text_selection.dart';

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
        // A photo that is still being read for sending has neither yet.
        image = _photoTile(style, Icons.image_outlined);
        image = isPending ? _photoTile(colors, Icons.image_outlined) : _brokenImage(colors);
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
