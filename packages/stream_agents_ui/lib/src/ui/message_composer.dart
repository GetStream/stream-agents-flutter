import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamButton, StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'ai_translations.dart';
import 'composer_attach_button.dart';
import 'composer_attachments.dart';
import 'composer_controls.dart';
import 'composer_dictation_button.dart';
import 'composer_dictation_waveform.dart';
import 'composer_send_button.dart';
import 'composer_theme.dart';
import 'message_composer_props.dart';
import 'token_text_selection.dart';

/// Callback invoked when the user submits a message from a standalone [MessageComposer].
typedef AIComposerSendCallback =
    void Function(String text, List<ComposerAttachment> attachments, ChatOption? option);

/// Self-contained chat composer bound directly to an [AgentSessionController] (or a
/// standalone [MessageComposerController]).
///
/// Supports multiline pill input, Send/Stop morphing, queued [ComposerAttachment] previews with
/// removal chips, selectable [ChatOption] chips (such as `"Think harder"`), dictation with the
/// device's speech recognizer, and an optional [inputWrapper].
///
/// Its field holds a [MessageComposerAttachButton] at its start, and a
/// [MessageComposerDictationButton] and a [MessageComposerSendButton] at its end. Empty and unfocused, the field is one line with the buttons beside the text;
/// focused or holding something, the text spans the field and the buttons sit in a row below it.
/// With no button to put in that row, such as with the attach button moved out of the field and
/// nothing to send yet, the field stays a single row that grows with its text.
///
/// Four slots build a widget of the app's own from what the composer hands them, its
/// [MessageComposerComponentProps]:
///
/// * [leadingBuilder] and [trailingBuilder] build what sits before and after the field, such as an
///   app's button into voice, and are empty by default;
/// * [inputLeadingBuilder] and [inputTrailingBuilder] build what sits at the start and end of the
///   field, in place of the attach button and the send button.
///
/// The builders run again whenever the composer's controller changes, every keystroke included,
/// so they can read `props.controller` directly and should stay light. A builder that returns
/// `null` leaves its slot empty.
///
/// To move the attach button out of the field:
///
/// ```dart
/// MessageComposer(
///   session: session,
///   enableAttachments: false,
///   leadingBuilder: (context, props) => MessageComposerAttachButton.fromProps(props),
/// )
/// ```
class MessageComposer extends StatefulWidget {
  /// Creates a [MessageComposer] bound directly to an [AgentSessionController].
  const MessageComposer({
    super.key,
    required AgentSessionController this.session,
    this.enableAttachments = true,
    this.onPickAttachments,
    this.enableVoiceDictation = true,
    this.leadingBuilder,
    this.trailingBuilder,
    this.inputLeadingBuilder,
    this.inputTrailingBuilder,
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
    this.enableVoiceDictation = true,
    this.leadingBuilder,
    this.trailingBuilder,
    this.inputLeadingBuilder,
    this.inputTrailingBuilder,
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

  /// Whether the field shows its [MessageComposerAttachButton]. Defaults to `true`.
  ///
  /// An [inputLeadingBuilder] replaces the button whatever this says. The chat options are
  /// chosen from that button's menu, so with no button anywhere an app lists
  /// [MessageComposerController.chatOptions] itself and calls
  /// [MessageComposerController.toggleChatOption].
  final bool enableAttachments;

  /// Picks the photos for the attach menu's Photos item in place of the system photo picker, such
  /// as a picker of the app's own. The slots get it as [MessageComposerComponentProps.onPickAttachments].
  final AIAttachmentPicker? onPickAttachments;

  /// Whether the field shows a [MessageComposerDictationButton] before the send button.
  /// Defaults to `true`.
  ///
  /// While the composer dictates, its field shows a button that cancels the dictation in place of
  /// the `+` button, and a waveform of the microphone in place of the text, whichever button
  /// started it.
  final bool enableVoiceDictation;

  /// Builds what sits before the field, such as a [MessageComposerAttachButton] moved out of it.
  /// Empty by default.
  final MessageComposerSlotBuilder<MessageComposerLeadingProps>? leadingBuilder;

  /// Builds what sits after the field, such as an app's button into voice. Empty by default.
  final MessageComposerSlotBuilder<MessageComposerTrailingProps>? trailingBuilder;

  /// Builds what sits at the start of the field, in place of its [MessageComposerAttachButton].
  final MessageComposerSlotBuilder<MessageComposerInputLeadingProps>? inputLeadingBuilder;

  /// Builds what sits at the end of the field, in place of its [MessageComposerSendButton].
  ///
  /// ```dart
  /// inputTrailingBuilder: (context, props) {
  ///   if (props.controller.isGenerating) {
  ///     return IconButton(icon: const Icon(Icons.stop), onPressed: props.onStopPressed);
  ///   }
  ///   if (!props.canSend) return null;
  ///   return IconButton(icon: const Icon(Icons.send), onPressed: props.onSendPressed);
  /// },
  /// ```
  final MessageComposerSlotBuilder<MessageComposerInputTrailingProps>? inputTrailingBuilder;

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
  ///
  /// When it is, the composer shows no stop button: the send button shows whenever there is
  /// something to send, and nothing shows for an empty field. The send button is hidden too while
  /// the composer is disabled.
  final bool allowSendWhileGenerating;

  /// Optional explicit enabled override. Defaults to `session.canSend` or `true`.
  final bool? enabled;

  /// Whether to wrap the composer in a bottom [SafeArea]. Defaults to `true`.
  final bool safeArea;

  /// Outer padding around the composer bar.
  final EdgeInsetsGeometry padding;

  /// Fill of the input pill, over [ComposerThemeData.backgroundColor].
  final Color? fillColor;

  /// Edge of the input pill, over [ComposerThemeData.borderColor].
  final Color? borderColor;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  MessageComposerController get _composer => widget.session?.composer ?? widget.controller!;

  bool get _isEnabled => widget.enabled ?? widget.session?.canSend ?? true;

  late final ValueNotifier<bool> _enabledNotifier;
  late final ValueNotifier<bool> _expandedNotifier;
  late final ValueNotifier<List<ComposerAttachment>> _attachmentsNotifier;
  late final ValueNotifier<ChatOption?> _selectedOptionNotifier;
  late DictationController _dictation;

  FocusNode? _ownFocusNode;
  FocusNode get _focusNode => widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  final _pillLink = LayerLink();

  // The field and the buttons move between the one-line and the two-row layout, and keep their
  // state, such as the text field's focus and an open attach menu, as they do.
  final _fieldKey = GlobalKey();
  final _inputLeadingKey = GlobalKey();
  final _inputTrailingKey = GlobalKey();
  final _dictationKey = GlobalKey();

  bool get _isExpanded {
    final composer = _composer;
    return _focusNode.hasFocus ||
        composer.textEditingController.text.isNotEmpty ||
        composer.attachments.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    final composer = _composer;
    _enabledNotifier = ValueNotifier<bool>(_isEnabled);
    _expandedNotifier = ValueNotifier<bool>(_isExpanded);
    _attachmentsNotifier = ValueNotifier<List<ComposerAttachment>>(composer.attachments);
    _selectedOptionNotifier = ValueNotifier<ChatOption?>(composer.selectedChatOption);
    _dictation = DictationController(composer: composer);
    composer.addListener(_syncComposerState);
    widget.session?.addListener(_syncSessionState);
    _focusNode.addListener(_syncExpanded);
  }

  @override
  void didUpdateWidget(MessageComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldComposer = oldWidget.session?.composer ?? oldWidget.controller!;
    final newComposer = _composer;
    if (!identical(oldComposer, newComposer)) {
      oldComposer.removeListener(_syncComposerState);
      newComposer.addListener(_syncComposerState);
      // What is heard belongs in the draft it started in, not another conversation's.
      _dictation.dispose();
      _dictation = DictationController(composer: newComposer);
    }
    if (!identical(oldWidget.session, widget.session)) {
      oldWidget.session?.removeListener(_syncSessionState);
      widget.session?.addListener(_syncSessionState);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(_syncExpanded);
      _focusNode.addListener(_syncExpanded);
    }
    _syncComposerState();
    _syncSessionState();
  }

  @override
  void dispose() {
    _dictation.dispose();
    _composer.removeListener(_syncComposerState);
    widget.session?.removeListener(_syncSessionState);
    _focusNode.removeListener(_syncExpanded);
    _ownFocusNode?.dispose();
    _enabledNotifier.dispose();
    _expandedNotifier.dispose();
    _attachmentsNotifier.dispose();
    _selectedOptionNotifier.dispose();
    super.dispose();
  }

  void _syncComposerState() {
    final composer = _composer;
    _attachmentsNotifier.value = composer.attachments;
    _selectedOptionNotifier.value = composer.selectedChatOption;
    _syncExpanded();
  }

  void _syncSessionState() {
    _enabledNotifier.value = _isEnabled;
  }

  void _syncExpanded() {
    _expandedNotifier.value = _isExpanded;
  }

  void _handleSend() {
    final composer = _composer;
    // Ended first, so nothing it still hears comes back into the emptied composer. With nothing
    // heard, sending only ends it.
    if (_dictation.isDictating) unawaited(_dictation.endForSend());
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
    final composer = _composer;

    final composerTheme = ComposerTheme.of(context);
    final defaults = _ComposerDefaults(context);
    final effectiveFill =
        widget.fillColor ?? composerTheme.backgroundColor ?? defaults.backgroundColor;
    final effectiveBorder = widget.borderColor ?? composerTheme.borderColor ?? defaults.borderColor;
    final textStyle = defaults.textStyle.merge(composerTheme.textStyle);
    final placeholderStyle = defaults.placeholderStyle.merge(composerTheme.placeholderStyle);
    MessageComposerComponentProps props() => MessageComposerComponentProps(
      controller: composer,
      onSendPressed: _handleSend,
      onStopPressed: _handleStop,
      onPickAttachments: widget.onPickAttachments,
      focusNode: _focusNode,
      dictation: _dictation,
      isEnabled: _enabledNotifier.value,
      allowSendWhileGenerating: widget.allowSendWhileGenerating,
    );

    Widget? inputLeading() {
      final slotProps = MessageComposerInputLeadingProps.from(props());
      final child = switch (widget.inputLeadingBuilder) {
        final build? => build(context, slotProps),
        null when widget.enableAttachments => MessageComposerAttachButton.fromProps(slotProps),
        null => null,
      };
      return child == null ? null : KeyedSubtree(key: _inputLeadingKey, child: child);
    }

    // Null when the slot shows nothing, as the send button does with nothing to send.
    Widget? inputTrailing() {
      final slotProps = MessageComposerInputTrailingProps.from(props());
      final child = switch (widget.inputTrailingBuilder) {
        final build? => build(context, slotProps),
        null
            when slotProps.canSend ||
                (composer.isGenerating && !slotProps.allowSendWhileGenerating) =>
          MessageComposerSendButton(props: slotProps),
        null => null,
      };
      return child == null ? null : KeyedSubtree(key: _inputTrailingKey, child: child);
    }

    Widget? dictationButton() => widget.enableVoiceDictation
        ? KeyedSubtree(
            key: _dictationKey,
            child: MessageComposerDictationButton.fromProps(
              MessageComposerInputTrailingProps.from(props()),
            ),
          )
        : null;

    Widget field(EdgeInsetsGeometry contentPadding) => KeyedSubtree(
      key: _fieldKey,
      child: ValueListenableBuilder<bool>(
        valueListenable: _enabledNotifier,
        builder: (context, isEnabled, _) => Focus(
          onKeyEvent: _handleKeyEvent,
          child: TokenTextSelection(
            child: TextField(
              controller: composer.textEditingController,
              focusNode: _focusNode,
              enabled: isEnabled,
              minLines: widget.minLines,
              maxLines: widget.maxLines,
              textInputAction: widget.textInputAction,
              textCapitalization: TextCapitalization.sentences,
              style: textStyle,
              decoration: InputDecoration(
                hintText: widget.hintText ?? AITranslations.of(context).composerPlaceholder,
                hintStyle: placeholderStyle,
                border: InputBorder.none,
                isDense: true,
                // Desktop's compact density would take 8 off the field's height.
                visualDensity: VisualDensity.standard,
                contentPadding: contentPadding,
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
    );

    Widget oneLine(Widget? leading, Widget? dictation, Widget? trailing) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ?leading,
          Expanded(
            child: field(
              EdgeInsetsDirectional.fromSTEB(
                leading == null ? 16 : 0,
                14,
                trailing == null && dictation == null ? 16 : 8,
                14,
              ),
            ),
          ),
          ?dictation,
          ?trailing,
        ],
      );
    }

    // Figma's text area is 12 above a line padded by 2, so the text sits 14 from the top.
    Widget twoRows(Widget? leading, Widget? dictation, Widget? trailing) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field(const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 2)),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [?leading, const Spacer(), ?dictation, ?trailing]),
        ),
      ],
    );

