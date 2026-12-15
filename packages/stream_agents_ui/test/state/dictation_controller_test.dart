import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_speech.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSpeech speech;

  setUp(() => speech = installFakeSpeech());

  test('error_permission reads as a refused permission', () async {
    final dictation = DictationController(composer: MessageComposerController());
    addTearDown(dictation.dispose);
    await dictation.start();
    speech.error('error_permission');

    expect(dictation.status, DictationStatus.permissionDenied);
  });

  test('requestPermission tells a refusal from a missing recognizer', () async {
    expect(await DictationController.requestPermission(), DictationStatus.idle);

    installFakeSpeech()
      ..initResult = false
      ..permission = false;
    expect(await DictationController.requestPermission(), DictationStatus.permissionDenied);

    installFakeSpeech()
      ..initResult = false
      ..permission = true;
    expect(await DictationController.requestPermission(), DictationStatus.unavailable);
  });
}
