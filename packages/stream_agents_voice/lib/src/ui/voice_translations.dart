import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';

/// The texts the voice views draw or read out that the agent didn't write.
///
/// Every such text resolves through an instance of this class: the header, the tooltips of the
/// call's controls, what the captions' band says while nobody talks and the camera preview. One
/// is supplied per locale with a [VoiceTranslationsDelegate] on
/// `MaterialApp.localizationsDelegates`, or pinned over a subtree with a [VoiceTranslationsScope].
/// Without either, the views fall back to [DefaultVoiceTranslations], in English.
///
/// What the agent wrote, such as a caption or a tool's title, is shown as it was written. The texts
/// the voice views share with the chat, such as a tool approval's Allow button, come from
/// `stream_agents_ui`'s `AITranslations`. The label of the close button that
/// `VoiceControls.onClose` adds comes from Flutter's `MaterialLocalizations`.
///
/// **Consider implementing this class**, rather than extending [DefaultVoiceTranslations]:
///
/// ```dart
/// class DutchVoiceTranslations implements VoiceTranslations {
///   const DutchVoiceTranslations();
///
///   @override
///   String get mute => 'Dempen';
///
///   // ...and every other text.
/// }
/// ```
///
/// That way a text this package adds later is a compile error that points at something new to
/// translate, instead of English showing up in the app. That compile error is the point, so a
/// release that adds a text is a minor one, not a breaking one, though it breaks such a build.
///
/// **Consider a `const` constructor**, with the class constructed as
/// `const DutchVoiceTranslations()`: a scope compares instances to decide whether to notify, so a
/// new instance on every build rebuilds every view that reads it.
@immutable
abstract class VoiceTranslations {
  /// Creates a [VoiceTranslations].
  const VoiceTranslations();

  /// The translations in force at [context].
  ///
  /// The first of these wins:
  ///
  /// 1. the nearest enclosing [VoiceTranslationsScope];
  /// 2. what a [VoiceTranslationsDelegate] loaded for the app's locale, read through Flutter's
  ///    [Localizations];
  /// 3. [DefaultVoiceTranslations].
  ///
  /// A scope beats the delegate because it is placed by hand around specific widgets. Widgets that
  /// call this rebuild when the app's locale changes or the scope's translations change.
  static VoiceTranslations of(BuildContext context) {
    if (VoiceTranslationsScope.maybeOf(context) case final scoped?) return scoped;
    if (Localizations.of<VoiceTranslations>(context, VoiceTranslations) case final localized?) {
      return localized;
    }
    return const DefaultVoiceTranslations();
  }

  /// Who the call is with, at the top of the voice view, when the app names nobody.
  String get assistant;

  /// What shows under who the call is with, while no call is on.
  String get voiceChat;

  /// What shows under who the call is with, once the call has lasted [time], such as `00:42`.
  String voiceChatLasting(String time);

  /// What starts a call.
  String get talk;

  /// What mutes the microphone.
  String get mute;

  /// What unmutes the microphone.
  String get unmute;

  /// What turns the camera on.
  String get turnCameraOn;

  /// What turns the camera off.
  String get turnCameraOff;

  /// What switches between the front and back camera.
  String get switchCamera;

  /// What opens the chat, while the call goes on.
  String get openChat;

  /// What says that the agent put something in the chat that waits for the person.
  String get waitingInChat;

  /// What ends the call.
  String get hangUp;

  /// What tries starting the call again.
  String get retry;

  /// What shows when the app may not use the microphone.
  String get microphonePermissionRequired;

  /// What shows when the call failed because the device is offline.
  String get offline;

  /// What shows when the agent's speech recognition failed.
  String get speechRecognitionFailed;

  /// What shows when the agent's model failed.
  String get modelFailed;

  /// What shows when the agent's voice synthesis failed.
  String get voiceSynthesisFailed;

  /// What shows when another part of the agent failed.
  String get agentFailed;

  /// What shows when the agent refused what was said as a possible prompt injection.
  String get inputRefused;

  /// What shows when the agent got too many requests and asks to wait.
  String get tooManyRequests;

  /// What does not let a tool run, when its question doesn't say it in its own words.
  String get dontAllow;

  /// What shows under a tool's question that the agent asked aloud, for the person to answer.
  String get sayYesOrNo;

  /// What the camera's own preview reads as.
  String get cameraPreview;

  /// Who a caption the person said is from.
  String get you;

  /// Who a caption the agent said is from.
  String get agent;

  /// What the visualizer reads as.
  String get voiceAgent;

  /// The status while the call connects.
  String get connecting;

  /// The status while the agent waits on the call.
  String get ready;

  /// The status while the agent listens.
  String get listening;

  /// The status while the agent thinks.
  String get thinking;

  /// The status while the agent speaks.
  String get speaking;

  /// The status while the agent uses [skills], such as `web_search`, as the agent names them.
  String workingOn(List<String> skills);

  /// What the header and the captions' band say while the call connects.
  String get callConnecting;

  /// What the captions' band says while the agent hears the person and nothing is captioned yet.
  String get callListening;

