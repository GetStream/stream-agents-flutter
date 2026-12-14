import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// The device's speech recognizer, which the composer dictates with.
///
/// One instance lives for the whole process: the plugin's recognizer is itself a singleton, and
/// keeps the status and error handlers of the first `initialize` only, so they are registered once
/// here and handed on to whichever dictation is running.
@internal
class SpeechRecognizer extends ChangeNotifier {
  SpeechRecognizer._(this._speech);

  /// The recognizer the composer dictates with.
  static SpeechRecognizer instance = SpeechRecognizer._(SpeechToText());

  /// Replaces [instance] with one over [speech], such as one over a fake platform.
  @visibleForTesting
  static void debugUse(SpeechToText speech) => instance = SpeechRecognizer._(speech);

  final SpeechToText _speech;

  bool? _isAvailable;
  bool _isPermissionDenied = false;
  bool _isListening = false;
  bool _starting = false;
  bool _cancelledWhileStarting = false;
  Object? _owner;
  Future<bool>? _initializing;

  // A dictation's final result arrives after it stops, so its callback stays attached for a
  // while after; cancelling, or the next start, drops it at once.
  ValueChanged<String>? _onResult;
  Timer? _detachTimer;
  static final _detachDelay = SpeechToText.defaultFinalTimeout + const Duration(milliseconds: 500);

  final _level = ValueNotifier<double>(0);

  /// Whether a dictation is running.
  bool get isListening => _isListening;

  /// Whether a dictation is starting, which can take as long as the permission prompt is up.
  bool get isStarting => _starting;

  /// Who started the dictation that is running or starting, or last ran.
  Object? get owner => _owner;

  /// Whether the device can recognize speech: `null` until the first dictation asked, then the
  /// answer of the last attempt. Only success is remembered, so the next attempt asks again.
  bool? get isAvailable => _isAvailable;

  /// Whether the last attempt failed because the microphone or speech recognition is refused,
  /// rather than because the device has no recognizer.
  bool get isPermissionDenied => _isPermissionDenied;

  /// How loud the microphone is while listening, from `0` to `1`.
  ValueListenable<double> get level => _level;

  /// Asks for the microphone and speech recognition, if not asked yet, and returns whether the
  /// device can recognize speech.
  Future<bool> ensureInitialized() {
    if (_isAvailable ?? false) return Future.syncValue(true);
    // Taps during the permission prompt share the one platform call.
    return _initializing ??= _initialize();
  }

  Future<bool> _initialize() async {
    _isPermissionDenied = false;
    try {
      final available = await _speech.initialize(onError: _onError, onStatus: _onStatus);
      // A refused permission and a missing recognizer both come back as false.
      if (!available) _isPermissionDenied = !await _hasPermission();
      _isAvailable = available;
      return available;
    } on Object catch (error, stack) {
      // Android 12 and later throw on a device with no recognizer, and a platform without the
      // plugin throws a MissingPluginException.
      _report(error, stack, 'while initializing speech recognition');
      _isAvailable = false;
      return false;
    } finally {
      _initializing = null;
      notifyListeners();
    }
  }

  Future<bool> _hasPermission() async {
    try {
      return await _speech.hasPermission;
    } on Object {
      return true;
    }
  }

