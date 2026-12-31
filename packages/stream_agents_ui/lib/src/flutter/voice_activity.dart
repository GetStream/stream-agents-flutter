import 'package:flutter/foundation.dart';

/// Whether a voice call uses the microphone, from when it starts connecting until it is left.
///
/// Dictation is off meanwhile, as it would take the microphone from the call. One for the whole
/// app, since the device has one microphone.
@internal
final voiceActivity = VoiceActivity._();

/// The type of [voiceActivity].
@internal
final class VoiceActivity extends ChangeNotifier implements ValueListenable<bool> {
  VoiceActivity._();

  final _calls = <Object>{};

  @override
  bool get value => _calls.isNotEmpty;

  /// Says whether the call of [owner] uses the microphone.
  ///
  /// Kept for each owner, so that one call being left doesn't free the microphone of the next.
  void setLive(Object owner, {required bool isLive}) {
    final before = value;
    isLive ? _calls.add(owner) : _calls.remove(owner);
    if (value != before) notifyListeners();
  }
}