  /// What the captions' band says while the agent works on its answer.
  String get callThinking;

  /// What the captions' band says while the agent uses [skills], such as `web_search`, as the
  /// agent names them.
  String callWorkingOn(List<String> skills);

  /// What the captions' band says while the microphone is off and nothing is captioned.
  String get youAreMuted;

  /// What the bar over the chat says while a call goes on.
  String get inVoiceCall;

  /// What the bar over the chat says once the call has lasted [time], such as `00:42`, while the
  /// microphone is off.
  String mutedLasting(String time);

  /// What a tap on the bar over the chat does.
  String get returnToCall;
}

/// The English [VoiceTranslations], which the views use when no other is supplied.
class DefaultVoiceTranslations extends VoiceTranslations {
  /// Creates the English [VoiceTranslations].
  const DefaultVoiceTranslations();

  @override
  String get assistant => 'Assistant';

  @override
  String get voiceChat => 'Voice chat';

  @override
  String voiceChatLasting(String time) => 'Voice chat · $time';

  @override
  String get talk => 'Talk';

  @override
  String get mute => 'Mute';

  @override
  String get unmute => 'Unmute';

  @override
  String get turnCameraOn => 'Turn camera on';

  @override
  String get turnCameraOff => 'Turn camera off';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get openChat => 'Open chat';

  @override
  String get waitingInChat => "I've put something in the chat";

  @override
  String get hangUp => 'Hang up';

  @override
  String get retry => 'Retry';

  @override
  String get microphonePermissionRequired =>
      'Microphone permission is required to talk to the agent.';

  @override
  String get offline => "You're offline. Check your internet connection and try again.";

  @override
  String get speechRecognitionFailed =>
      "Couldn't hear you right now: speech recognition isn't working.";

  @override
  String get modelFailed => "Couldn't answer right now: the AI model isn't working.";

  @override
  String get voiceSynthesisFailed => "Couldn't speak right now: voice synthesis isn't working.";

  @override
  String get agentFailed => "Something went wrong on the agent's side.";

  @override
  String get inputRefused => 'Your message was refused. Try saying it differently.';

  @override
  String get tooManyRequests => 'Too many requests. Try again in a moment.';

  @override
  String get dontAllow => "Don't Allow";

  @override
  String get sayYesOrNo => 'Say yes or no';

  @override
  String get cameraPreview => 'Camera preview';

  @override
  String get you => 'You';

  @override
  String get agent => 'Agent';

  @override
  String get voiceAgent => 'Voice agent';

  @override
  String get connecting => 'Connecting';

  @override
  String get ready => 'Ready';

  @override
  String get listening => 'Listening';

  @override
  String get thinking => 'Thinking';

  @override
  String get speaking => 'Speaking';

  @override
  String workingOn(List<String> skills) =>
      'Working on ${skills.map((skill) => skill.replaceAll('_', ' ')).join(' and ')}';

  @override
  String get callConnecting => 'Connecting...';

  @override
  String get callListening => 'Listening...';

  @override
  String get callThinking => 'Thinking...';

  @override
  String callWorkingOn(List<String> skills) => '${workingOn(skills)}...';

  @override
  String get youAreMuted => "You're muted";

  @override
  String get inVoiceCall => 'In voice call';

  @override
  String mutedLasting(String time) => 'Muted · $time';

  @override
  String get returnToCall => 'Return to call';
}

/// What [failure] reads as on a call, in [translations].
///
/// A failure the agent reported says what the person can do about it when its
/// [ReportedException.code] tells: say it differently after a `prompt_injection`, wait after
/// `rate_limited`, `user_limit_reached` or `concurrency_limited`. Otherwise it says which part of
/// the agent failed, such as its speech recognition ([ReportedException.context]), rather than the
/// agent's own words. The router refusing with a 429 ([RouterException.status]) says to wait too.
/// Being offline says so. Any other failure shows its [AgentsException.message].
///
/// `VoiceController` logs each report whole, and it stays on `VoiceController.failure` for
/// `VoiceView.errorBuilder`, for an app that tells other codes apart.
String voiceFailureMessage(AgentsException failure, VoiceTranslations translations) {
  if (isOfflineError(failure)) return translations.offline;
  return switch (failure) {
    ReportedException(code: 'prompt_injection') => translations.inputRefused,
    ReportedException(code: 'rate_limited' || 'user_limit_reached' || 'concurrency_limited') =>
      translations.tooManyRequests,
    RouterException(status: 429) => translations.tooManyRequests,
    ReportedException(context: 'stt') => translations.speechRecognitionFailed,
    ReportedException(context: 'llm' || 'sts') => translations.modelFailed,
    ReportedException(context: 'tts') => translations.voiceSynthesisFailed,
    ReportedException() => translations.agentFailed,
    _ => failure.message,
  };
}

