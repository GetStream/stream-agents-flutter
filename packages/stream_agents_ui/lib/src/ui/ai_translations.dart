import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

import 'translations_for_locale.dart';

/// The texts the chat views draw or read out that the agent didn't write.
///
/// Every such text resolves through an instance of this class: the tooltips of the composer's and
/// a reply's buttons, what the thinking and reasoning rows say, the tool call, approval and
/// sign-in cards, and the offline and error states. One is supplied per locale with an
/// [AITranslationsDelegate] on `MaterialApp.localizationsDelegates`, or pinned over a subtree with
/// an [AITranslationsScope]. Without either, the views fall back to [DefaultAITranslations], in
/// English.
///
/// What the agent or the router wrote, such as a tool's title or an error it reported, is shown as
/// it was written.
///
/// The texts of a voice call come from `stream_agents_voice`'s `VoiceTranslations`.
///
/// **Consider implementing this class**, rather than extending [DefaultAITranslations]:
///
/// ```dart
/// class DutchAITranslations implements AITranslations {
///   const DutchAITranslations();
///
///   @override
///   String get copy => 'Kopiëren';
///
///   // ...and every other text.
/// }
/// ```
///
/// That way a text this package adds later is a compile error that points at something new to
/// translate, instead of English showing up in the app. That compile error is the point, so a
/// release that adds a text is a minor one, not a breaking one, though it breaks such a build.
///
/// **Consider a `const` constructor**, with the class constructed as `const DutchAITranslations()`:
/// a scope compares instances to decide whether to notify, so a new instance on every build
/// rebuilds every view that reads it.
@immutable
abstract class AITranslations {
  /// Creates an [AITranslations].
  const AITranslations();

  /// The translations in force at [context].
  ///
  /// The first of these wins:
  ///
  /// 1. the nearest enclosing [AITranslationsScope];
  /// 2. what an [AITranslationsDelegate] loaded for the app's locale, read through Flutter's
  ///    [Localizations];
  /// 3. [DefaultAITranslations].
  ///
  /// A scope beats the delegate because it is placed by hand around specific widgets. Widgets that
  /// call this rebuild when the app's locale changes or the scope's translations change.
  static AITranslations of(BuildContext context) {
    if (AITranslationsScope.maybeOf(context) case final scoped?) return scoped;
    if (Localizations.of<AITranslations>(context, AITranslations) case final localized?) {
      return localized;
    }
    return const DefaultAITranslations();
  }

  /// What copies a reply's text.
  String get copy;

  /// What copies a code block.
  String get copyCode;

  /// What a copy button reads as once it copied.
  String get copied;

  /// What shares a reply.
  String get share;

  /// What rates a reply as a good one.
  String get goodResponse;

  /// What rates a reply as a bad one.
  String get badResponse;

  /// What asks for a reply again.
  String get regenerate;

  /// What the composer shows while it is empty.
  String get composerPlaceholder;

  /// The title of the conversation before its first message.
  String get emptyTitle;

  /// What the conversation says under [emptyTitle] before its first message.
  String get emptyMessage;

  /// What opening the folded stack of a `SuggestionCardDeck` does, as read out.
  String get showSuggestions;

  /// What the conversation says of a voice call that lasted [time], such as `04:32`.
  String voiceCallEnded(String time);

  /// What the conversation says of a voice call that was hung up before it was joined.
  String get voiceCallCancelled;

  /// What the conversation says of a voice call that could not be joined.
  String get voiceCallFailed;

  /// What adds an attachment to a question.
  String get addAttachment;

  /// The composer's attach menu item that takes a photo with the camera.
  String get camera;

  /// The composer's attach menu item that picks photos from the library.
  String get photos;

  /// What starts dictating a question.
  String get startDictation;

  /// What stops dictating a question.
  String get stopDictation;

  /// What stops dictating a question and throws away what was heard.
  String get cancelDictation;

  /// What the composer shows while the last of a dictation comes in.
  String get transcribing;

  /// What sends a question.
  String get sendMessage;

  /// What stops the reply in flight.
  String get stopGenerating;

  /// What scrolls a conversation to its latest message.
  String get scrollToLatest;

  /// What the indicator reads as while older messages load.
  String get loadingOlderMessages;

  /// What a photo attached to the question being written reads as.
  String get attachedPhoto;

  /// What shows while the agent thinks, before it says how long for.
  String get thinking;

  /// What shows while the agent has been reasoning for [duration].
  String thinkingFor(Duration duration);

  /// What a finished round of reasoning that took [duration] is called.
  String thoughtFor(Duration duration);

  /// What a finished round of reasoning is called when it is not known how long it took.
  String get reasoning;

  /// What opening a round of reasoning does, as read out.
  String get showReasoning;

  /// What closing a round of reasoning does, as read out.
  String get hideReasoning;

