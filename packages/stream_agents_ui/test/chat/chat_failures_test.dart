import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_chat/stream_chat.dart' as stream;

void main() {
  test('a Stream Chat failure reads as its own message, not its fields', () {
    final refused = stream.StreamWebSocketError.fromStreamError(const {
      'code': 2,
      'message': 'Connect failed with error: "api_key not valid"',
      'StatusCode': 401,
      'more_info': 'https://getstream.io/chat/docs/api_errors_response',
    });

    final reported = reportingFailure(refused);

    expect(reported, isA<TransportException>());
    expect((reported as TransportException).cause, same(refused));
    expect(
      reported.message,
      'could not get through: Connect failed with error: "api_key not valid"',
    );
  });
}