/// What [presence] reads as beneath the visualizer, in [translations]: empty while this device
/// [isJoined] no call, as before it starts, and once the call [VoicePresence.isOver].
String voiceStatusLabel(
  VoicePresence presence,
  VoiceTranslations translations, {
  required bool isJoined,
}) => switch (presence.agentState) {
  VoiceAgentState.idle => isJoined && !presence.isOver ? translations.ready : '',
  VoiceAgentState.connecting => translations.connecting,
  VoiceAgentState.listening => translations.listening,
  VoiceAgentState.speaking => translations.speaking,
  VoiceAgentState.thinking =>
    presence.activeSkills.isEmpty
        ? translations.thinking
        : translations.workingOn(presence.activeSkills),
};

/// Pins [translations] for the voice views below it, whatever the locale.
///
/// ```dart
/// VoiceTranslationsScope(
///   translations: const DutchVoiceTranslations(),
///   child: VoiceView(voice: voice),
/// )
/// ```
///
/// Translating by locale is the job of an [VoiceTranslationsDelegate] instead. A scope outranks the
/// delegate. It is an [InheritedTheme], so a route the views push, such as a sheet, carries it as
/// it does a `Theme`.
class VoiceTranslationsScope extends InheritedTheme {
  /// Creates an [VoiceTranslationsScope].
  const VoiceTranslationsScope({super.key, required this.translations, required super.child});

  /// The translations for the subtree; a `const` instance, see [VoiceTranslations].
  final VoiceTranslations translations;

  /// The nearest enclosing scope's [translations], or `null` when there is no scope above
  /// [context].
  ///
  /// This reads only the scope. To also fall back to the locale's delegate and then to the English
  /// defaults, consider [VoiceTranslations.of].
  static VoiceTranslations? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<VoiceTranslationsScope>()?.translations;
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return VoiceTranslationsScope(translations: translations, child: child);
  }

  @override
  bool updateShouldNotify(VoiceTranslationsScope oldWidget) =>
      oldWidget.translations != translations;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<VoiceTranslations>('translations', translations));
  }
}

/// Supplies [VoiceTranslations] per locale through Flutter's localizations.
///
/// It is registered on `MaterialApp.localizationsDelegates`, with the locales listed in
/// `supportedLocales`:
///
/// ```dart
/// MaterialApp(
///   localizationsDelegates: const [
///     VoiceTranslationsDelegate({'nl': DutchVoiceTranslations()}),
///     GlobalMaterialLocalizations.delegate,
///     GlobalWidgetsLocalizations.delegate,
///   ],
///   supportedLocales: const [Locale('en'), Locale('nl')],
///   home: ...,
/// )
/// ```
///
/// A locale without an entry gets [DefaultVoiceTranslations].
class VoiceTranslationsDelegate extends LocalizationsDelegate<VoiceTranslations> {
  /// Creates an [VoiceTranslationsDelegate] serving [translations].
  const VoiceTranslationsDelegate(this.translations);

  /// The translations to serve, keyed by locale.
  ///
  /// A key equals `Locale.toString()` of an entry of the app's `supportedLocales`, such as
  /// `'pt_BR'`, or that entry's bare language code, such as `'pt'`. A locale with a script takes
  /// the script in its key too, as `Locale.toString()` writes it: `'zh_Hant_TW'`. A key matches in
  /// any case and in the hyphenated BCP-47 form too, so `'pt-BR'` serves `pt_BR`. A debug-only
  /// check rejects a key that is no locale in any form, such as `'en_British'`, rather than
  /// leaving it to fall back to English unexplained.
  final Map<String, VoiceTranslations> translations;

  /// The entry for [locale], or `null`: the exact match if [translations] has one, otherwise the
  /// entry for its language and script, then for its language and country, then for its language
  /// alone.
  ///
  /// So a single `'pt'` entry serves `pt_BR` and `pt_PT`, a `'pt_BR'` entry serves only Brazilian
  /// Portuguese, and a `'zh_Hant'` entry serves `zh_Hant_TW` too. [load] turns the `null` case
  /// into [DefaultVoiceTranslations].
  ///
  /// Throws a [FlutterError] in debug mode if [translations] holds a key that is no locale key in
  /// any form: such a key can never match any locale.
  VoiceTranslations? resolve(Locale locale) =>
      translationsForLocale(translations, locale, delegate: 'VoiceTranslationsDelegate');

  /// Always `true`: a locale without an entry gets the English defaults.
  ///
  /// `WidgetsApp` warns in debug when any `supportedLocales` entry is unsupported by any one
  /// delegate, so claiming only the translated locales would warn in every app that supports more
  /// locales than it has translated this package into. [resolve] tells what is actually
  /// registered.
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<VoiceTranslations> load(Locale locale) {
    // Synchronous, so the first frame after a locale change has its texts.
    return SynchronousFuture<VoiceTranslations>(
      resolve(locale) ?? const DefaultVoiceTranslations(),
    );
  }

  @override
  bool shouldReload(VoiceTranslationsDelegate old) => !mapEquals(old.translations, translations);

  @override
  String toString() => 'VoiceTranslationsDelegate(${translations.keys.join(', ')})';
}

// The shape [VoiceTranslationsDelegate.translations]'s keys take: `nl`, `pt_BR`, `zh_Hant`,
// `zh_Hant_TW`, `es_419`. Case counts, since [Locale] never normalizes it.
