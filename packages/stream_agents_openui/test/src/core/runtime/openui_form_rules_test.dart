import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

const _required = 'This field is required';
const _invalid = 'Invalid format';
const _email = 'Please enter a valid email';
const _url = 'Please enter a valid URL';
const _number = 'Must be a number';

// The error a field holding [value] shows for [rules] when its form is
// submitted, or `null` when the form is sent.
//
// Both come from `$variables`, whose values can be of any type.
Future<String?> _check(WidgetTester tester, Object? value, Object? rules) async {
  final reply = await pumpReply(
    tester,
    '\$value1 = ${jsonEncode(value)}\n\$rules = ${jsonEncode(rules)}\n'
    'root = Stack([Form("f", Buttons([Button("Send", @ToAssistant("Send"))]), '
    r'[FormControl("Field", Input("field", "", "text", $rules, $value1), "No error")])])',
    library: OpenUILibrary.standard,
  );
  await tester.tap(find.text('Send'));
  await tester.pump();
  if (reply.actions.isNotEmpty) return null;
  expect(find.text('No error'), findsNothing);
  return [
    _required,
    'At least one option is required',
    _invalid,
    _email,
    _url,
    _number,
    for (final limit in ['2', '3', '5', '6']) ...[
      'Must be at least $limit',
      'Must be no more than $limit',
      'Must be at least $limit characters',
      'Must be no more than $limit characters',
    ],
  ].singleWhere((message) => find.text(message).evaluate().isNotEmpty);
}

void main() {
  void checks(String behavior, Object? value, Object? rules, String? error) {
    testWidgets(behavior, (tester) async => expect(await _check(tester, value, rules), error));
  }

  group('rules written as an object', () {
    const rules = {'required': true, 'email': false, 'minLength': 3, 'max': null};
    checks('check the ones that are on', '', rules, _required);
    checks('check the ones with a limit', '9', rules, 'Must be at least 3 characters');
    checks('skip the ones that are false or null', '999', rules, null);
  });

  group('rules written as a list of text', () {
    const rules = ['required', 'min:5', 'pattern:^5:?b?'];
    checks('check the first', '', rules, _required);
    checks('keep their arguments', '4', rules, 'Must be at least 5');
    checks('keep an argument with a colon', '6:b', rules, _invalid);
    checks('pass a value they all pass', '5:b', rules, null);
    checks('skip an item that is not text', '', [5, 'required'], _required);
  });

  group('the rule', () {
    checks('required fails an empty value', '', {'required': true}, _required);
    checks(
      'required fails a group of checkboxes with none ticked',
      {'a': false},
      {'required': true},
      'At least one option is required',
    );
    checks('required passes a group of checkboxes with one ticked', {'a': true, 'b': false}, {'required': true}, null);
    checks('email fails text that is not an address', 'a b@c.d', {'email': true}, _email);
    checks('email passes an address', 'a@b.co', {'email': true}, null);
    checks('min fails a value below its limit', '3', {'min': 5}, 'Must be at least 5');
    checks('max fails a value above its limit', 9, {'max': 5}, 'Must be no more than 5');
    checks('min and max pass a value equal to their limits', '5', {'min': 5, 'max': 5}, null);
    checks('minLength fails text shorter than its limit', 'ab', {'minLength': 3}, 'Must be at least 3 characters');
    checks('maxLength fails text longer than its limit', 'abcd', {'maxLength': 3}, 'Must be no more than 3 characters');
    checks('minLength and maxLength pass text of their limits', 'abc', {'minLength': 3, 'maxLength': 3}, null);
    checks('minLength with a fraction is rounded up', 'ab', {'minLength': 2.5}, 'Must be at least 3 characters');
    checks('maxLength with a fraction is rounded down', 'abc', {'maxLength': 2.5}, 'Must be no more than 2 characters');
    checks('minLength with a limit that is no number needs no length', 'ab', {'minLength': 'many'}, null);
    checks('maxLength with an infinite limit is skipped', 'ab', ['maxLength:-Infinity'], null);
    checks('that fails first gives the error', 'a', {'minLength': 2, 'email': true}, 'Must be at least 2 characters');
    checks('of an unknown name is skipped', 'a', {'shout': true}, null);

    for (final empty in [
      null,
      '',
      <Object?>[],
      <String, Object?>{},
      {'value': ''},
    ]) {
      checks('that is not required lets an empty value pass: ${jsonEncode(empty)}', empty, {
        'email': true,
        'minLength': 3,
        'numeric': true,
        'pattern': r'^\d+$',
      }, null);
    }
    for (final empty in [
      null,
      <Object?>[],
      <String, Object?>{},
      {'value': ''},
    ]) {
      checks('required fails ${jsonEncode(empty)}', empty, {'required': true}, _required);
    }
    checks('required passes a field with a value', {'value': 'x'}, {'required': true}, null);
  });

  group('the rule url', () {
    for (final (url, error) in const [
      ('https://openui.com/x', null),
      // A URL needs a scheme, not a host.
      ('mailto:a@b.co', null),
      ('tel:+15550100', null),
      ('urn:isbn:0451450523', null),
      ('file:///tmp/a.txt', null),
      ('note:hello world', null),
      ('openui.com', _url),
      ('/relative/path', _url),
      // A web URL needs a host and no white space.
      ('https://', _url),
      ('http://', _url),
      ('HTTPS://', _url),
      ('https://a b.com', _url),
      ('wss://', _url),
      ('ftp://', _url),
    ]) {
      checks('${error == null ? 'passes' : 'fails'} $url', url, {'url': true}, error);
    }
  });

  group('text checked as a number', () {
    for (final (text, number) in const [
      // The number at the start, after white space.
      ('12abc', 12),
      ('  .5e1x', 5),
      ('0x10', 0),
    ]) {
      checks('is a number: "$text"', text, {'numeric': true}, null);
      checks('is $number: "$text"', text, {'min': number, 'max': number}, null);
    }
    checks('is no number: "abc"', 'abc', {'numeric': true}, _number);
    checks('is no number: " "', ' ', {'numeric': true}, _number);
    checks('may be infinite', '-Infinityx', {'min': 5}, 'Must be at least 5');
    checks('passes min and max when it is no number', 'abc', {'min': 5, 'max': 1}, null);
  });

  group('the rule pattern', () {
    checks('passes a value it finds a match in', 'AB123', {'pattern': r'^[A-Z]{2}\d{3}$'}, null);
    checks('fails a value it finds no match in', 'ab123', {'pattern': r'^[A-Z]{2}\d{3}$'}, _invalid);
    checks('passes any value when it is not text', 'ab', {'pattern': 5}, null);
  });
}
