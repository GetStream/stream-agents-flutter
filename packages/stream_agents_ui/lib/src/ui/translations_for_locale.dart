import 'package:flutter/widgets.dart';

/// The entry of [translations] for [locale], or `null`: the exact match, otherwise the entry for
/// its language and script, then for its language and country, then for its language alone.
///
/// A key matches in any case and with `-` for `_`, so `'pt-BR'` and `'pt_br'` serve `pt_BR` as
/// `'pt_BR'` does. Throws a [FlutterError] in debug mode, naming [delegate], when a key is not a
/// locale key in any form, such as `'en_British'`: it can never match.
T? translationsForLocale<T>(
  Map<String, T> translations,
  Locale locale, {
  required String delegate,
}) {
  assert(() {
    for (final key in translations.keys) {
      if (!_localeKey.hasMatch(_normal(key))) {
        throw FlutterError(
          "$delegate was given the key '$key', which is not a locale key.\n"
          "Keys take Locale.toString()'s form, such as 'nl', 'pt_BR' and 'zh_Hant_TW'.",
        );
      }
    }
    return true;
  }(), '$delegate keys must be locale keys.');
  final byKey = {for (final MapEntry(:key, :value) in translations.entries) _normal(key): value};
  T? entry(String key) => byKey[_normal(key)];

  if (entry(locale.toString()) case final exact?) return exact;
  if (locale.scriptCode case final script?) {
    if (entry('${locale.languageCode}_$script') case final scripted?) return scripted;
  }
  if (locale.countryCode case final country?) {
    if (entry('${locale.languageCode}_$country') case final regional?) return regional;
  }
  return entry(locale.languageCode);
}

String _normal(String key) => key.replaceAll('-', '_').toLowerCase();

final _localeKey = RegExp(r'^[a-z]{2,8}(_[a-z]{4})?(_([a-z]{2}|\d{3}))?$');
