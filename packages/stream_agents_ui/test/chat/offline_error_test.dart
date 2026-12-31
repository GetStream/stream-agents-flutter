import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

void main() {
  test('a request that could not get through is offline', () {
    expect(isOfflineError(const TransportException('failed host lookup')), isTrue);
  });

  test('a socket whose connection dropped is offline', () {
    expect(isOfflineError(const SocketClosedException(1006, 'connection dropped')), isTrue);
  });

  test('a timeout is offline', () {
    expect(isOfflineError(TimeoutException('timed out')), isTrue);
  });

  for (final message in const [
    'Unable to resolve host "api.example.com"',
    'Failed host lookup: example.com',
    'Network is unreachable',
    'Connection refused',
    'Connection reset by peer',
    'Connection aborted',
    'SocketException: OS Error',
    'No internet connection',
    'Device is offline',
    'Request timed out',
    'could not get through',
  ]) {
    test('an error saying "$message" is offline', () {
      expect(isOfflineError(Exception(message)), isTrue);
    });
  }

  test('no error is not offline', () {
    expect(isOfflineError(null), isFalse);
  });

  test('an answer of the router is not offline, even one that says so', () {
    expect(isOfflineError(const RouterException(503, 'agent offline')), isFalse);
  });

  test('what the agent reports is not offline, even a timeout of its own', () {
    expect(
      isOfflineError(ReportedException(context: 'llm', message: 'llm request timed out')),
      isFalse,
    );
  });

  test('a call that failed is not offline', () {
    expect(isOfflineError(const CallFailedException('join timed out')), isFalse);
  });

  test('a mistake in the setup is not offline', () {
    expect(isOfflineError(const ConfigurationException('no user set')), isFalse);
  });

  test('an error that says nothing of the network is not offline', () {
    expect(isOfflineError(StateError('unexpected internal state')), isFalse);
  });
}
