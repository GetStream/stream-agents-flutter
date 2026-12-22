import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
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

  /// Whether the button opens the menu, while the agent replies too. Turning it off closes an
  /// open menu.
  final bool enabled;

  @override
  State<MessageComposerAttachButton> createState() => _MessageComposerAttachButtonState();
}

/// Anchors the attach menu of a [MessageComposerAttachButton] inside it to [link], such as the
/// field the button sits in, rather than to the button.
@internal
class ComposerAttachMenuAnchor extends InheritedWidget {
  const ComposerAttachMenuAnchor({
    super.key,
    required this.link,
    required this.targetKey,
    required super.child,
  });

  final LayerLink link;

  /// The key of the [CompositedTransformTarget] of [link], which the menu measures to open on the
  /// side with room.
  final GlobalKey targetKey;

  static ComposerAttachMenuAnchor? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComposerAttachMenuAnchor>();

  @override
  bool updateShouldNotify(ComposerAttachMenuAnchor oldWidget) =>
      link != oldWidget.link || targetKey != oldWidget.targetKey;
}

/// Where the attach menu opens: above its anchor, or below it when there is more room there, and
/// at most as tall as that room.
typedef _MenuPlacement = ({bool opensDown, double maxHeight});

class _MessageComposerAttachButtonState extends State<MessageComposerAttachButton>
    with SingleTickerProviderStateMixin {
  final _menuController = OverlayPortalController();
  late final AnimationController _menuAnimation;
  late final CurvedAnimation _menuCurve;
  final _ownLink = LayerLink();
  final _ownTargetKey = GlobalKey();
  _MenuPlacement? _placement;
  Widget? _shownMenu;
  bool _isOpen = false;
  bool _hasCamera = false;

  MessageComposerController get _composer => widget.controller;

  @override
  void initState() {
    super.initState();
    _menuAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 160),
      // With animations disabled the menu still fades, rather than vanishing in a frame.
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_hideClosedMenu);
    _menuCurve = CurvedAnimation(
      parent: _menuAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    );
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
    if (!widget.enabled) _close();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleEscape);
    _composer.removeListener(_syncComposer);
    _menuCurve.dispose();
    _menuAnimation.dispose();
    super.dispose();
  }

  // The field keeps the focus while the menu is open, so Escape is heard here rather than through
  // the focused widget's shortcuts.
  bool _handleEscape(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return false;
    _close();
    return true;
  }

  Future<void> _checkCamera() async {
    final hasCamera = await ComposerMediaPicker.instance.hasCamera();
    if (mounted) setState(() => _hasCamera = hasCamera);
  }

  void _syncComposer() {
    // The menu shows whether a chat option is chosen and whether there is room for photos.
    if (mounted) setState(() {});
  }

  void _toggle() => _isOpen ? _close() : _open();

  void _open() {
    if (!_menuController.isShowing) _menuController.show();
    _menuAnimation.forward();
    HardwareKeyboard.instance.addHandler(_handleEscape);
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
    _menuAnimation.reverse();
    HardwareKeyboard.instance.removeHandler(_handleEscape);
    setState(() => _isOpen = false);
  }

  void _hideClosedMenu(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _menuController.isShowing) {
      _menuController.hide();
    }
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

  Widget _buildMenu(BuildContext context, _MenuPlacement placement) {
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
    return ComposerAttachMenu(
      animation: _menuCurve,
      sections: [media, options],
      opensDown: placement.opensDown,
      maxHeight: placement.maxHeight,
    );
  }

  /// Measures [targetKey]'s widget against the room the overlay leaves, out of the keyboard and
  /// the system's insets.
  _MenuPlacement _measure(BuildContext context, GlobalKey targetKey, double gap) {
    final target = targetKey.currentContext?.findRenderObject();
    final overlay = Overlay.of(context).context.findRenderObject();
    if (target is! RenderBox || overlay is! RenderBox || !target.hasSize || !overlay.hasSize) {
      return (opensDown: false, maxHeight: double.infinity);
    }
    final room = MediaQuery.paddingOf(
      context,
    ).deflateRect(MediaQuery.viewInsetsOf(context).deflateRect(Offset.zero & overlay.size));
    final top = target.localToGlobal(Offset.zero, ancestor: overlay).dy;
    final above = top - gap - room.top;
    final below = room.bottom - (top + target.size.height) - gap;
    // A field taller than the room leaves none either side, and the menu then opens above.
    return below > 0 && below > above
        ? (opensDown: true, maxHeight: below)
        : (opensDown: false, maxHeight: math.max(0, above));
  }

  Widget _buildOverlay(BuildContext context, LayerLink link, GlobalKey targetKey) {
    final direction = Directionality.of(context);
    final gap = context.streamSpacing.xs;
    final placement = _placement = _measure(context, targetKey, gap);
    // The field moves as it grows, folds or makes room for photos, so the room is measured again
    // once the frame is laid out.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !context.mounted || !_isOpen) return;
      if (_measure(context, targetKey, gap) != _placement) setState(() {});
    });
    final opensDown = placement.opensDown;
    // While it shrinks away, the menu and its barrier take no taps, so the page under it does, and
    // a screen reader no longer reaches its items.
    return ExcludeSemantics(
      excluding: !_isOpen,
      child: IgnorePointer(
        ignoring: !_isOpen,
        child: Stack(
          children: [
            // Catches taps outside the menu, the button's too, which close it. Unlike a modal
            // barrier it leaves the button in the semantics tree, where it reads Dismiss. Inside the
            // field's tap region, so closing the menu leaves the focus on the field's text.
            Positioned.fill(
              child: TextFieldTapRegion(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _close,
                ),
              ),
            ),
            CompositedTransformFollower(
              link: link,
              targetAnchor:
                  (opensDown ? AlignmentDirectional.bottomStart : AlignmentDirectional.topStart)
                      .resolve(direction),
              followerAnchor:
                  (opensDown ? AlignmentDirectional.topStart : AlignmentDirectional.bottomStart)
                      .resolve(direction),
              offset: Offset(0, opensDown ? gap : -gap),
              // Picking an item keeps focus on the field the menu belongs to. While it shrinks away
              // it shows what it showed open, so a chat option picked doesn't flip its check.
              child: TextFieldTapRegion(
                child: _isOpen || _shownMenu == null
                    ? _shownMenu = _buildMenu(context, placement)
                    : _shownMenu!,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final anchor = ComposerAttachMenuAnchor.maybeOf(context);
    final link = anchor?.link ?? _ownLink;
    final targetKey = anchor?.targetKey ?? _ownTargetKey;
    final iconColor = ComposerTheme.of(context).iconColor ?? context.streamColorScheme.textPrimary;

    final translations = AITranslations.of(context);
    Widget button = Semantics(
      button: true,
      enabled: widget.enabled,
      child: Tooltip(
        message: _isOpen ? translations.dismiss : translations.addAttachment,
        child: InkResponse(
          onTap: widget.enabled ? _toggle : null,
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
    if (anchor == null) {
      button = CompositedTransformTarget(key: _ownTargetKey, link: _ownLink, child: button);
    }

    return PopScope(
      canPop: !_isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: OverlayPortal(
        controller: _menuController,
        overlayChildBuilder: (context) => _buildOverlay(context, link, targetKey),
        child: button,
      ),
    );
  }
}