  /// What shows while the agent checks outside sources without naming a skill.
  String get checkingSources;

  /// What shows while the agent uses [skills], such as `web_search`, as the agent names them.
  String workingOn(List<String> skills);

  /// What shows while the conversation reconnects.
  String get reconnecting;

  /// What shows under the spinner while a session opens with nothing in it yet.
  String get connecting;

  /// What a tool call without a name is called.
  String get toolCall;

  /// What a tool the agent called is named when the agent gave the call no title, from the tool's
  /// raw [name], such as `get_weather`.
  ///
  /// Return an empty text to show a generic label instead: [toolCall] on a tool call's row,
  /// [approveAction] on an approval card. For names a translation doesn't cover,
  /// `const DefaultAITranslations().toolName(name)` gives them in English words.
  String toolName(String name);

  /// What a running tool call's status reads as.
  String get toolRunning;

  /// What a finished tool call's status reads as.
  String get toolCompleted;

  /// What a failed tool call's status reads as.
  String get toolFailed;

  /// What shows under a tool call that waits for approval, whoever is to give it.
  String get toolAwaitingApproval;

  /// What shows under a tool call that waits for a sign-in, whoever is to sign in, when it says
  /// nothing about itself.
  String get toolAwaitingSignIn;

  /// What a tool call waits for, [waiting], such as [toolAwaitingApproval], with the [seconds]
  /// left.
  String toolSecondsLeft(String waiting, int seconds);

  /// How long a tool call took, or with [running] has been running for, [duration].
  String toolCallDuration(Duration duration, {required bool running});

  /// What tries a failed step again, such as a sign-in.
  String get tryAgain;

  /// What asks the person whether to let a tool run, when the agent gave the request no title.
  String get approveAction;

  /// What lets a tool run.
  String get allow;

  /// What does not let a tool run.
  String get decline;

  /// What an approval reads as once the person let the tool run.
  String get allowed;

  /// What an approval or a sign-in reads as once the person declined it.
  String get declined;

  /// What a tool call reads as once it was cancelled, or the person declined it.
  String get cancelled;

  /// What shows when the person's answer to an approval could not be sent.
  String get approvalNotSent;

  /// What starts signing in to a service without a name.
  String get connect;

  /// What starts signing in to [provider], such as `Gmail`.
  String connectTo(String provider);

  /// What a sign-in reads as once it finished.
  String get connected;

  /// What declines to sign in.
  String get notNow;

  /// What shows when a sign-in did not finish.
  String get signInFailed;

  /// What shows when the page to sign in at has expired.
  String get signInExpired;

  /// The title of the state shown while the device is offline.
  String get offlineTitle;

  /// What to do about being offline.
  String get offlineMessage;

  /// What a failure reads as when the device is offline.
  String get offlineError;

  /// The title of the state shown when the agent cannot be reached.
  String get connectionFailedTitle;

  /// What a failure that has nothing to show reads as.
  String get connectionFailed;

  /// What the agent failing to answer the latest question says.
  String get agentCouldNotAnswer;

  /// What tries again on a failure: sending, loading or connecting.
  String get retry;

  /// What hides a failure that is done with.
  String get dismiss;

  /// What an attachment without a name is called.
  String get attachment;

  /// How many images a message has, under the stack that shows them. Off the web, a screen reader
  /// reads it too, until the stack is first touched or moved.
  String imageCount(int count);

  /// Which of a message's [count] images is in front of their stack, under it. [index] starts at 1.
  String imagePosition(int index, int count);

  /// What a screen reader reads for the image in front of a message's stack of [count]. [index]
  /// starts at 1.
  String imageLabel(int index, int count);

  /// What brings the next image to the front of a message's stack, for a screen reader.
  String get nextImage;

  /// What brings the previous image back to the front of a message's stack, for a screen reader.
  String get previousImage;

  /// That the photos in [names] could not be read, so the message was not sent.
  String photosNotRead(List<String> names);
}

/// The English [AITranslations], which the views use when no other is supplied.
class DefaultAITranslations extends AITranslations {
  /// Creates the English [AITranslations].
  const DefaultAITranslations();

  @override
  String get copy => 'Copy';

  @override
  String get copyCode => 'Copy code';

  @override
  String get copied => 'Copied';

  @override
  String get share => 'Share';

  @override
  String get goodResponse => 'Good response';

  @override
  String get badResponse => 'Bad response';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get composerPlaceholder => 'Ask anything';

  @override
  String get emptyTitle => 'How can I help?';

  @override
  String get emptyMessage => 'Ask anything to start the conversation';

  @override
  String get showSuggestions => 'Show suggestions';

  @override
  String voiceCallEnded(String time) => 'Voice chat · $time';

  @override
  String get voiceCallCancelled => 'Voice chat cancelled';

