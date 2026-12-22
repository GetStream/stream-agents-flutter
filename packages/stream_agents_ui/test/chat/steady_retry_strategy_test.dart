import 'package:stream_agents_ui/src/chat/chat_connection.dart';
import 'package:test/test.dart';

void main() {
  group('SteadyRetryStrategy', () {
    // Stream closing a socket right after it opens is one more failure, so the waits grow; a
    // socket that stayed open starts them over.
    test('the waits start over only once a socket stayed open for 10 s', () {
      var now = Duration.zero;
      final retries = SteadyRetryStrategy(elapsed: () => now);

      retries.incrementConsecutiveFailures();
      retries.resetConsecutiveFailures();
      now += const Duration(seconds: 2);
      retries.getNextRetryDelay();
      expect(retries.consecutiveFailuresCount, 1);

      retries.resetConsecutiveFailures();
      now += const Duration(seconds: 12);
      retries.getNextRetryDelay();
      expect(retries.consecutiveFailuresCount, 0);
    });
  });
}
