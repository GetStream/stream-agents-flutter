import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'voice_activity.dart';

/// What the [SpeechRecognizer] is doing.
@internal
enum SpeechPhase {
  /// Nothing: a dictation can start.
  idle,

  /// Asking for the microphone and speech recognition before it listens.
  starting,

  /// Listening.
  listening,

  /// Done listening, and waiting for the last of what it heard.
  transcribing,
}

/// The device's speech recognizer, which the composer dictates with.
///
/// One instance lives for the whole process, as the plugin's recognizer is itself a singleton,
/// and one dictation runs at a time.
@internal
class SpeechRecognizer extends ChangeNotifier {
  SpeechRecognizer._(this._speech) {
    voiceActivity.addListener(_onVoiceActivity);
  }

  /// The recognizer the composer dictates with.
  static SpeechRecognizer instance = SpeechRecognizer._(SpeechToText());

  /// Replaces [instance] with one over [speech], such as one over a fake platform.
  @visibleForTesting
  static void debugUse(SpeechToText speech) {
    voiceActivity.removeListener(instance._onVoiceActivity);
    instance = SpeechRecognizer._(speech);
  }

  final SpeechToText _speech;

  SpeechPhase _phase = SpeechPhase.idle;
  bool? _isAvailable;
  bool _isPermissionDenied = false;
  Object? _owner;
  Future<bool>? _initializing;
  // Bumped by a cancel, so a start or a permission prompt it overtook doesn't go on.
  int _attempt = 0;
  bool _listenInFlight = false;
  // A stop or cancel that came while the platform was still starting to listen, which it would
  // miss, so it is sent once the platform answers.
  Future<void> Function()? _afterListen;
  ValueChanged<String>? _onResult;
  Timer? _transcribeTimer;
  Completer<bool>? _transcription;
  // The plugin turns the last partial result into the final one after its own timeout, so
  // anything still to come comes by then.
  static final _finalWait = SpeechToText.defaultFinalTimeout + const Duration(milliseconds: 500);

  final _level = ValueNotifier<double>(0);

  /// What it is doing.
  SpeechPhase get phase => _phase;

  /// Whether a dictation can start now: it is [SpeechPhase.idle], no voice call uses the
  /// microphone, and the platform isn't still starting one that was cancelled meanwhile, which
  /// would cancel the next one once it answers.
  bool get canStart => _phase == SpeechPhase.idle && !_listenInFlight && !voiceActivity.value;

  /// Who started the dictation that is running, or last ran.
  Object? get owner => _owner;

  /// Whether the device can recognize speech: `null` until the first dictation asked, then the
  /// answer of the last attempt. Only success is remembered, so the next attempt asks again.
  bool? get isAvailable => _isAvailable;

  /// Whether the last attempt failed because the microphone or speech recognition is refused,
  /// rather than because the device has no recognizer.
  bool get isPermissionDenied => _isPermissionDenied;

  /// How loud the microphone is while listening, from `0` to `1`.
  ValueListenable<double> get level => _level;

  /// Completes once the dictation is transcribed: `true` with all of it delivered, `false` when
  /// it was cancelled. Completes at once with `true` when it isn't transcribing.
  Future<bool> get transcription => _transcription?.future ?? Future.syncValue(true);

  /// Asks for the microphone and speech recognition, if not asked yet, and returns whether the
  /// device can recognize speech.
  Future<bool> ensureInitialized() {
    if (_isAvailable ?? false) return Future.syncValue(true);
    // Taps during the permission prompt share the one platform call.
    return _initializing ??= _initialize(_attempt);
  }

  Future<bool> _initialize(int attempt) async {
    _isPermissionDenied = false;
    try {
      final available = await _speech.initialize(onError: _onError, onStatus: _onStatus);
      // A refused permission and a missing recognizer both come back as false.
      if (!available) _isPermissionDenied = !await _hasPermission();
      _isAvailable = available;
      return available;
    } on Object catch (error, stack) {
      // Android 12 and later throw on a device with no recognizer, and a platform without the
      // plugin throws a MissingPluginException: what the device can't do, not a fault.
      if (error is PlatformException || error is MissingPluginException) {
        _log('speech recognition is not available', error, stack);
      } else {
        _report(error, stack, 'while initializing speech recognition');
      }
      _isAvailable = false;
      return false;
    } finally {
      if (attempt == _attempt) _initializing = null;
      notifyListeners();
    }
  }

  Future<bool> _hasPermission() async {
    try {
      return await _speech.hasPermission;
    } on Object catch (error, stack) {
      // Taken as refused, so the next tap asks again rather than the button turning off.
      _log('could not read the speech recognition permission', error, stack);
      return false;
    }
  }

