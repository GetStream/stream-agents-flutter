import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'device_tools.dart';

/// Which Stream app this is, where the token backend is, and who this phone is.
///
/// The agent runs on Stream's hosted router, which the app reaches with the Stream app's API
/// key and a user token its backend signs. There is no sign-in: the backend signs a token for
/// whichever user the phone names, so these constants are the whole configuration.
abstract final class Assistant {
  /// A router of your own to use instead of Stream's hosted one, from
  /// `--dart-define=ROUTER_URL=...`, or null for the hosted router.
  static final Uri? routerUrl = const String.fromEnvironment('ROUTER_URL').isEmpty
      ? null
      : Uri.parse(const String.fromEnvironment('ROUTER_URL'));

  /// The base URL of this app's backend, `go run ./backend`, from `--dart-define=BACKEND_URL=...`.
  ///
  /// A phone holds no secret to sign a Stream token with and may not reach its person's Gmail
  /// connection on the router, so it asks this. It defaults to the phone's own localhost, which
  /// the iOS simulator shares with the Mac and which `adb reverse tcp:8098 tcp:8098` hands on to
  /// it from an Android phone or emulator. To reach the Mac over the network instead, pass its
  /// address, such as `http://192.168.1.20:8098`.
  static final backendUrl = Uri.parse(
    const String.fromEnvironment('BACKEND_URL', defaultValue: 'http://localhost:8098'),
  );

  /// The customer a router of your own stored the agent under, from
  /// `--dart-define=CUSTOMER_ID=...`. Empty for Stream's hosted router, which knows the customer
  /// from the key and the token.
  static const customerId = String.fromEnvironment('CUSTOMER_ID');

  /// The `STREAM_API_KEY` of the Stream app `go run ./configure` stored the agent in, passed as
  /// `--dart-define=STREAM_API_KEY=...`. The conversations' channels and calls are in that app
  /// too.
  static const streamApiKey = String.fromEnvironment('STREAM_API_KEY');

  /// The agent `go run ./configure` stored, by the name in `agent.yaml`.
  static const agentName = 'flutter_assistant';

  /// The scheme the router sends a sign-in back to, once the person has answered the provider
  /// an agent's tool needs, such as Linear or Gmail.
  ///
  /// The router takes an app's own scheme only in reverse domain form.
  static const callbackScheme = 'io.getstream.visionagents.flutterassistant';

  /// Where the sign-ins a conversation asks for go back to, kept with its session.
  static const returnUrl = '$callbackScheme:/connected';

  /// Who this phone is. Every conversation listed is theirs.
  static const userId = 'juno-owner';
  static const userName = 'Alex';

  static final agents = StreamAgents(url: routerUrl, customerId: customerId, apiKey: streamApiKey)
    ..setUser(
      const StreamUser(id: userId, name: userName),
      token: _streamToken,
    );

  /// The agent's conversations: opening one, and listing and searching the ones there were.
  static Sessions get sessions => agents.agent(agentName).sessions;

  /// The tools the agent may call, which run on this phone.
  static final tools = DeviceTools.all;

  /// Asks the backend for a Stream user token, which opens the chat and joins the call.
  static Future<String> _streamToken() async {
    final response = await http
        .post(
          backendUrl.resolve('/stream-token'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'user_id': userId}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('the backend would not mint a Stream token (${response.statusCode})');
    }
    return (jsonDecode(response.body) as Map<String, Object?>)['token']! as String;
  }
}
