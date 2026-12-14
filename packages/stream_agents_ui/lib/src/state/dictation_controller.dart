import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/flutter/flutter.dart';

import 'message_composer_controller.dart';

/// Dictates into a [MessageComposerController] with the device's speech recognizer.
///
/// What is heard is written after the text the composer had when the dictation started. [stop]
/// keeps it, [cancel] puts the text back as it was. Editing the text another way, or sending it,
/// ends the dictation and keeps the text.
///
/// `MessageComposer` makes one for its composer and hands it to the widgets in its slots, such as
/// `MessageComposerDictationButton`.
class DictationController extends ChangeNotifier with WidgetsBindingObserver {
  /// Creates a [DictationController] that dictates into [composer].
  DictationController({required this.composer}) {
    _recognizer.addListener(_onRecognizerChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  /// The composer the dictation is written into.
  final MessageComposerController composer;

  SpeechRecognizer get _recognizer => SpeechRecognizer.instance;

  bool get _owns => identical(_recognizer.owner, this);
  String _draft = '';
  String? _written;
  bool _disposed = false;

  /// Whether the recognizer is listening for this composer.
  bool get isDictating => _owns && _recognizer.isListening;

  /// Whether a dictation is starting for this composer, such as while the permission prompt is
  /// up.
  bool get isStarting => _owns && _recognizer.isStarting;

  /// Whether a dictation can start: `false` only once the device turned out to have no speech
  /// recognizer. A refused permission still lets the next tap ask again.
  bool get isAvailable => (_recognizer.isAvailable ?? true) || _recognizer.isPermissionDenied;

  /// How loud the microphone is while dictating, from `0` to `1`.
  @internal
  ValueListenable<double> get level => _recognizer.level;

  /// Starts a dictation if none is running, or stops this composer's.
  Future<void> toggle() => isDictating ? stop() : start();

  /// Starts a dictation after the composer's text, asking for the permissions the first time.
  Future<void> start() async {
    if (_disposed || _recognizer.isListening || _recognizer.isStarting) return;
    _draft = composer.text;
    _written = null;
    composer.textEditingController
      ..removeListener(_onTextEdited)
      ..addListener(_onTextEdited);
    await _recognizer.start(owner: this, onResult: _onResult);
  }

  /// Stops listening; what was heard stays in the composer. A dictation still asking for
  /// permission doesn't start.
  Future<void> stop() async {
    if (isStarting) return _recognizer.cancel();
    if (!isDictating) return;
    await _recognizer.stop();
  }

  /// Stops listening and puts back the composer's text from before the dictation.
  Future<void> cancel() async {
    if (!isDictating && !isStarting) return;
    final dictated = _written != null && composer.text == _written;
    await _abandon();
    if (dictated && !_disposed) composer.text = _draft;
  }

  // Ends the dictation and drops anything still to come, keeping the text as it is.
  Future<void> _abandon() async {
    if (!_owns) return;
    _written = null;
    await _recognizer.cancel();
  }

  void _onResult(String words) {
    // The final result can come after the dictation stopped; it only replaces the dictation's
    // own text.
    if (_disposed || !_owns) return;
    if (composer.text != (_written ?? _draft)) return;
    final heard = words.trim();
    if (heard.isEmpty) return;
    final text = _afterDraft(_draft, heard);
    _written = text;
    composer.textEditingController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onTextEdited() {
    if (!isDictating) return;
    if (composer.text != (_written ?? _draft)) unawaited(_abandon());
  }

  void _onRecognizerChanged() {
    if (!_disposed) notifyListeners();
  }

  /// Sending: ends the dictation without waiting for its final result, so nothing it hears comes
  /// back into the emptied composer.
  @internal
  Future<void> endForSend() => _abandon();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // Coming back from the system settings is how a refused permission gets granted.
        _recognizer.invalidateAvailability();
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        unawaited(stop());
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    if (_owns) unawaited(_abandon());
    _disposed = true;
    composer.textEditingController.removeListener(_onTextEdited);
    _recognizer.removeListener(_onRecognizerChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final _endsInWhitespace = RegExp(r'\s$');

// [heard] after [draft], with a space between unless [draft] is empty or ends in whitespace.
String _afterDraft(String draft, String heard) {
  if (draft.isEmpty || _endsInWhitespace.hasMatch(draft)) return '$draft$heard';
  return '$draft $heard';
}
