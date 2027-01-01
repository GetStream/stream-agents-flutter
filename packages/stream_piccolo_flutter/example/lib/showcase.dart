import 'dart:convert';
import 'dart:io';

/// The control API of the showcase SFU in `examples/showcase` of GetStream/PiccoloRTC.
class Showcase {
  /// Creates a client of the control API at [controlUrl], such as `http://127.0.0.1:14545`.
  Showcase(String controlUrl) : _control = Uri.parse(controlUrl);

  final Uri _control;
  final _http = HttpClient();

  /// The SFU's root certificate in PEM, to trust in a call.
  Future<String> caPem() async {
    final request = await _http.getUrl(_control.resolve('/ca.der'));
    final response = await request.close();
    final der = await response.fold(<int>[], (bytes, chunk) => bytes..addAll(chunk));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('GET /ca.der answered ${response.statusCode}');
    }
    final body = base64.encode(der).replaceAllMapped(RegExp('.{1,64}'), (line) => '${line[0]}\n');
    return '-----BEGIN CERTIFICATE-----\n$body-----END CERTIFICATE-----\n';
  }

  /// The call, its nodes and who is in it.
  Future<ShowcaseStatus> status() async {
    final request = await _http.getUrl(_control.resolve('/status'));
    final response = await request.close();
    final body = await utf8.decodeStream(response);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('GET /status answered ${response.statusCode}');
    }
    final json = jsonDecode(body) as Map<String, Object?>;
    final nodes = (json['nodes'] as List<Object?>? ?? []).cast<Map<String, Object?>>();
    final sessions = (json['sessions'] as List<Object?>? ?? []).cast<Map<String, Object?>>();
    return ShowcaseStatus(
      callCid: json['call_cid']! as String,
      // The nodes say where they listen. This device reaches them where it reaches the control API.
      nodes: [for (final node in nodes) '${_control.host}:${Uri.parse('//${node['addr']}').port}'],
      sessionIds: [for (final session in sessions) session['session_id']! as String],
    );
  }

  /// Sends a command, such as `/drop`, with [body] as JSON.
  Future<void> post(String path, Map<String, Object?> body) async {
    final request = await _http.postUrl(_control.resolve(path));
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('POST $path answered ${response.statusCode}');
    }
  }

  /// Closes the connections to the control API.
  void close() => _http.close(force: true);
}

/// What the showcase SFU says about itself.
class ShowcaseStatus {
  /// Creates a status.
  const ShowcaseStatus({required this.callCid, required this.nodes, required this.sessionIds});

  /// The call every participant of the showcase joins.
  final String callCid;

  /// The addresses of the SFU nodes.
  final List<String> nodes;

  /// The session ids of the participants.
  final List<String> sessionIds;
}
