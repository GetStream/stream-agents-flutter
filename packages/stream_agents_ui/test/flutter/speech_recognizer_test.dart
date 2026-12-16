import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';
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

  // Starts a dictation whose `listen` the platform holds until the returned gate completes.
  Future<(Future<bool>, Completer<void>)> startHeld() async {
    final gate = speech.listenGate = Completer();
    final started = start();
    while (speech.listens == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    return (started, gate);
  }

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

  test('a stop while the platform starts to listen stops it once it answers, and keeps the '
      'final result', () async {
    final (started, gate) = await startHeld();
    await SpeechRecognizer.instance.stop();
    expect(SpeechRecognizer.instance.phase, SpeechPhase.transcribing);

    gate.complete();
    await started;
    speech.hear('hello there', isFinal: true);

    expect((speech.stops, speech.cancels), (1, 0));
    expect(heard, ['hello there']);
    expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);
  });

  test('a cancel while the platform starts to listen cancels it once it answers, and nothing '
      'starts before then', () async {
    final (started, gate) = await startHeld();
    await SpeechRecognizer.instance.cancel();
    expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);
    expect(SpeechRecognizer.instance.canStart, isFalse);
    expect(await start(), isFalse);

    gate.complete();
    expect(await started, isFalse);
    expect((speech.listens, speech.cancels), (1, 1));
    expect(SpeechRecognizer.instance.canStart, isTrue);
  });

  testWidgets('a stop with no final result ends after the final timeout, keeping what was heard', (
    tester,
  ) async {
    await start();
    speech.hear('remind me');
    await SpeechRecognizer.instance.stop();

    expect(SpeechRecognizer.instance.phase, SpeechPhase.transcribing);
    await tester.pump(SpeechToText.defaultFinalTimeout + const Duration(seconds: 1));
    expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);
    expect(heard.last, 'remind me');
  });

  test(
    'a permanent error ends the dictation, listening or transcribing, keeping what was heard',
    () async {
      await start();
      speech
        ..hear('first')
        ..error('error_network');
      expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);

      await start();
      speech.hear('second');
      await SpeechRecognizer.instance.stop();
      final transcription = SpeechRecognizer.instance.transcription;
      speech.error('error_network');
      expect(await transcription, isTrue);
      expect(SpeechRecognizer.instance.phase, SpeechPhase.idle);
      expect(heard.toSet(), {'first', 'second'});
    },
  );

  test("the recognizer hears the plugin's status even when the app initialized it first", () async {
    await speech.plugin.initialize(onStatus: (_) {}, onError: (_) {});
    await start();
    speech.status(SpeechToText.notListeningStatus);

    expect(SpeechRecognizer.instance.phase, SpeechPhase.transcribing);
  });
}
