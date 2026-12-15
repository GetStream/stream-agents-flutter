import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/flutter/flutter.dart';

import '../support/fake_speech.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSpeech speech;
  late List<String> heard;

  setUp(() {
    speech = installFakeSpeech();
    heard = [];
  });

  Future<bool> start() => SpeechRecognizer.instance.start(owner: Object(), onResult: heard.add);

  test('a refused permission is told apart, and the next start asks again', () async {
    speech
      ..initResult = false
      ..permission = false;

    expect(await start(), isFalse);
    expect(SpeechRecognizer.instance.isPermissionDenied, isTrue);

    speech
      ..initResult = true
      ..permission = true;
    expect(await start(), isTrue);
    expect(speech.initializes, 2);
  });

  test('a device without a recognizer is unavailable', () async {
    speech.initError = PlatformException(code: 'recognizerNotAvailable');
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = FlutterError.presentError);

    expect(await start(), isFalse);
    expect(SpeechRecognizer.instance.isAvailable, isFalse);
    expect(SpeechRecognizer.instance.isPermissionDenied, isFalse);
  });

  test('a start during the permission prompt shares it', () async {
    final gate = speech.initGate = Completer();
    final asked = SpeechRecognizer.instance.ensureInitialized();
    final started = start();
    gate.complete(true);

    expect(await asked, isTrue);
    expect(await started, isTrue);
    expect(speech.initializes, 1);
    expect(speech.listens, 1);
  });

  test('the final result after stopping is kept, and cancelling drops it', () async {
    await start();
    await SpeechRecognizer.instance.stop();
    speech.hear('hello there', isFinal: true);
    expect(heard, ['hello there']);

    await start();
    await SpeechRecognizer.instance.cancel();
    speech.hear('dropped', isFinal: true);
    expect(heard, ['hello there']);
  });

  test("a microphone another app holds doesn't leave it listening", () async {
    speech.listenError = PlatformException(code: 'busy');
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = FlutterError.presentError);

    expect(await start(), isFalse);
    expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);
  });
}
