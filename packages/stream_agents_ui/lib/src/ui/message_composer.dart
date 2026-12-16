import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension;

import 'ai_translations.dart';
import 'composer_attach_button.dart';
import 'composer_attachments.dart';
import 'composer_controls.dart';
import 'composer_dictation_button.dart';
import 'composer_dictation_field.dart';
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
/// The field holds a [MessageComposerAttachButton] at its start and, at its end, a
/// [MessageComposerDictationButton] and a send button that turns into a stop button while the
/// agent replies. Empty and unfocused, the field is one line with the buttons beside the text;
/// focused or holding something, the text spans the field and the buttons sit in a row below it.
/// With no button to put in that row, the field stays a single row that grows with its text.
///
/// Three slots in the field build a widget of the app's own from what the composer hands them,
/// its [MessageComposerComponentProps]:
///
/// * [leadingBuilder] builds what sits at the start of the field, in place of the attach
///   button;
/// * [inputTrailingBuilder] builds what sits after the text, before the send button's place, in
///   place of the dictation button;
/// * [trailingBuilder] builds what sits in the send button's place whenever neither the send
///   nor the stop button shows, such as an app's button into voice. It is empty by default.
///
/// The builders run again whenever the composer's controller changes, every keystroke included,
/// so they can read `props.controller` directly and should stay light. A builder that returns
/// `null` leaves its slot empty.
///
/// To offer voice from the field while it is empty:
///
/// ```dart
/// MessageComposer(
///   session: session,
///   trailingBuilder: (context, props) => IconButton(
///     icon: const Icon(Icons.graphic_eq),
///     onPressed: openVoiceMode,
///   ),
/// )
/// ```
///
/// To put the attach button outside the field:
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
class MessageComposer extends StatefulWidget {
  /// Creates a [MessageComposer] bound directly to an [AgentSessionController].
  const MessageComposer({
    super.key,
    required AgentSessionController this.session,
    this.enableAttachments = true,
    this.onPickAttachments,
    this.enableVoiceDictation = true,
    this.leadingBuilder,
    this.inputTrailingBuilder,
    this.trailingBuilder,
    this.inputWrapper,
    this.hintText,
    this.focusNode,
    this.minLines = 1,
    this.maxLines = 8,
    this.textInputAction = TextInputAction.newline,
    this.allowSendWhileGenerating = false,
    this.enabled,
    this.safeArea = true,
    this.padding = const EdgeInsets.all(16),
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
    this.inputTrailingBuilder,
    this.trailingBuilder,
    this.inputWrapper,
    this.hintText,
    this.focusNode,
    this.minLines = 1,
    this.maxLines = 8,
    this.textInputAction = TextInputAction.newline,
    this.allowSendWhileGenerating = false,
    this.enabled = true,
    this.safeArea = true,
    this.padding = const EdgeInsets.all(16),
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
  /// A [leadingBuilder] replaces the button whatever this says. The chat options are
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
  /// An [inputTrailingBuilder] replaces the button whatever this says. The app declares the
  /// microphone and speech recognition permissions either way, as the speech recognizer is still
  /// linked.
  ///
  /// While the composer dictates, its field shows a button that cancels the dictation in place of
  /// the `+` button, and a waveform of the microphone in place of the text, whichever button
  /// started it.
  final bool enableVoiceDictation;

  /// Builds what sits at the start of the field, in place of its [MessageComposerAttachButton].
  final MessageComposerSlotBuilder<MessageComposerLeadingProps>? leadingBuilder;

  /// Builds what sits after the text, before the send button's place, in place of its
  /// [MessageComposerDictationButton]. It shows whatever the composer is doing.
  ///
  /// To dictate in a language of the app's choice:
  ///
  /// ```dart
  /// inputTrailingBuilder: (context, props) => MessageComposerDictationButton.fromProps(
  ///   props,
  ///   locale: const Locale('de', 'DE'),
  /// ),
  /// ```
  final MessageComposerSlotBuilder<MessageComposerInputTrailingProps>? inputTrailingBuilder;

  /// Builds what sits at the end of the field, in the send button's place whenever neither the
  /// send nor the stop button shows, such as an app's button into voice. Empty by default.
  final MessageComposerSlotBuilder<MessageComposerTrailingProps>? trailingBuilder;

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
  /// something to send, and [trailingBuilder]'s widget otherwise. The send button is hidden too
  /// while the composer is disabled.
  final bool allowSendWhileGenerating;

  /// Optional explicit enabled override. Defaults to `session.canSend` or `true`.
  final bool? enabled;

  /// Whether to wrap the composer in a bottom [SafeArea]. Defaults to `true`.
  ///
  /// The fade behind a floating composer reaches down through the safe area with it.
  final bool safeArea;

  /// Space around the field, within the fade behind it when it floats.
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
  final _pillKey = GlobalKey();

  // The field and the buttons move between the one-line and the two-row layout, and keep their
  // state, such as the text field's focus and an open attach menu, as they do.
  final _fieldKey = GlobalKey();
  final _leadingKey = GlobalKey();
  final _trailingKey = GlobalKey();
  final _inputTrailingKey = GlobalKey();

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
    // A disabled composer takes no taps, so nothing could stop it.
    if (!_isEnabled) unawaited(_dictation.stop());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off screen, such as under another route, nothing could stop it either.
    if (!TickerMode.valuesOf(context).enabled) unawaited(_dictation.stop());
  }

  void _syncExpanded() {
    _expandedNotifier.value = _isExpanded;
  }

  bool get _canSend =>
      _isEnabled &&
      _dictation.status != DictationStatus.transcribing &&
      (_composer.hasContent || _dictation.isDictating) &&
      (!_composer.isGenerating || widget.allowSendWhileGenerating);

  void _handleSend() => unawaited(_send());

  Future<void> _send() async {
    if (!_canSend) return;
    final composer = _composer;
    final dictation = _dictation;
    if (!await dictation.endForSend()) return;
    // The composer may have moved to another conversation meanwhile, or stopped taking input.
    if (!mounted || !identical(dictation, _dictation)) return;
    if (!_isEnabled || (composer.isGenerating && !widget.allowSendWhileGenerating)) return;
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
      enabled: _enabledNotifier.value,
      allowSendWhileGenerating: widget.allowSendWhileGenerating,
    );

    Widget? buildLeading() {
      final slotProps = MessageComposerLeadingProps.from(props());
      final child = switch (widget.leadingBuilder) {
        final build? => build(context, slotProps),
        null when widget.enableAttachments => MessageComposerAttachButton.fromProps(slotProps),
        null => null,
      };
      return child == null ? null : KeyedSubtree(key: _leadingKey, child: child);
    }

    Widget? buildTrailing() {
      final slotProps = MessageComposerTrailingProps.from(props());
      final showsSendButton =
          slotProps.canSend ||
          _dictation.status == DictationStatus.transcribing ||
          (composer.isGenerating && !slotProps.allowSendWhileGenerating);
      final child = showsSendButton
          ? MessageComposerSendButton(props: slotProps)
          : widget.trailingBuilder?.call(context, slotProps);
      return child == null ? null : KeyedSubtree(key: _trailingKey, child: child);
    }

    Widget? buildInputTrailing() {
      final slotProps = MessageComposerInputTrailingProps.from(props());
      final child = switch (widget.inputTrailingBuilder) {
        final build? => build(context, slotProps),
        null when widget.enableVoiceDictation => MessageComposerDictationButton.fromProps(
          slotProps,
        ),
        null => null,
      };
      return child == null ? null : KeyedSubtree(key: _inputTrailingKey, child: child);
    }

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
                  ? (_) => _handleSend()
                  : null,
            ),
          ),
        ),
      ),
    );

    Widget oneLine(Widget? leading, Widget? inputTrailing, Widget? trailing) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ?leading,
          Expanded(
            child: field(
              EdgeInsetsDirectional.fromSTEB(
                leading == null ? 16 : 0,
                14,
                trailing == null && inputTrailing == null ? 16 : 8,
                14,
              ),
            ),
          ),
          ?inputTrailing,
          ?trailing,
        ],
      );
    }

    // Figma's text area is 12 above a line padded by 2, so the text sits 14 from the top.
    Widget twoRows(Widget? leading, Widget? inputTrailing, Widget? trailing) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field(const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 2)),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [?leading, const Spacer(), ?inputTrailing, ?trailing]),
        ),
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
              targetKey: _pillKey,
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
                      final inputTrailing = buildInputTrailing();
                      final trailing = buildTrailing();
                      if (_dictation.status
                          case DictationStatus.dictating || DictationStatus.transcribing) {
                        return ComposerDictationField(
                          dictation: _dictation,
                          dictationButton: inputTrailing,
                          trailing: trailing,
                        );
                      }
                      final leading = buildLeading();
                      // With no button to put in the second row, the field stays a single row
                      // rather than showing an empty one.
                      final hasButtons =
                          leading != null || inputTrailing != null || trailing != null;
                      return _expandedNotifier.value && hasButtons
                          ? twoRows(leading, inputTrailing, trailing)
                          : oneLine(leading, inputTrailing, trailing);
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
    inputPill = CompositedTransformTarget(key: _pillKey, link: _pillLink, child: inputPill);
    if (widget.inputWrapper case final wrap?) {
      inputPill = wrap(context, inputPill);
    }

    Widget content = Padding(
      padding: widget.padding,
      child: ValueListenableBuilder<bool>(
        valueListenable: _enabledNotifier,
        child: inputPill,
        builder: (context, isEnabled, inputPill) => IgnorePointer(
          ignoring: !isEnabled,
          child: Opacity(opacity: isEnabled ? 1 : 0.5, child: inputPill),
        ),
      ),
    );
    if (widget.safeArea) {
      content = SafeArea(top: false, child: content);
    }
    if (!ComposerFloats.of(context)) return content;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: _Fade(
            color: ComposerFadeColor.maybeOf(context) ?? context.streamColorScheme.backgroundApp,
          ),
        ),
        content,
      ],
    );
  }
}

