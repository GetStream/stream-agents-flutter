import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'ai_translations.dart';
import 'composer_attach_menu.dart';
import 'composer_attachments.dart';
import 'composer_controls.dart';
import 'composer_media_picker.dart';
import 'composer_theme.dart';
import 'contrast.dart';
import 'token_text_selection.dart';

/// Picks the photos for [MessageComposer]'s Photos item in place of the system photo picker.
///
/// Return the attachments picked, or an empty list / `null` if cancelled.
typedef AIAttachmentPicker = Future<List<ComposerAttachment>?> Function(BuildContext context);

/// Callback invoked when the user submits a message from a standalone [MessageComposer].
typedef AIComposerSendCallback =
    void Function(String text, List<ComposerAttachment> attachments, ChatOption? option);

/// Self-contained Material 3 chat composer bound directly to an [AgentSessionController] (or a
/// standalone [MessageComposerController]).
///
/// Supports multiline pill input, Send/Stop morphing, queued [ComposerAttachment] previews with
/// removal chips, selectable [ChatOption] chips (such as `"Think harder"`), a pluggable
/// [onDictate] speech hook, and optional [leading], [trailing], and [inputWrapper] slots.
///
/// Its `+` button opens the attach menu above it, its first items nearest the button: Camera,
/// where the device has one, then Photos, which opens the system photo picker, then the
/// [MessageComposerController.chatOptions]. Tapping the button again or anywhere outside the menu,
/// or going back, closes it. Set [enableAttachments] to `false` to show no `+` button.
///
/// It draws no voice button of its own: an app that offers voice puts its own button in
/// [trailing].
class MessageComposer extends StatefulWidget {
  /// Creates a [MessageComposer] bound directly to an [AgentSessionController].
  const MessageComposer({
    super.key,
    required AgentSessionController this.session,
    this.enableAttachments = true,
    this.onPickAttachments,
    this.onDictate,
    this.isDictating = false,
    this.leading,
    this.trailing,
    this.inputWrapper,
    this.hintText,
    this.focusNode,
    this.minLines = 1,
    this.maxLines = 8,
    this.textInputAction = TextInputAction.newline,
    this.allowSendWhileGenerating = false,
    this.enabled,
    this.safeArea = true,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 12),
    this.fillColor,
    this.borderColor,
  }) : controller = null,
       onSend = null,
       onStop = null;

  /// Creates a standalone [MessageComposer] driven by a [MessageComposerController] and callbacks.
  const MessageComposer.standalone({
    super.key,
    required MessageComposerController this.controller,
    this.onSend,
    this.onStop,
    this.enableAttachments = true,
    this.onPickAttachments,
    this.onDictate,
    this.isDictating = false,
    this.leading,
    this.trailing,
    this.inputWrapper,
    this.hintText,
    this.focusNode,
    this.minLines = 1,
    this.maxLines = 8,
    this.textInputAction = TextInputAction.newline,
    this.allowSendWhileGenerating = false,
    this.enabled = true,
    this.safeArea = true,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 12),
    this.fillColor,
    this.borderColor,
  }) : session = null;

  /// Session controller whose [AgentSessionController.composer], [AgentSessionController.send], and
  /// [AgentSessionController.stop] power this composer.
  final AgentSessionController? session;

  /// Standalone composer controller when constructed via [MessageComposer.standalone].
  final MessageComposerController? controller;

  /// Send callback when constructed via [MessageComposer.standalone].
  final AIComposerSendCallback? onSend;

  /// Stop callback when constructed via [MessageComposer.standalone].
  final VoidCallback? onStop;

  /// Whether the composer shows its `+` button and the attach menu it opens. Defaults to `true`.
  ///
  /// The chat options are chosen from that menu, so `false` hides them too.
  final bool enableAttachments;

  /// Picks the photos for the attach menu's Photos item in place of the system photo picker, such
  /// as a picker of the app's own.
  final AIAttachmentPicker? onPickAttachments;

  /// Optional pluggable speech-to-text dictation callback. Renders a microphone button when
  /// non-null.
  final VoidCallback? onDictate;

  /// Whether [onDictate] is actively recording dictation (highlights the mic button).
  final bool isDictating;

  /// Optional custom widget placed before the input pill.
  final Widget? leading;

  /// Optional custom widget placed after the input pill, such as an app's button into voice.
  final Widget? trailing;

  /// Optional wrapper around the input pill (for example a frosted glass `BackdropFilter`).
  final Widget Function(BuildContext context, Widget child)? inputWrapper;

  /// Placeholder text shown when the field is empty. Defaults to
  /// [AITranslations.composerPlaceholder].
  final String? hintText;

  /// Optional focus node for the text field.
  final FocusNode? focusNode;

  /// Minimum visible lines. Defaults to `1`.
  final int minLines;

  /// Maximum visible lines. Defaults to `8`.
  final int maxLines;

  /// Keyboard action type. Defaults to [TextInputAction.newline].
  final TextInputAction textInputAction;

  /// Whether sending is permitted while the agent is generating a reply.
  final bool allowSendWhileGenerating;

  /// Optional explicit enabled override. Defaults to `session.canSend` or `true`.
  final bool? enabled;

  /// Whether to wrap the composer in a bottom [SafeArea]. Defaults to `true`.
  final bool safeArea;

  /// Outer padding around the composer bar.
  final EdgeInsetsGeometry padding;

  /// Optional fill color override for the input pill.
  final Color? fillColor;

  /// Optional border color override for the input pill.
  final Color? borderColor;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  MessageComposerController get _composer => widget.session?.composer ?? widget.controller!;

  bool get _isEnabled => widget.enabled ?? widget.session?.canSend ?? true;

  late final ValueNotifier<bool> _enabledNotifier;
  late final ValueNotifier<bool> _hasContentNotifier;
  late final ValueNotifier<bool> _isGeneratingNotifier;
  late final ValueNotifier<List<ComposerAttachment>> _attachmentsNotifier;
  late final ValueNotifier<ChatOption?> _selectedOptionNotifier;
  late final Listenable _actionListenable;
  late final Listenable _controlsEnabledListenable;

  final _menuController = OverlayPortalController();
  final _menuLink = LayerLink();
  final _menuOpenNotifier = ValueNotifier<bool>(false);
  bool _hasCamera = false;

  @override
  void initState() {
    super.initState();
    if (widget.enableAttachments) unawaited(_checkCamera());
    final composer = _composer;
    _enabledNotifier = ValueNotifier<bool>(_isEnabled);
    _hasContentNotifier = ValueNotifier<bool>(composer.hasContent);
    _isGeneratingNotifier = ValueNotifier<bool>(composer.isGenerating);
    _attachmentsNotifier = ValueNotifier<List<ComposerAttachment>>(composer.attachments);
    _selectedOptionNotifier = ValueNotifier<ChatOption?>(composer.selectedChatOption);
    _actionListenable = Listenable.merge([
      _hasContentNotifier,
      _isGeneratingNotifier,
      _enabledNotifier,
    ]);
    _controlsEnabledListenable = Listenable.merge([_isGeneratingNotifier, _enabledNotifier]);
    composer.addListener(_syncComposerState);
    widget.session?.addListener(_syncSessionState);
  }

  @override
  void didUpdateWidget(MessageComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldComposer = oldWidget.session?.composer ?? oldWidget.controller!;
    final newComposer = _composer;
    if (!identical(oldComposer, newComposer)) {
      oldComposer.removeListener(_syncComposerState);
      newComposer.addListener(_syncComposerState);
    }
    if (!identical(oldWidget.session, widget.session)) {
      oldWidget.session?.removeListener(_syncSessionState);
      widget.session?.addListener(_syncSessionState);
    }
    if (widget.enableAttachments && !oldWidget.enableAttachments) unawaited(_checkCamera());
    if (!widget.enableAttachments) _closeMenu();
    _syncComposerState();
    _syncSessionState();
  }

  Future<void> _checkCamera() async {
    final hasCamera = await ComposerMediaPicker.instance.hasCamera();
    if (mounted) setState(() => _hasCamera = hasCamera);
  }

  @override
  void dispose() {
    _composer.removeListener(_syncComposerState);
    widget.session?.removeListener(_syncSessionState);
    _enabledNotifier.dispose();
    _hasContentNotifier.dispose();
    _isGeneratingNotifier.dispose();
    _attachmentsNotifier.dispose();
    _selectedOptionNotifier.dispose();
    _menuOpenNotifier.dispose();
    super.dispose();
  }

  void _syncComposerState() {
    final composer = _composer;
    _hasContentNotifier.value = composer.hasContent;
    _isGeneratingNotifier.value = composer.isGenerating;
    _attachmentsNotifier.value = composer.attachments;
    _selectedOptionNotifier.value = composer.selectedChatOption;
    if (composer.isGenerating) _closeMenu();
  }

  void _syncSessionState() {
    _enabledNotifier.value = _isEnabled;
    if (!_isEnabled) _closeMenu();
  }

  void _handleSend() {
    final composer = _composer;
    if (!composer.hasContent) return;
    final text = composer.text;
    final attachments = composer.attachments;
    final option = composer.selectedChatOption;
    composer.clear();

    if (widget.session case final session?) {
      unawaited(session.send(text, attachments: attachments, chatOption: option));
    } else {
      widget.onSend?.call(text, attachments, option);
    }
  }

  void _handleStop() {
    if (widget.session case final session?) {
      unawaited(session.stop());
    } else {
      widget.onStop?.call();
    }
  }

  void _toggleMenu() => _menuOpenNotifier.value ? _closeMenu() : _openMenu();

  void _openMenu() {
    _menuController.show();
    _menuOpenNotifier.value = true;
  }

  void _closeMenu() {
    if (!_menuOpenNotifier.value) return;
    // An overlay can't be hidden while the tree is building, as it is when a parent disables the
    // composer.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _closeMenu();
      });
      return;
    }
    // A `+` button taken out of the tree has already hidden it.
    if (_menuController.isShowing) _menuController.hide();
    _menuOpenNotifier.value = false;
  }

  Future<void> _takePhoto() async {
    _closeMenu();
    final photo = await ComposerMediaPicker.instance.takePhoto();
    if (!mounted || photo == null) return;
    _composer.addAttachments([photo]);
  }

  Future<void> _pickPhotos() async {
    _closeMenu();
    final composer = _composer;
    final picked = switch (widget.onPickAttachments) {
      final picker? => await picker(context),
      null => await ComposerMediaPicker.instance.pickPhotos(
        limit: composer.maxAttachments - composer.attachments.length,
      ),
    };
    if (!mounted || picked == null || picked.isEmpty) return;
    _composer.addAttachments(picked);
  }

  // Listed top to bottom, so its first items, Camera then Photos, are nearest the button below it.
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
            _closeMenu();
            composer.toggleChatOption(option);
          },
        ),
    ];
    return ComposerAttachMenu(sections: [options.reversed.toList(), media.reversed.toList()]);
  }

  Widget _buildMenuOverlay(BuildContext context) {
    final direction = Directionality.of(context);
    return Stack(
      children: [
        // Catches taps outside the menu, the `+` button's too, which close it.
        ModalBarrier(onDismiss: _closeMenu, semanticsLabel: AITranslations.of(context).dismiss),
        CompositedTransformFollower(
          link: _menuLink,
          targetAnchor: AlignmentDirectional.topStart.resolve(direction),
          followerAnchor: AlignmentDirectional.bottomStart.resolve(direction),
          offset: Offset(0, -context.streamSpacing.xs),
          child: _buildMenu(context),
        ),
      ],
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    final hardware = HardwareKeyboard.instance;
    if (hardware.isMetaPressed || hardware.isControlPressed) {
      if (_isEnabled && (!_composer.isGenerating || widget.allowSendWhileGenerating)) {
        _handleSend();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final composer = _composer;
    final showAddButton = widget.leading == null && widget.enableAttachments;

    final composerTheme = ComposerTheme.of(context);
    final defaults = _ComposerDefaults(context);
    final effectiveFill =
        widget.fillColor ?? composerTheme.backgroundColor ?? defaults.backgroundColor;
    final effectiveBorder = widget.borderColor ?? composerTheme.borderColor ?? defaults.borderColor;
    final iconColor = composerTheme.iconColor ?? defaults.iconColor;
    final textStyle = defaults.textStyle.merge(composerTheme.textStyle);
    final placeholderStyle = defaults.placeholderStyle.merge(composerTheme.placeholderStyle);
    final attachmentButtonColor =
        composerTheme.attachmentButtonBackgroundColor ?? defaults.attachmentButtonBackgroundColor;
    final sendColor = composerTheme.sendButtonBackgroundColor ?? defaults.sendButtonBackgroundColor;
    final actionFg =
        composerTheme.sendButtonIconColor ??
        switch (composerTheme.sendButtonBackgroundColor) {
          final background? => contrastingForeground(background),
          null => defaults.sendButtonIconColor,
        };

    // What it holds is clipped to its shape, so photos scrolled to an edge go under its corners
    // and its edge rather than over them.
    final pillRadius = BorderRadius.all(context.streamRadius.xxxl);
    Widget inputPill = DecoratedBox(
      decoration: BoxDecoration(
        color: effectiveFill,
        borderRadius: pillRadius,
        boxShadow: context.streamBoxShadow.elevation3,
      ),
      child: ClipRRect(
        borderRadius: pillRadius,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: pillRadius,
            border: Border.all(color: effectiveBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder<List<ComposerAttachment>>(
                valueListenable: _attachmentsNotifier,
                builder: (context, attachments, _) => attachments.isEmpty
                    ? const SizedBox.shrink()
                    : ComposerAttachmentStrip(composer: composer, attachments: attachments),
              ),
              ValueListenableBuilder<ChatOption?>(
                valueListenable: _selectedOptionNotifier,
                builder: (context, option, _) => option == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SelectedOptionChip(
                            option: option,
                            backgroundColor:
                                composerTheme.chatOptionBackgroundColor ??
                                defaults.chatOptionBackgroundColor,
                            textStyle: defaults.chatOptionTextStyle.merge(
                              composerTheme.chatOptionTextStyle,
                            ),
                            onClear: () => composer.selectChatOption(null),
                          ),
                        ),
                      ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _enabledNotifier,
                      builder: (context, isEnabled, _) => Focus(
                        onKeyEvent: _handleKeyEvent,
                        child: TokenTextSelection(
                          child: TextField(
                            controller: composer.textEditingController,
                            focusNode: widget.focusNode,
                            enabled: isEnabled,
                            minLines: widget.minLines,
                            maxLines: widget.maxLines,
                            textInputAction: widget.textInputAction,
                            textCapitalization: TextCapitalization.sentences,
                            style: textStyle,
                            decoration: InputDecoration(
                              hintText:
                                  widget.hintText ?? AITranslations.of(context).composerPlaceholder,
                              hintStyle: placeholderStyle,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                            ),
                            onSubmitted: widget.textInputAction == TextInputAction.send
                                ? (_) {
                                    final canSendNow =
                                        composer.hasContent &&
                                        (!composer.isGenerating || widget.allowSendWhileGenerating);
                                    if (canSendNow) _handleSend();
                                  }
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.onDictate case final dictate?)
                    ListenableBuilder(
                      listenable: _controlsEnabledListenable,
                      builder: (context, _) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: IconButton(
                          tooltip: widget.isDictating
                              ? AITranslations.of(context).stopDictation
                              : AITranslations.of(context).startDictation,
                          onPressed: _enabledNotifier.value && !_isGeneratingNotifier.value
                              ? dictate
                              : null,
                          icon: Icon(
                            widget.isDictating ? Icons.mic_rounded : Icons.mic_none_rounded,
                            color: widget.isDictating ? colors.accentError : iconColor,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ListenableBuilder(
                    listenable: _actionListenable,
                    builder: (context, _) {
                      final isGenerating = _isGeneratingNotifier.value;
                      final canSendNow =
                          _hasContentNotifier.value &&
                          (!isGenerating || widget.allowSendWhileGenerating);
                      return ComposerActionButton(
                        isGenerating: isGenerating && !widget.allowSendWhileGenerating,
                        canSend: canSendNow && _enabledNotifier.value,
                        color: sendColor,
                        foregroundColor: actionFg,
                        onSend: _handleSend,
                        onStop: _handleStop,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.inputWrapper case final wrap?) {
      inputPill = wrap(context, inputPill);
    }

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 8,
      children: [
        if (widget.leading case final customLeading?)
          customLeading
        else if (showAddButton)
          OverlayPortal(
            controller: _menuController,
            overlayChildBuilder: _buildMenuOverlay,
            child: CompositedTransformTarget(
              link: _menuLink,
              child: ListenableBuilder(
                listenable: _controlsEnabledListenable,
                builder: (context, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const CircleBorder(),
                      shadows: context.streamBoxShadow.elevation1,
                    ),
                    child: Material(
                      color: attachmentButtonColor,
                      shape: CircleBorder(side: BorderSide(color: effectiveBorder)),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        tooltip: AITranslations.of(context).addAttachment,
                        onPressed: _enabledNotifier.value && !_isGeneratingNotifier.value
                            ? _toggleMenu
                            : null,
                        icon: Icon(context.streamIcons.plus, size: 20, color: iconColor),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Expanded(child: inputPill),
        ?widget.trailing,
      ],
    );

    Widget content = Padding(
      padding: widget.padding,
      child: ValueListenableBuilder<bool>(
        valueListenable: _enabledNotifier,
        child: row,
        builder: (context, isEnabled, child) => IgnorePointer(
          ignoring: !isEnabled,
          child: Opacity(opacity: isEnabled ? 1 : 0.5, child: child),
        ),
      ),
    );
    if (widget.safeArea) {
      content = SafeArea(top: false, child: content);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _menuOpenNotifier,
      child: content,
      builder: (context, isMenuOpen, child) => PopScope(
        canPop: !isMenuOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeMenu();
        },
        child: child!,
      ),
    );
  }
}

class _ComposerDefaults extends ComposerThemeData {
  _ComposerDefaults(BuildContext context)
    : _colors = context.streamColorScheme,
      _textTheme = context.streamTextTheme;

  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;

  @override
  Color get backgroundColor => _colors.backgroundElevation1;

  @override
  Color get borderColor => _colors.borderDefault;

  @override
  TextStyle get textStyle => _textTheme.bodyDefault.copyWith(color: _colors.textPrimary);

  @override
  TextStyle get placeholderStyle => _textTheme.bodyDefault.copyWith(color: _colors.textTertiary);

  @override
  Color get iconColor => _colors.textPrimary;

  @override
  Color get attachmentButtonBackgroundColor => _colors.backgroundElevation1;

  @override
  Color get sendButtonBackgroundColor => _colors.accentPrimary;

  @override
  Color get sendButtonIconColor => _colors.textOnAccent;

  @override
  Color get chatOptionBackgroundColor => _colors.backgroundInverse;

  @override
  TextStyle get chatOptionTextStyle =>
      _textTheme.metadataEmphasis.copyWith(color: _colors.textOnInverse);
}
