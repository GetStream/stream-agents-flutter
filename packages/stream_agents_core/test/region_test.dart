import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:stream_agents_core/src/wire.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:test/test.dart';

const _nearest = 'accelerate.gcp.stream-io-api.com';
const _usEast = 'accelerate-us-east4.gcp.stream-io-api.com';
const _europe = 'https://accelerate-europe-west4.gcp.stream-io-api.com';

/// An app kept in one geography, reached through the hosted router's nearest region: a request
/// refused there with a 403 `wrong_region` is sent once more to the region it names, which every
/// request and socket goes to from then on.
void main() {
  /// A backend on [url] whose requests [router] answers.
  (Backend, HttpWire) app(_HostedRouter router, {Uri? url}) {
    final backend = Backend(url: url, apiKey: 'key', httpClient: router)
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    return (backend, HttpWire(backend, router));
  }

  Future<void> listConfigs(HttpWire wire) =>
      wire.send('GET', '/v1/agents/configs', operation: 'listConfigs');

  Matcher refused([int status = 403, String code = 'wrong_region']) => throwsA(
    isA<RouterException>()
        .having((error) => error.status, 'status', status)
        .having((error) => error.code, 'code', code),
  );

  test('a request refused for the wrong region is sent there once and the region kept', () async {
    final router = _HostedRouter(
      (host) => host == _nearest ? _refusal('https://$_usEast') : _configs(),
    );
    final (backend, wire) = app(router);

    await listConfigs(wire);
    expect(router.asked.map((url) => url.host), [_nearest, _usEast]);
    expect(router.asked[1].path, router.asked[0].path);
    expect(router.asked[1].query, router.asked[0].query);
    expect(router.sent[1].headers, router.sent[0].headers);

    await listConfigs(wire);
    expect(router.asked.last.host, _usEast);
    expect((await backend.socketUri('/v1/agents/sessions/s1/events')).host, _usEast);
  });

  test('a request retried with a new token follows the wrong_region refusal', () async {
    var tries = 0;
    final router = _HostedRouter(
      (host) => switch (tries++) {
        0 => _refusal('', status: 401, code: 'unauthenticated'),
        1 => _refusal('https://$_usEast'),
        _ => _configs(),
      },
    );
    var tokens = 0;
    final backend = Backend(apiKey: 'key', httpClient: router)
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token${tokens++}');
    final wire = HttpWire(backend, router);

    await listConfigs(wire);
    expect(router.asked.map((url) => url.host), [_nearest, _nearest, _usEast]);
    expect(backend.routerUrl, Uri.parse('https://$_usEast'));
  });

  test('a refusal is followed only while the user it was made for is still set', () async {
    for (final (name, change, follows) in [
      ('signed out', (Backend backend) => backend.clearUser(), false),
      (
        'another signed in',
        (Backend backend) =>
            backend.setUser(const StreamUser(id: 'bob'), token: () async => 'bob-token'),
        false,
      ),
      (
        'set again',
        (Backend backend) =>
            backend.setUser(const StreamUser(id: 'ada'), token: () async => 'new-token'),
        true,
      ),
    ]) {
      late final Backend backend;
      final router = _HostedRouter((host) {
        if (host != _nearest) return _configs();
        change(backend);
        return _refusal('https://$_usEast');
      });
      backend = Backend(apiKey: 'key', httpClient: router)
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
      final wire = HttpWire(backend, router);

      if (follows) {
        await listConfigs(wire);
        expect(router.asked.map((url) => url.host), [_nearest, _usEast], reason: name);
        expect(router.sent.last.headers['Authorization'], 'Bearer new-token', reason: name);
      } else {
        await expectLater(listConfigs(wire), refused(), reason: name);
        expect(router.asked.map((url) => url.host), [_nearest], reason: name);
        expect(backend.routerUrl, Backend.defaultUrl, reason: name);
      }
    }
  });

  test('a backend set to a region gets the refusal back', () async {
    final router = _HostedRouter((_) => _refusal('https://$_usEast'));
    final (_, wire) = app(router, url: Backend.regionUrl('europe-west4'));

    await expectLater(listConfigs(wire), refused());
    expect(router.asked, hasLength(1));
  });

  test("only a region's URL is followed", () async {
    for (final named in [
      'https://$_usEast:8443',
      'https://$_usEast/v1',
      'https://user@$_usEast',
      'http://$_usEast',
      'https://$_usEast.example.com',
      'https://accelerate-us-east4.example.com',
      Backend.defaultUrl.toString(),
      '',
    ]) {
      final router = _HostedRouter((_) => _refusal(named));
      final (_, wire) = app(router);

      await expectLater(listConfigs(wire), refused(), reason: named);
      expect(router.asked.map((url) => url.host), [_nearest], reason: named);
    }
  });

  test('no other refusal is followed', () async {
    for (final (status, code) in [(401, 'unauthenticated'), (403, 'forbidden')]) {
      final router = _HostedRouter((_) => _refusal('https://$_usEast', status: status, code: code));
      final (_, wire) = app(router);

      await expectLater(listConfigs(wire), refused(status, code));
      expect(router.asked.every((url) => url.host == _nearest), isTrue);
    }
  });

  test('a second wrong_region is handed back and nothing kept', () async {
    final router = _HostedRouter(
      (host) => _refusal(host == _nearest ? 'https://$_usEast' : _europe),
    );
    final (backend, wire) = app(router);

    await expectLater(listConfigs(wire), refused());
    expect(router.asked.map((url) => url.host), [_nearest, _usEast]);
    expect(backend.routerUrl, Backend.defaultUrl);
  });

  test('a refusal from the kept region is handed back', () async {
    final router = _HostedRouter((_) => _refusal(_europe));
    final (backend, wire) = app(router);
    backend.region = Uri.parse('https://$_usEast');

    await expectLater(listConfigs(wire), refused());
    expect(router.asked.map((url) => url.host), [_usEast]);
    expect(backend.routerUrl, Uri.parse('https://$_usEast'));
  });
}

/// The router's refusal of an app kept in another region, naming it, as `shardhandover.go`
/// writes it.
http.Response _refusal(String named, {int status = 403, String code = 'wrong_region'}) =>
    http.Response(
      jsonEncode({
        'error': {'message': 'refused', 'type': 'permission', 'code': code, 'doc_url': ''},
      }),
      status,
      headers: {'stream-region-url': named, 'content-type': 'application/json'},
    );

http.Response _configs() => http.Response('[]', 200, headers: {'content-type': 'application/json'});

/// The hosted router as a test scripts it: each request answered by its host, with no network.
final class _HostedRouter extends http.BaseClient {
  _HostedRouter(this.answer);

  final http.Response Function(String host) answer;

  /// Each request's URL, in order.
  final asked = <Uri>[];

  /// Each request, in order.
  final sent = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    asked.add(request.url);
    sent.add(request);
    final response = answer(request.url.host);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}
