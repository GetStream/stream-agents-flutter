// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

void main() {
  test('text is the title of an option made without one', () {
    const option = ChatOption(id: 'think_harder', text: 'Think harder');

    expect(option.title, 'Think harder');
    expect(option.text, 'Think harder');
  });
}
