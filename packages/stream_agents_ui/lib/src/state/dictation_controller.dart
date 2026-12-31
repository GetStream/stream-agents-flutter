import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/flutter/flutter.dart';

import 'message_composer_controller.dart';

/// What a [DictationController] is doing, or why it can't dictate.
enum DictationStatus {
  /// Nothing: a dictation can start.
  idle,

  /// Asking for the microphone and speech recognition, or getting the recognizer going.
  starting,

  /// Listening.
  dictating,

  /// Done listening, and waiting for the last of what was heard, which can take a moment.
  transcribing,

  /// The last attempt found the microphone or speech recognition refused. The next dictation
  /// asks again, though a platform that won't show its prompt again refuses at once: the person
  /// grants it in the system settings.
  permissionDenied,

  /// The device has no speech recognizer, or the platform no speech recognition.
  unavailable,
}

/// Dictates into a [MessageComposerController] with the device's speech recognizer.
///
/// What is heard is written after the text the composer had when the dictation started. [stop]
/// keeps it, [cancel] puts the text back as it was. Editing the text another way ends the
/// dictation and keeps the text.
///
/// `MessageComposer` makes one for its composer and hands it to the widgets in its slots, such as
/// `MessageComposerDictationButton`.
class DictationController extends ChangeNotifier {
  /// Creates a [DictationController] that dictates into [composer].
  DictationController({required this.composer}) {
    _recognizer.addListener(_onRecognizerChanged);
    _lifecycle = AppLifecycleListener(
      // Coming back from the system settings is how a refused permission gets granted.
      onResume: _recognizer.invalidateAvailability,
      onHide: () => unawaited(stop()),
    );
  }

  /// Asks for the microphone and speech recognition, such as on an onboarding screen, rather than
  /// on the first dictation.
  ///
  /// Returns [DictationStatus.idle] when the device can dictate,
  /// [DictationStatus.permissionDenied] when the microphone or speech recognition is refused, and
  /// [DictationStatus.unavailable] when the device has no recognizer.
  static Future<DictationStatus> requestPermission() async {
    final recognizer = SpeechRecognizer.instance;
    if (await recognizer.ensureInitialized()) return DictationStatus.idle;
    return recognizer.isPermissionDenied
        ? DictationStatus.permissionDenied
        : DictationStatus.unavailable;
  }

  /// The composer the dictation is written into.
  final MessageComposerController composer;

  final SpeechRecognizer _recognizer = SpeechRecognizer.instance;

  bool get _owns => identical(_recognizer.owner, this);
  String _draft = '';
  String? _written;
  bool _disposed = false;
  late final AppLifecycleListener _lifecycle;
  // What listeners last heard, so another composer's dictation doesn't rebuild this one's.
  (DictationStatus, bool)? _notified;

  /// What this composer's dictation is doing, or why it can't dictate.
  DictationStatus get status {
    if (_owns) {
      switch (_recognizer.phase) {
        case SpeechPhase.starting:
          return DictationStatus.starting;
        case SpeechPhase.listening:
          return DictationStatus.dictating;
        case SpeechPhase.transcribing:
          return DictationStatus.transcribing;
        case SpeechPhase.idle:
          break;
      }
    }
    if (_recognizer.isAvailable ?? true) return DictationStatus.idle;
    return _recognizer.isPermissionDenied
        ? DictationStatus.permissionDenied
        : DictationStatus.unavailable;
  }

  /// Whether the recognizer is listening for this composer.
  bool get isDictating => status == DictationStatus.dictating;

  /// Whether a dictation is starting for this composer, such as while the permission prompt is
  /// up.
  bool get isStarting => status == DictationStatus.starting;

  /// Whether a dictation can start now: `false` while any composer dictates, during a voice call,
  /// and once the device turned out to have no speech recognizer. A refused permission still lets
  /// the next dictation ask again.
  bool get isAvailable => _recognizer.canStart && status != DictationStatus.unavailable;

  /// How loud the microphone is while dictating, from `0` to `1`.
  @internal
  ValueListenable<double> get level => _recognizer.level;

  /// Starts a dictation after the composer's text, asking for the permissions the first time.
  ///
  /// It recognizes [locale]'s language, or the device's when it is `null`. A pause of
  /// [silenceTimeout] in what it hears ends it; when `null`, three seconds on iOS and macOS, and
  /// the recognizer's own end of speech on Android.
  Future<void> start({Locale? locale, Duration? silenceTimeout}) async {
    if (_disposed || !isAvailable) return;
    _draft = composer.text;
    _written = null;
    composer.textEditingController
      ..removeListener(_onTextEdited)
      ..addListener(_onTextEdited);
    final started = await _recognizer.start(
      owner: this,
      onResult: _onResult,
      localeId: locale?.toLanguageTag(),
      pauseFor: silenceTimeout,
    );
    // The text may have changed while the permission prompt was up.
    if (started && _written == null && !_disposed) _draft = composer.text;
  }

  /// Stops listening; what was heard stays in the composer, the last of it once
  /// [DictationStatus.transcribing] is over. A dictation still asking for permission doesn't
  /// start.
  Future<void> stop() async {
    if (_owns) await _recognizer.stop();
  }

  /// Stops listening and puts back the composer's text from before the dictation.
  Future<void> cancel() async {
    if (!_owns || _recognizer.phase == SpeechPhase.idle) return;
    final dictated = _written != null && composer.text == _written;
    _written = null;
    // The recognizer is idle before its round trip, so putting the text back doesn't read as an
    // edit, and nothing typed once the field shows again is overwritten.
    final cancelling = _recognizer.cancel();
    if (dictated) composer.text = _draft;
    await cancelling;
  }

  void _onResult(String words) {
    // Only the dictation's own text is replaced, never what was typed over it.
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
    // Text typed while the permission prompt is up is what the dictation goes after.
    if (status != DictationStatus.dictating && status != DictationStatus.transcribing) return;
    if (composer.text != (_written ?? _draft)) unawaited(_recognizer.cancel());
  }

  void _onRecognizerChanged() {
    if (_disposed) return;
    final state = (status, isAvailable);
    if (state == _notified) return;
    _notified = state;
    notifyListeners();
  }

  /// Ends the dictation as the composer sends, and completes with whether to go on sending.
  ///
  /// It stops listening and waits for the last of what was heard, so the send has all of it; a
  /// [cancel] meanwhile completes it with `false`.
  @internal
  Future<bool> endForSend() async {
    if (!_owns) return true;
    switch (_recognizer.phase) {
      case SpeechPhase.idle:
        return true;
      case SpeechPhase.starting:
        await _recognizer.cancel();
        return true;
      case SpeechPhase.listening || SpeechPhase.transcribing:
        await _recognizer.stop();
        final transcribed = await _recognizer.transcription;
        return transcribed && !_disposed;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    // Detached first: cancelling notifies the recognizer's listeners while the widget tree may
    // be locked.
    _disposed = true;
    composer.textEditingController.removeListener(_onTextEdited);
    _recognizer.removeListener(_onRecognizerChanged);
    _lifecycle.dispose();
    if (_owns) unawaited(_recognizer.cancel());
    super.dispose();
  }
}

final _endsInWhitespace = RegExp(r'\s$');

// [heard] after [draft], with a space between unless [draft] is empty or ends in whitespace.
String _afterDraft(String draft, String heard) {
  if (draft.isEmpty || _endsInWhitespace.hasMatch(draft)) return '$draft$heard';
  return '$draft $heard';
}
