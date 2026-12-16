import 'dart:async';
import 'dart:convert';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';
import 'package:stream_agents_ui/src/flutter/flutter.dart';

/// Puts a fresh [FakeSpeech] behind [SpeechRecognizer.instance] and returns it.
FakeSpeech installFakeSpeech() {
  final platform = FakeSpeech();
  SpeechToTextPlatform.instance = platform;
  SpeechRecognizer.debugUse(platform.plugin);
  return platform;
}

/// The device's speech recognizer, driven by the test.
class FakeSpeech extends SpeechToTextPlatform with MockPlatformInterfaceMixin {
  bool initResult = true;
  bool permission = true;
  Exception? initError;
  Exception? listenError;
  Completer<bool>? initGate;

  /// Holds `listen` until it completes, as the platform takes a moment to start listening.
  Completer<void>? listenGate;

  /// The plugin the recognizer runs on, which an app may have initialized first.
  final plugin = SpeechToText.withMethodChannel();

  int initializes = 0;
  int listens = 0;
  int stops = 0;
  int cancels = 0;

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<bool> initialize({dynamic debugLogging = false, List<SpeechConfigOption>? options}) async {
    initializes++;
    if (initError case final error?) throw error;
    if (initGate case final gate?) return gate.future;
    return initResult;
  }

  @override
  Future<bool> listen({
    String? localeId,
    dynamic partialResults = true,
    dynamic onDevice = false,
    int listenMode = 0,
    dynamic sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    listens++;
    if (listenGate case final gate?) await gate.future;
    if (listenError case final error?) throw error;
    status(SpeechToText.listeningStatus);
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
    status(SpeechToText.notListeningStatus);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    status(SpeechToText.notListeningStatus);
  }

  /// Reports [words] as heard so far.
  void hear(String words, {bool isFinal = false}) => onTextRecognition?.call(
    jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.9},
      ],
      'resultType': isFinal ? 2 : 0,
    }),
  );

  void status(String status) => onStatus?.call(status);

  void soundLevel(double level) => onSoundLevel?.call(level);

  void error(String message, {bool permanent = true}) =>
      onError?.call(jsonEncode({'errorMsg': message, 'permanent': permanent}));
}