  @override
  String get voiceCallFailed => 'Voice chat failed';

  @override
  String get addAttachment => 'Add attachments';

  @override
  String get camera => 'Camera';

  @override
  String get photos => 'Photos';

  @override
  String get startDictation => 'Dictate';

  @override
  String get stopDictation => 'Stop dictation';

  @override
  String get cancelDictation => 'Cancel dictation';

  @override
  String get transcribing => 'Transcribing…';

  @override
  String get sendMessage => 'Send';

  @override
  String get stopGenerating => 'Stop generating';

  @override
  String get scrollToLatest => 'Scroll to latest';

  @override
  String get loadingOlderMessages => 'Loading older messages';

  @override
  String get attachedPhoto => 'Attached photo';

  @override
  String get thinking => 'Thinking…';

  @override
  String thinkingFor(Duration duration) => 'Thinking… ${_seconds(duration)}';

  @override
  String thoughtFor(Duration duration) => 'Thought for ${_seconds(duration)}';

  @override
  String get reasoning => 'Thought process';

  @override
  String get showReasoning => "Shows the model's reasoning.";

  @override
  String get hideReasoning => "Hides the model's reasoning.";

  @override
  String get checkingSources => 'Checking sources…';

  @override
  String workingOn(List<String> skills) =>
      'Working on ${skills.map((skill) => skill.replaceAll('_', ' ')).join(' and ')}';

  @override
  String get reconnecting => 'Reconnecting…';

  @override
  String get connecting => 'Connecting…';

  @override
  String get toolCall => 'Tool call';

  /// [name] as English words in sentence case: `get_weather`, `searchPortfolio` and
  /// `fetch-user-profile` read as `Get weather`, `Search portfolio` and `Fetch user profile`.
  @override
  String toolName(String name) {
    final spaced = name
        .replaceAllMapped(_acronymBoundary, (match) => '${match[1]} ${match[2]}')
        .replaceAllMapped(_camelBoundary, (match) => '${match[1]} ${match[2]}')
        .replaceAll(_separators, ' ')
        .trim();
    if (spaced.isEmpty) return '';
    final lowered = spaced.toLowerCase();
    return '${lowered[0].toUpperCase()}${lowered.substring(1)}';
  }

  @override
  String get toolRunning => 'Running';

  @override
  String get toolCompleted => 'Completed';

  @override
  String get toolFailed => "Didn't complete";

  @override
  String get toolAwaitingApproval => 'Waiting for approval';

  @override
  String get toolAwaitingSignIn => 'Waiting for you to sign in';

  @override
  String toolSecondsLeft(String waiting, int seconds) => '$waiting · ${seconds}s left';

  @override
  String toolCallDuration(Duration duration, {required bool running}) =>
      formatToolCallDuration(duration, isRunning: running);

  @override
  String get tryAgain => 'Try again';

  @override
  String get approveAction => 'Approve action';

  @override
  String get allow => 'Allow';

  @override
  String get decline => 'Decline';

  @override
  String get allowed => 'Allowed';

  @override
  String get declined => 'Declined';

  @override
  String get cancelled => 'Cancelled';

  @override
  String get approvalNotSent => "Your answer couldn't be sent. Try again.";

  @override
  String get connect => 'Connect';

  @override
  String connectTo(String provider) => 'Connect $provider';

  @override
  String get connected => 'Connected';

  @override
  String get notNow => 'Not now';

  @override
  String get signInFailed => "Authorization didn't complete. Please try again.";

  @override
  String get signInExpired => 'This sign-in link has expired.';

  @override
  String get offlineTitle => "You're offline";

  @override
  String get offlineMessage => 'Check your internet connection and try again.';

  @override
  String get offlineError => "You're offline. Check your internet connection and try again.";

  @override
  String get connectionFailedTitle => "Couldn't connect";

  @override
  String get connectionFailed => "Couldn't connect to the agent.";

  @override
  String get agentCouldNotAnswer => "The agent couldn't answer.";

  @override
  String get retry => 'Retry';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get attachment => 'Attachment';

  @override
  String imageCount(int count) => count == 1 ? '1 image' : '$count images';

  @override
  String imagePosition(int index, int count) => '$index of $count';

  @override
  String imageLabel(int index, int count) => 'Image $index of $count';

  @override
  String get nextImage => 'Next image';

  @override
  String get previousImage => 'Previous image';

  @override
  String photosNotRead(List<String> names) =>
      'Could not read ${names.join(', ')} as a photo. Send again without it.';

  // Whole seconds, at least one: `3s`, `2m`, `2m 5s`.
  static String _seconds(Duration duration) {
    final total = duration.inSeconds < 1 ? 1 : duration.inSeconds;
    if (total < 60) return '${total}s';
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return seconds == 0 ? '${minutes}m' : '${minutes}m ${seconds}s';
  }
}

