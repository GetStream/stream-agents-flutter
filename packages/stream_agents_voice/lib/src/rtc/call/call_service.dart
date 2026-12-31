import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps calls going while the app is in the background.
///
/// Android silences the microphone of an app in the background a few seconds after it left the
/// screen, unless it runs a foreground service, whose notification says that it listens. There is
/// one for all calls. The other platforms need none.
final class CallService {
  CallService._() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'appClosed') {
        for (final onAppClosed in [..._calls.values]) {
          onAppClosed();
        }
      }
    });
  }

  /// The service of this app.
  static final instance = CallService._();

  /// What the platform's part is asked through.
  @visibleForTesting
  static const channel = MethodChannel('io.getstream.agents.voice/call_service');

  /// The calls it runs for, and what each does when the app is swiped away.
  final _calls = <Object, void Function()>{};

  /// Runs the service for [call] too. Android refuses to start one while the microphone is not
  /// allowed or the app is not on the screen, so it can be asked for again when that may be over.
  void hold(Object call, {required void Function() onAppClosed}) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _calls[call] = onAppClosed;
    _ask('start');
  }

  /// Stops the service unless another call still needs it.
  void release(Object call) {
    if (_calls.remove(call) != null && _calls.isEmpty) {
      _ask('stop');
    }
  }

  // The platform's part logs why it could not start, and the call goes on either way.
  void _ask(String method) => channel.invokeMethod<void>(method).ignore();
}
