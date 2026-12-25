import 'dart:async';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:protobuf/protobuf.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'proto/models/models.pb.dart' as sfu_models;
import 'proto/signal_rpc/signal.pb.dart' as sfu;

/// The SFU answered a request, and refused it.
final class SfuRefused implements Exception {
  /// Creates a refusal holding [error].
  const SfuRefused(this.error);

  /// What the SFU said.
  final sfu_models.Error error;

  @override
  String toString() => error.message;
}

/// The SFU's signal service: Twirp over HTTP, protobuf both ways.
final class SfuSignalClient {
  /// Creates a client of the service at [baseUrl], authorized with [sfuToken].
  SfuSignalClient({required this.baseUrl, required this.sfuToken, required this._client});

  /// The service's address, from the coordinator's answer.
  final String baseUrl;

  /// The SFU's own token for this device.
  final String sfuToken;

  final http.Client _client;

  static const _rpcTimeout = Duration(seconds: 10);
  static const _rpcMaxAttempts = 3;

  /// Offers what this device sends. The answer holds the SFU's session description.
  Future<sfu.SetPublisherResponse> setPublisher(sfu.SetPublisherRequest request) => _call(
    'SetPublisher',
    request,
    sfu.SetPublisherResponse.fromBuffer,
    (response) => response.hasError() ? response.error : null,
  );

  /// Answers the SFU's offer of what it forwards.
  Future<void> sendAnswer(sfu.SendAnswerRequest request) => _call<sfu.SendAnswerResponse>(
    'SendAnswer',
    request,
    sfu.SendAnswerResponse.fromBuffer,
    (response) => response.hasError() ? response.error : null,
  );

  /// Sends a network path this device can be reached on.
  Future<void> iceTrickle(sfu_models.ICETrickle request) => _call<sfu.ICETrickleResponse>(
    'IceTrickle',
    request,
    sfu.ICETrickleResponse.fromBuffer,
    (response) => response.hasError() ? response.error : null,
  );

  /// Asks the SFU to offer a peer connection again, over a new network path.
  Future<void> restartIce(sfu.ICERestartRequest request) => _call<sfu.ICERestartResponse>(
    'IceRestart',
    request,
    sfu.ICERestartResponse.fromBuffer,
    (response) => response.hasError() ? response.error : null,
  );

  /// Says whether the microphone is muted.
  Future<void> updateMuteStates(sfu.UpdateMuteStatesRequest request) =>
      _call<sfu.UpdateMuteStatesResponse>(
        'UpdateMuteStates',
        request,
        sfu.UpdateMuteStatesResponse.fromBuffer,
        (response) => response.hasError() ? response.error : null,
      );

  /// Sends [request] until it is answered, or [_rpcMaxAttempts] attempts are over. An error the SFU
  /// says not to retry is thrown at once.
  Future<T> _call<T extends GeneratedMessage>(
    String method,
    GeneratedMessage request,
    T Function(List<int> bytes) decode,
    sfu_models.Error? Function(T response) errorOf,
  ) async {
    final url = Uri.parse('$baseUrl/stream.video.sfu.signal.SignalServer/$method');
    final body = request.writeToBuffer();
    late Exception lastError;
    for (var attempt = 0; attempt < _rpcMaxAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(retryBackoff(attempt));
      }
      try {
        final response = await _client
            .post(
              url,
              headers: {
                'Content-Type': 'application/protobuf',
                'Authorization': 'Bearer $sfuToken',
                'X-Stream-Client': streamClient,
                'x-client-request-id': randomUuid(),
              },
              body: body,
            )
            .timeout(_rpcTimeout);
        if (response.statusCode != 200) {
          lastError = CallFailedException('the SFU answered $method with ${response.statusCode}');
          continue;
        }
        final decoded = decode(response.bodyBytes);
        final error = errorOf(decoded);
        if (error == null) {
          return decoded;
        }
        lastError = SfuRefused(error);
        if (!error.shouldRetry) {
          break;
        }
      } on Exception catch (error) {
        lastError = TransportException(error);
      }
    }
    throw lastError;
  }
}

final _random = Random.secure();

/// A new random id (a version 4 UUID).
String randomUuid() {
  final bytes = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// How long to wait before the attempt after [attempt] failures, which is not at all after none.
Duration retryBackoff(int attempt) {
  if (attempt == 0) {
    return Duration.zero;
  }
  const maxBackoff = Duration(seconds: 3);
  final jitter = Duration(milliseconds: _random.nextInt(500));
  final calculated = const Duration(milliseconds: 200) * attempt + jitter;
  return calculated < maxBackoff ? calculated : maxBackoff;
}
