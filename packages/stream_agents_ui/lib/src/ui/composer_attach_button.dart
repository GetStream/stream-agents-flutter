import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_translations.dart';
import 'composer_attach_menu.dart';
import 'composer_media_picker.dart';
import 'composer_theme.dart';
import 'message_composer_props.dart';

/// Picks the photos for [MessageComposerAttachButton]'s Photos item in place of the system photo
/// picker, up to [limit], the room left in the composer.
///
/// Return the attachments picked, or an empty list / `null` if cancelled. Those past [limit] are
/// not added.
typedef AIAttachmentPicker =
    Future<List<ComposerAttachment>?> Function(BuildContext context, int limit);

/// The `+` button that opens the composer's attach menu: from the top, Camera, where the device
/// has one, then Photos, which opens the system photo picker, then the
/// [MessageComposerController.chatOptions].
///
/// [MessageComposer] shows one at the start of its field. To put it outside the field, set
/// [MessageComposer.enableAttachments] to `false` so the field shows none, and place one beside
/// the composer:
///
/// ```dart
/// Row(
///   crossAxisAlignment: CrossAxisAlignment.end,
///   children: [
///     MessageComposerAttachButton(controller: session.composer, enabled: session.canSend),
///     Expanded(child: MessageComposer(session: session, enableAttachments: false)),
///   ],
/// )
/// ```
///
/// The menu opens above the button, or above the field when the button is inside it. Tapping
/// the button again or anywhere outside the menu, or going back, closes it.
class MessageComposerAttachButton extends StatefulWidget {
  /// Creates a [MessageComposerAttachButton] that adds photos to [controller].
  const MessageComposerAttachButton({
    super.key,
    required this.controller,
    this.onPickAttachments,
    this.enabled = true,
  });

  /// Creates a [MessageComposerAttachButton] for the composer [props] describe, as
  /// [MessageComposer] does for its field.
  MessageComposerAttachButton.fromProps(MessageComposerComponentProps props, {Key? key})
    : this(
        key: key,
        controller: props.controller,
        onPickAttachments: props.onPickAttachments,
        enabled: props.enabled,
      );

  /// The composer the photos and the chosen chat option go to.
  final MessageComposerController controller;

  /// Picks the photos for the Photos item in place of the system photo picker, such as a picker
  /// of the app's own.
  final AIAttachmentPicker? onPickAttachments;

  /// Whether the button opens the menu. It never does while the agent replies.
  final bool enabled;

  @override
  State<MessageComposerAttachButton> createState() => _MessageComposerAttachButtonState();
}

/// Anchors the attach menu of a [MessageComposerAttachButton] inside it to [link], such as the
/// field the button sits in, rather than to the button.
@internal
class ComposerAttachMenuAnchor extends InheritedWidget {
  const ComposerAttachMenuAnchor({super.key, required this.link, required super.child});

  final LayerLink link;

  static LayerLink? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComposerAttachMenuAnchor>()?.link;

  @override
  bool updateShouldNotify(ComposerAttachMenuAnchor oldWidget) => link != oldWidget.link;
}

class _MessageComposerAttachButtonState extends State<MessageComposerAttachButton> {
  final _menuController = OverlayPortalController();
  final _ownLink = LayerLink();
  bool _isOpen = false;
  bool _hasCamera = false;

  MessageComposerController get _composer => widget.controller;

  bool get _canOpen => widget.enabled && !_composer.isGenerating;

  @override
  void initState() {
    super.initState();
    unawaited(_checkCamera());
    _composer.addListener(_syncComposer);
  }

