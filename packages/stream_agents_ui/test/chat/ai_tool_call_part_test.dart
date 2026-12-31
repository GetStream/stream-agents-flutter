import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

void main() {
  for (final (milliseconds, text) in const [
    (42, '0.0s'),
    (400, '0.4s'),
    (2750, '2.7s'),
    (64000, '1m 04s'),
  ]) {
    test('a call running for $milliseconds ms reads "$text"', () {
      expect(formatToolCallDuration(Duration(milliseconds: milliseconds), isRunning: true), text);
    });
  }

  for (final (milliseconds, text) in const [
    (-5, '0ms'),
    (42, '42ms'),
    (99, '99ms'),
    (100, '0.1s'),
    (2500, '2.5s'),
    (59960, '1m 00s'),
    (64000, '1m 04s'),
  ]) {
    test('a call that took $milliseconds ms reads "$text"', () {
      expect(formatToolCallDuration(Duration(milliseconds: milliseconds)), text);
    });
  }

  test('a running call has no title of its own', () {
    expect(_running.displayTitleText, isNull);
  });

  test('the progress of a running call reads without the spaces around it', () {
    expect(_running.copyWith(progress: ' Fetching… ').progressText, 'Fetching…');
  });

  test('a progress of only spaces reads as none', () {
    expect(_running.copyWith(progress: '  ').progressText, isNull);
  });

  test('calls that differ in progress are not equal', () {
    expect(_running.copyWith(progress: 'Fetching…'), isNot(_running));
  });

  test('calls with the same values are equal', () {
    expect(_completed(), _completed());
    expect(_completed().hashCode, _completed().hashCode);
  });

  for (final status in const [
    AIToolCallStatus.running,
    AIToolCallStatus.awaitingApproval,
    AIToolCallStatus.awaitingAuthorization,
    AIToolCallStatus.awaitingClient,
  ]) {
    test('a call that is $status is running', () {
      expect(_running.copyWith(status: status).isRunning, isTrue);
    });
  }

  test('a completed call is not running', () {
    expect(_completed().isRunning, isFalse);
  });

  test('a running call has run at least as long as the router says', () {
    final now = _startedAt.add(const Duration(milliseconds: 200));

    expect(_running.elapsedAt(now), const Duration(milliseconds: 500));
  });

  test('a running call goes on counting past what the router says', () {
    final now = _startedAt.add(const Duration(milliseconds: 1400));

    expect(_running.elapsedAt(now), const Duration(milliseconds: 1400));
  });

  test('a completed call no longer counts', () {
    final now = _startedAt.add(const Duration(seconds: 30));

    expect(_completed().elapsedAt(now), const Duration(milliseconds: 650));
  });

  test('AIToolCallStatus says whether a call is under way or over', () {
    for (final status in [
      AIToolCallStatus.running,
      AIToolCallStatus.awaitingApproval,
      AIToolCallStatus.awaitingAuthorization,
      AIToolCallStatus.awaitingClient,
      const AIToolCallStatus('a_later_status'),
    ]) {
      expect((status.isRunning, status.isFinished), (true, false), reason: status);
    }
    for (final status in [
      AIToolCallStatus.completed,
      AIToolCallStatus.failed,
      AIToolCallStatus.cancelled,
    ]) {
      expect((status.isRunning, status.isFinished), (false, true), reason: status);
    }
  });
}

final _startedAt = DateTime.utc(2026, 1, 1, 12);

final _running = AIToolCallPart(
  id: 'c1',
  name: 'get_weather',
  startedAt: _startedAt,
  durationMs: 500,
);

AIToolCallPart _completed() => AIToolCallPart(
  id: 'c1',
  name: 'get_weather',
  displayTitle: 'Checking forecast',
  status: AIToolCallStatus.completed,
  summary: 'Sunny, 22C',
  startedAt: _startedAt,
  durationMs: 650,
);
