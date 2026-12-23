import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core/stream_core.dart';

void main() {
  test('a Stream Chat failure reads as its own message, not its fields', () {
    const refused = StreamApiException(
      message: 'Connect failed with error: "api_key not valid"',
      statusCode: 401,
      moreInfo: 'https://getstream.io/chat/docs/api_errors_response',
    );

    final reported = reportingFailure(refused);

    expect(reported, isA<TransportException>());
    expect((reported as TransportException).cause, same(refused));
    expect(
      reported.message,
      'could not get through: Connect failed with error: "api_key not valid"',
    );
    expect(isChatServerAnswer(refused), isTrue);
  });

  test('a Stream Chat failure is the server answering only when it came back with a status', () {
    expect(
      isChatServerAnswer(const StreamApiException(message: 'not allowed', statusCode: 403)),
      isTrue,
    );
    expect(
      isChatServerAnswer(const StreamApiException(message: 'unavailable', statusCode: 503)),
      isTrue,
    );
    expect(
      isChatServerAnswer(const StreamNetworkException(message: 'Failed host lookup')),
      isFalse,
    );
  });

  test('the app refusing to renew the token is reported as itself, not as being offline', () {
    const refused = RouterException(401, 'session expired');

    final reported = reportingFailure(
      const StreamAuthenticationException(message: 'could not load a token', cause: refused),
    );

    expect(reported, same(refused));
    expect(isOfflineError(reported), isFalse);
  });
}