/// Pins [translations] for the chat views below it, whatever the locale.
///
/// ```dart
/// AITranslationsScope(
///   translations: const DutchAITranslations(),
///   child: AgentSessionView(controller: controller),
/// )
/// ```
///
/// Translating by locale is the job of an [AITranslationsDelegate] instead. A scope outranks the
/// delegate. It is an [InheritedTheme], so a route the views push, such as a sheet, carries it as
/// it does a `Theme`.
class AITranslationsScope extends InheritedTheme {
  /// Creates an [AITranslationsScope].
  const AITranslationsScope({super.key, required this.translations, required super.child});

  /// The translations for the subtree; a `const` instance, see [AITranslations].
  final AITranslations translations;

  /// The nearest enclosing scope's [translations], or `null` when there is no scope above
  /// [context].
  ///
  /// This reads only the scope. To also fall back to the locale's delegate and then to the English
  /// defaults, consider [AITranslations.of].
  static AITranslations? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AITranslationsScope>()?.translations;
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return AITranslationsScope(translations: translations, child: child);
  }

  @override
  bool updateShouldNotify(AITranslationsScope oldWidget) => oldWidget.translations != translations;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<AITranslations>('translations', translations));
  }
}

/// Supplies [AITranslations] per locale through Flutter's localizations.
///
/// It is registered on `MaterialApp.localizationsDelegates`, with the locales listed in
/// `supportedLocales`:
///
/// ```dart
/// MaterialApp(
///   localizationsDelegates: const [
///     AITranslationsDelegate({'nl': DutchAITranslations()}),
///     GlobalMaterialLocalizations.delegate,
///     GlobalWidgetsLocalizations.delegate,
///   ],
///   supportedLocales: const [Locale('en'), Locale('nl')],
///   home: ...,
/// )
/// ```
///
/// A locale without an entry gets [DefaultAITranslations].
class AITranslationsDelegate extends LocalizationsDelegate<AITranslations> {
  /// Creates an [AITranslationsDelegate] serving [translations].
  const AITranslationsDelegate(this.translations);

  /// The translations to serve, keyed by locale.
  ///
  /// A key equals `Locale.toString()` of an entry of the app's `supportedLocales`, such as
  /// `'pt_BR'`, or that entry's bare language code, such as `'pt'`. A locale with a script takes
  /// the script in its key too, as `Locale.toString()` writes it: `'zh_Hant_TW'`. A key matches in
  /// any case and in the hyphenated BCP-47 form too, so `'pt-BR'` serves `pt_BR`. A debug-only
  /// check rejects a key that is no locale in any form, such as `'en_British'`, rather than
  /// leaving it to fall back to English unexplained.
  final Map<String, AITranslations> translations;

  /// The entry for [locale], or `null`: the exact match if [translations] has one, otherwise the
  /// entry for its language and script, then for its language and country, then for its language
  /// alone.
  ///
  /// So a single `'pt'` entry serves `pt_BR` and `pt_PT`, a `'pt_BR'` entry serves only Brazilian
  /// Portuguese, and a `'zh_Hant'` entry serves `zh_Hant_TW` too. [load] turns the `null` case
  /// into [DefaultAITranslations].
  ///
  /// Throws a [FlutterError] in debug mode if [translations] holds a key that is no locale key in
  /// any form: such a key can never match any locale.
  AITranslations? resolve(Locale locale) =>
      translationsForLocale(translations, locale, delegate: 'AITranslationsDelegate');

  /// Always `true`: a locale without an entry gets the English defaults.
  ///
  /// `WidgetsApp` warns in debug when any `supportedLocales` entry is unsupported by any one
  /// delegate, so claiming only the translated locales would warn in every app that supports more
  /// locales than it has translated this package into. [resolve] tells what is actually
  /// registered.
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AITranslations> load(Locale locale) {
    // Synchronous, so the first frame after a locale change has its texts.
    return SynchronousFuture<AITranslations>(resolve(locale) ?? const DefaultAITranslations());
  }

  @override
  bool shouldReload(AITranslationsDelegate old) => !mapEquals(old.translations, translations);

  @override
  String toString() => 'AITranslationsDelegate(${translations.keys.join(', ')})';
}

// What [DefaultAITranslations.toolName] splits a tool name at.
final _camelBoundary = RegExp('([a-z0-9])([A-Z])');
final _acronymBoundary = RegExp('([A-Z]+)([A-Z][a-z])');
final _separators = RegExp(r'[_\-./\s]+');

// The shape [AITranslationsDelegate.translations]'s keys take: `nl`, `pt_BR`, `zh_Hant`,
// `zh_Hant_TW`, `es_419`. Case counts, since [Locale] never normalizes it.