  @override
  void didUpdateWidget(MessageComposerAttachButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_syncComposer);
      widget.controller.addListener(_syncComposer);
    }
    if (!_canOpen) _close();
  }

  @override
  void dispose() {
    _composer.removeListener(_syncComposer);
    super.dispose();
  }

  Future<void> _checkCamera() async {
    final hasCamera = await ComposerMediaPicker.instance.hasCamera();
    if (mounted) setState(() => _hasCamera = hasCamera);
  }

  void _syncComposer() {
    if (!_canOpen) _close();
    // The menu shows whether a chat option is chosen and whether there is room for photos.
    if (mounted) setState(() {});
  }

  void _toggle() => _isOpen ? _close() : _open();

  void _open() {
    _menuController.show();
    setState(() => _isOpen = true);
  }

  void _close() {
    if (!_isOpen) return;
    // An overlay can't be hidden while the tree is building, as it is when a parent disables the
    // composer.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
      return;
    }
    if (_menuController.isShowing) _menuController.hide();
    setState(() => _isOpen = false);
  }

  // The controller outlives this button, so a photo taken or picked while the button was replaced
  // still lands in it.
  Future<void> _takePhoto() async {
    _close();
    final composer = _composer;
    final photo = await ComposerMediaPicker.instance.takePhoto();
    if (photo != null) composer.addAttachments([photo]);
  }

  Future<void> _pickPhotos() async {
    _close();
    final composer = _composer;
    final limit = composer.maxAttachments - composer.attachments.length;
    final picked = switch (widget.onPickAttachments) {
      final picker? => await picker(context, limit),
      null => await ComposerMediaPicker.instance.pickPhotos(limit: limit),
    };
    if (picked != null) composer.addAttachments(picked);
  }

  Widget _buildMenu(BuildContext context) {
    final composer = _composer;
    final translations = AITranslations.of(context);
    final icons = context.streamIcons;
    final canAdd = composer.canAddMoreAttachments;
    final media = [
      if (_hasCamera)
        ComposerAttachMenuItem(
          icon: icons.camera,
          title: translations.camera,
          onTap: canAdd ? () => unawaited(_takePhoto()) : null,
        ),
      ComposerAttachMenuItem(
        icon: icons.image,
        title: translations.photos,
        onTap: canAdd ? () => unawaited(_pickPhotos()) : null,
      ),
    ];
    final options = [
      for (final option in composer.chatOptions)
        ComposerAttachMenuItem(
          icon: option.icon ?? icons.sparkle,
          title: option.text,
          description: option.description,
          selected: composer.selectedChatOption == option,
          onTap: () {
            _close();
            composer.toggleChatOption(option);
          },
        ),
    ];
    return ComposerAttachMenu(sections: [media, options]);
  }

  Widget _buildOverlay(BuildContext context, LayerLink link) {
    final direction = Directionality.of(context);
    return Stack(
      children: [
        // Catches taps outside the menu, the button's too, which close it. Unlike a modal barrier
        // it leaves the button in the semantics tree, where it reads Dismiss.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _close,
          ),
        ),
        CompositedTransformFollower(
          link: link,
          targetAnchor: AlignmentDirectional.topStart.resolve(direction),
          followerAnchor: AlignmentDirectional.bottomStart.resolve(direction),
          offset: Offset(0, -context.streamSpacing.xs),
          // Picking an item keeps focus on the field the menu belongs to.
          child: TextFieldTapRegion(child: _buildMenu(context)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final anchor = ComposerAttachMenuAnchor.maybeOf(context);
    final link = anchor ?? _ownLink;
    final iconColor = ComposerTheme.of(context).iconColor ?? context.streamColorScheme.textPrimary;

    final translations = AITranslations.of(context);
    Widget button = Semantics(
      button: true,
      enabled: _canOpen,
      child: Tooltip(
        message: _isOpen ? translations.dismiss : translations.addAttachment,
        child: InkResponse(
          onTap: _canOpen ? _toggle : null,
          radius: 16,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: _isOpen ? context.streamColorScheme.backgroundSelected : null,
                  shape: const CircleBorder(),
                ),
                child: SizedBox.square(
                  dimension: 32,
                  child: Icon(
                    _isOpen ? context.streamIcons.xmark : context.streamIcons.plus,
                    size: 20,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (anchor == null) button = CompositedTransformTarget(link: _ownLink, child: button);

    return PopScope(
      canPop: !_isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: OverlayPortal(
        controller: _menuController,
        overlayChildBuilder: (context) => _buildOverlay(context, link),
        child: button,
      ),
    );
  }
}