  /// Starts a dictation for [owner], asking for permission the first time, and reports what is
  /// heard so far to [onResult].
  ///
  /// Returns whether it started. It doesn't while one is running or starting, when the device
  /// can't recognize speech, or when [cancel] was called while it asked for permission.
  Future<bool> start({
    required Object owner,
    required ValueChanged<String> onResult,
    String? localeId,
    Duration? pauseFor,
  }) async {
    if (_isListening || _starting) return false;
    _starting = true;
    _cancelledWhileStarting = false;
    _owner = owner;
    notifyListeners();
    try {
      if (!await ensureInitialized() || _cancelledWhileStarting) return false;
      _detach();
      _onResult = onResult;
      // Set now rather than on the recognizer's listening status, which can come late or not at
      // all and would leave a dictation running with no way to stop it.
      _setListening(true);
      try {
        await _speech.listen(
          onResult: _deliver,
          onSoundLevelChange: _onSoundLevel,
          listenOptions: SpeechListenOptions(
            listenMode: ListenMode.dictation,
            cancelOnError: true,
            localeId: localeId,
            pauseFor: pauseFor ?? _pauseFor,
          ),
        );
      } on Object catch (error, stack) {
        // Such as another app holding the microphone.
        _setListening(false);
        _report(error, stack, 'while starting speech recognition');
        return false;
      }
      return true;
    } finally {
      _starting = false;
      notifyListeners();
    }
  }

  /// Stops listening; what was heard, including the final result that comes after, is kept.
  Future<void> stop() async {
    if (!_isListening) return;
    _setListening(false);
    try {
      await _speech.stop();
    } on Object catch (error, stack) {
      _report(error, stack, 'while stopping speech recognition');
    } finally {
      _scheduleDetach();
    }
  }

  /// Stops listening and drops anything not delivered yet; a dictation still asking for
  /// permission doesn't start.
  Future<void> cancel() async {
    if (_starting) _cancelledWhileStarting = true;
    final wasListening = _isListening;
    _detach();
    if (!wasListening) return;
    _setListening(false);
    try {
      await _speech.cancel();
    } on Object catch (error, stack) {
      _report(error, stack, 'while cancelling speech recognition');
    }
  }

  /// Forgets a failed attempt, so the next dictation asks the platform again, such as after the
  /// person granted the permission in the system settings.
  void invalidateAvailability() {
    if (_isListening || (_isAvailable ?? true)) return;
    _isAvailable = null;
    _isPermissionDenied = false;
    notifyListeners();
  }

  // Apple's recognizer goes on until it is stopped, so a pause in what it hears ends it. Android's
  // ends on silence by itself, and many of its engines send nothing until the end of a sentence,
  // so a pause there would cut the person off mid-sentence.
  static Duration? get _pauseFor => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => const Duration(seconds: 3),
    _ => null,
  };

  void _deliver(SpeechRecognitionResult result) => _onResult?.call(result.recognizedWords);

  void _onStatus(String status) => _setListening(status == SpeechToText.listeningStatus);

  void _onError(SpeechRecognitionError error) => _setListening(false);

  void _onSoundLevel(double level) {
    if (_isListening) _level.value = normalizeLevel(level);
  }

  /// The plugin's sound level as `0` (a quiet room) to `1` (a raised voice).
  ///
  /// Apple platforms report the input's power in decibels: -50 is a quiet room and -10 a raised
  /// voice. Android reports the recognizer's RMS in decibels from -2 to 10, where up to 0 is
  /// silence and a voice at a normal distance stays in the low single digits, so its range is
  /// spread out with a square root, or speech would barely rise above the silent dots.
  @visibleForTesting
  static double normalizeLevel(double level, [TargetPlatform? platform]) {
    if (level.isNaN) return 0;
    return switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => ((level + 50) / 40).clamp(0.0, 1.0),
      _ => math.sqrt((level / 10).clamp(0.0, 1.0)),
    };
  }

  void _setListening(bool listening) {
    if (listening == _isListening) return;
    _isListening = listening;
    if (!listening) {
      _level.value = 0;
      _scheduleDetach();
    }
    notifyListeners();
  }

  void _scheduleDetach() {
    if (_onResult == null) return;
    _detachTimer?.cancel();
    _detachTimer = Timer(_detachDelay, _detach);
  }

  void _detach() {
    _detachTimer?.cancel();
    _detachTimer = null;
    _onResult = null;
  }

  static void _report(Object error, StackTrace stack, String context) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'stream_agents_ui',
        context: ErrorDescription(context),
      ),
    );
  }
}
