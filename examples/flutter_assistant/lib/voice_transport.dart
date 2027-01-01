import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stream_agents_piccolo/register.dart';
import 'package:stream_agents_voice/register.dart';

/// What carries a call's audio: WebRTC, or PiccoloRTC.
///
/// The app has both `stream_agents_voice` and `stream_agents_piccolo`, and Settings chooses
/// between them for the calls started from then on.
enum VoiceTransport {
  webrtc('WebRTC'),
  piccolo('Piccolo');

  const VoiceTransport(this.title);

  final String title;

  /// Whether there is a choice to make: PiccoloRTC has calls on Android and iOS only, and
  /// anywhere else the app stays on WebRTC.
  static bool get isOffered =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// The one chosen in Settings, kept between launches once [load] has run.
  static final ValueNotifier<VoiceTransport> chosen = ValueNotifier(isOffered ? piccolo : webrtc);

  /// Has the calls started from now on go over this one.
  void register() => switch (this) {
    webrtc => streamAgentsVoiceRegister(),
    piccolo => streamAgentsPiccoloRegister(),
  };

  /// Where the chosen one is kept, by its name.
  static const _storageKey = 'voiceTransport';

  /// Reads the one chosen at an earlier launch into [chosen], and keeps each one chosen from now
  /// on. Where there is no choice to make, it does neither.
  ///
  /// One that can't be read leaves the default in place: the app opens all the same.
  static Future<void> load() async {
    if (!isOffered) return;
    try {
      final stored = await SharedPreferencesAsync().getString(_storageKey);
      chosen.value = values.asNameMap()[stored] ?? chosen.value;
    } on Exception catch (error) {
      debugPrint('Reading what carries new calls failed: $error');
    }
    if (_keeping) return;
    _keeping = true;
    chosen.addListener(_save);
  }

  /// Whether [chosen] is saved as it changes, which it is once [load] has run.
  static bool _keeping = false;

  static Future<void> _save() async {
    try {
      await SharedPreferencesAsync().setString(_storageKey, chosen.value.name);
    } on Exception catch (error) {
      debugPrint('Saving what carries new calls failed: $error');
    }
  }
}