    // Figma's dictating field: cancel in the `+` button's place, then the waveform 12 from the
    // buttons' circles on either side, which their 48 cells already put 8 from it.
    Widget dictating(Widget? dictation, Widget? trailing) => Row(
      children: [
        StreamButton.icon(
          icon: Icon(context.streamIcons.xmark),
          style: .secondary,
          size: .small,
          tooltip: AITranslations.of(context).cancelDictation,
          onPressed: () => unawaited(_dictation.cancel()),
        ),
        const SizedBox(width: 4),
        Expanded(child: ComposerDictationWaveform(level: _dictation.level)),
        SizedBox(width: dictation == null && trailing == null ? 16 : 4),
        ?dictation,
        ?trailing,
      ],
    );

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
          // Taps on the field's buttons don't take focus off its text, which would fold it to
          // one line under them.
          child: TextFieldTapRegion(
            child: ComposerAttachMenuAnchor(
              link: _pillLink,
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
                  // The slots' builders read the composer, so they run again as it changes.
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      _expandedNotifier,
                      _enabledNotifier,
                      composer,
                      _dictation,
                    ]),
                    builder: (context, _) {
                      final dictation = dictationButton();
                      final trailing = inputTrailing();
                      if (_dictation.isDictating) return dictating(dictation, trailing);
                      final leading = inputLeading();
                      // With no button to put in the second row, the field stays a single row
                      // rather than showing an empty one.
                      final hasButtons = leading != null || dictation != null || trailing != null;
                      return _expandedNotifier.value && hasButtons
                          ? twoRows(leading, dictation, trailing)
                          : oneLine(leading, dictation, trailing);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // The menu anchors to the field itself, inside any wrapper's own padding.
    inputPill = CompositedTransformTarget(link: _pillLink, child: inputPill);
    if (widget.inputWrapper case final wrap?) {
      inputPill = wrap(context, inputPill);
    }

    Widget content = Padding(
      padding: widget.padding,
      child: ListenableBuilder(
        listenable: Listenable.merge([_enabledNotifier, composer]),
        child: inputPill,
        builder: (context, inputPill) {
          final isEnabled = _enabledNotifier.value;
          return IgnorePointer(
            ignoring: !isEnabled,
            child: Opacity(
              opacity: isEnabled ? 1 : 0.5,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 8,
                children: [
                  ?widget.leadingBuilder?.call(context, MessageComposerLeadingProps.from(props())),
                  Expanded(child: inputPill!),
                  ?widget.trailingBuilder?.call(
                    context,
                    MessageComposerTrailingProps.from(props()),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (widget.safeArea) {
      content = SafeArea(top: false, child: content);
    }
    return content;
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
  Color get chatOptionBackgroundColor => _colors.backgroundInverse;

  @override
  TextStyle get chatOptionTextStyle =>
      _textTheme.metadataEmphasis.copyWith(color: _colors.textOnInverse);
}