  /// Starts a dictation for [owner], asking for permission the first time, and reports what is
  /// heard so far to [onResult].
  ///
  /// Returns whether it started. It doesn't unless it [canStart], when the device can't
  /// recognize speech, or when [cancel] was called while it asked for permission.
  Future<bool> start({
    required Object owner,
    required ValueChanged<String> onResult,
    String? localeId,
    Duration? pauseFor,
  }) async {
    if (!canStart) return false;
    final attempt = _attempt;
    _owner = owner;
    _setPhase(SpeechPhase.starting);
    final available = await ensureInitialized();
    if (attempt != _attempt) return false;
    if (!available) {
      _setPhase(SpeechPhase.idle);
      return false;
    }
    _onResult = onResult;
    // The plugin keeps the handlers of its first initialize only, which may have been the app's
    // own, so they are set again for each dictation.
    _speech
      ..statusListener = _onStatus
      ..errorListener = _onError;
    // Listening from now rather than from the recognizer's listening status, which can come late
    // or not at all and would leave a dictation running with no way to stop it.
    _setPhase(SpeechPhase.listening);
    _listenInFlight = true;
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
      _listenInFlight = false;
      _afterListen = null;
      notifyListeners();
      if (attempt == _attempt) _end(transcribed: false);
      // Such as another app holding the microphone.
      if (error is ListenFailedException) {
        _log('could not start speech recognition', error, stack);
      } else {
        _report(error, stack, 'while starting speech recognition');
      }
      return false;
    }
    _listenInFlight = false;
    notifyListeners();
    if (_afterListen case final end?) {
      _afterListen = null;
      await end();
    }
    return attempt == _attempt;
  }

  /// Stops listening, then delivers the last of what was heard while [SpeechPhase.transcribing].
  /// A dictation still asking for permission doesn't start.
  Future<void> stop() async {
    switch (_phase) {
      case SpeechPhase.starting:
        return cancel();
      case SpeechPhase.listening:
        _beginTranscribing();
        if (_listenInFlight) {
          _afterListen = _stopPlatform;
          return;
        }
        await _stopPlatform();
      case SpeechPhase.idle || SpeechPhase.transcribing:
        return;
    }
  }

  /// Stops listening and drops anything not delivered yet; a dictation still asking for
  /// permission doesn't start.
  Future<void> cancel() async {
    final phase = _phase;
    if (phase == SpeechPhase.idle) return;
    _attempt++;
    // A permission prompt that never answers, as on an Android activity recreated under it,
    // would otherwise hold every later start.
    if (phase == SpeechPhase.starting) _initializing = null;
    _end(transcribed: false);
    if (phase == SpeechPhase.starting) return;
    if (_listenInFlight) {
      _afterListen = _cancelPlatform;
      return;
    }
    await _cancelPlatform();
  }

  /// Forgets a failed attempt, so the next dictation asks the platform again, such as after the
  /// person granted the permission in the system settings.
  void invalidateAvailability() {
    if (_phase != SpeechPhase.idle || (_isAvailable ?? true)) return;
    _isAvailable = null;
    _isPermissionDenied = false;
    notifyListeners();
  }

  // A call takes the microphone, which ends a dictation as its stop button does.
  void _onVoiceActivity() {
    // A screen can start or hang up a call as it is built or disposed, while the tree is locked.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _onVoiceActivity());
      return;
    }
    if (voiceActivity.value) unawaited(stop());
    notifyListeners();
  }

  // Apple's recognizer goes on until it is stopped, so a pause in what it hears ends it. Android's
  // ends on silence by itself, and many of its engines send nothing until the end of a sentence,
  // so a pause there would cut the person off mid-sentence.
  static Duration? get _pauseFor => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => const Duration(seconds: 3),
    _ => null,
  };

  void _deliver(SpeechRecognitionResult result) {
    _onResult?.call(result.recognizedWords);
    if (result.finalResult && _phase == SpeechPhase.transcribing) _end(transcribed: true);
  }

  void _onStatus(String status) {
    switch (status) {
      // The recognizer ended by itself, such as after a pause; what it heard last still comes.
      case SpeechToText.notListeningStatus when _phase == SpeechPhase.listening:
        _beginTranscribing();
      // The plugin holds this back until the final result is delivered.
      case SpeechToText.doneStatus
          when _phase == SpeechPhase.listening || _phase == SpeechPhase.transcribing:
        _end(transcribed: true);
    }
  }

  void _onError(SpeechRecognitionError error) {
    _log('speech recognition failed: ${error.errorMsg}', error);
    if (error.errorMsg == 'error_permission') {
      _isAvailable = false;
      _isPermissionDenied = true;
    }
    // After any other error the recognizer's status says whether it goes on.
    if (!error.permanent) return;
    // The plugin cancels on a permanent error, so nothing more comes.
    if (_phase == SpeechPhase.listening || _phase == SpeechPhase.transcribing) {
      _end(transcribed: true);
    } else {
      notifyListeners();
    }
  }

  void _onSoundLevel(double level) {
    if (_phase == SpeechPhase.listening) _level.value = normalizeLevel(level);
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

  void _beginTranscribing() {
    _transcription ??= Completer<bool>();
    _transcribeTimer?.cancel();
    _transcribeTimer = Timer(_finalWait, () => _end(transcribed: true));
    _setPhase(SpeechPhase.transcribing);
  }

  void _end({required bool transcribed}) {
    _transcribeTimer?.cancel();
    _transcribeTimer = null;
    _onResult = null;
    final transcription = _transcription;
    _transcription = null;
    _setPhase(SpeechPhase.idle);
    transcription?.complete(transcribed);
  }

  void _setPhase(SpeechPhase phase) {
    if (phase == _phase) return;
    _phase = phase;
    if (phase != SpeechPhase.listening) _level.value = 0;
    notifyListeners();
  }

  Future<void> _stopPlatform() async {
    try {
      await _speech.stop();
    } on Object catch (error, stack) {
      _report(error, stack, 'while stopping speech recognition');
    }
  }

  Future<void> _cancelPlatform() async {
    try {
      await _speech.cancel();
    } on Object catch (error, stack) {
      _report(error, stack, 'while cancelling speech recognition');
    }
  }

  // What the device can't do, rather than a fault of the app's, so it is logged rather than
  // reported to FlutterError.onError, which many apps send to their crash reports.
  static void _log(String message, Object error, [StackTrace? stack]) =>
      developer.log(message, name: 'stream_agents_ui', error: error, stackTrace: stack);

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