/// Marks the [MessageComposer]s below as floating over the conversation, which they then fade out
/// behind their field. Set by `FloatingComposer`.
class ComposerFloats extends InheritedWidget {
  /// Marks the [MessageComposer]s in [child] as floating.
  const ComposerFloats({super.key, required super.child});

  /// Whether a [ComposerFloats] is above [context].
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComposerFloats>() != null;

  @override
  bool updateShouldNotify(ComposerFloats oldWidget) => false;
}

/// The color of the page below a floating [MessageComposer], which what scrolls beneath it fades
/// into, for a page that isn't `backgroundApp`.
///
/// Set it above a `FloatingComposer` on a screen of your own whose page has another color, such
/// as a brand tint. `AgentSessionView` sets it from its `backgroundColor`.
class ComposerFadeColor extends InheritedWidget {
  /// Fades the [MessageComposer]s below into [color].
  const ComposerFadeColor({super.key, required this.color, required super.child});

  /// The color of the page.
  final Color color;

  /// The color of the closest [ComposerFadeColor] above [context], if any.
  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComposerFadeColor>()?.color;

  @override
  bool updateShouldNotify(ComposerFadeColor oldWidget) => color != oldWidget.color;
}

// What scrolls on beneath the composer, as in a FloatingComposer, goes on under its field and
// fades out into the page there: clear at the composer's top, mostly hidden by 40% of the way
// down and gone at its bottom edge, the top of the keyboard while it is up.
class _Fade extends StatelessWidget {
  const _Fade({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // One gradient rather than a gradient over a fill, which would leave a hairline of the
        // conversation between the two.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.85), color],
                stops: const [0, 0.4, 1],
              ),
            ),
          ),
        ),
        // Taps above the 0.4 stop reach the conversation, such as a link just above the field.
        // Below it, where the fade has mostly hidden what scrolls beneath, they are taken, so
        // nothing hidden is tapped.
        const Column(
          children: [
            Spacer(flex: 2),
            Expanded(
              flex: 3,
              child: Listener(behavior: HitTestBehavior.opaque, child: SizedBox.expand()),
            ),
          ],
        ),
      ],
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
  Color get chatOptionBackgroundColor => _colors.backgroundInverse;

  @override
  TextStyle get chatOptionTextStyle =>
      _textTheme.metadataEmphasis.copyWith(color: _colors.textOnInverse);
}
