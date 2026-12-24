import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:http/http.dart' as http;
import 'package:stream_agents_voice/stream_agents_voice.dart';

/// Where the router is, where this app's own backend is, and the tools it answers itself.
///
/// The agent runs on Stream's hosted router, which the app reaches with the Stream app's API
/// key and a user token its backend signs. There is no sign-in: the backend signs a token for
/// whichever user the device names, so these constants are the whole configuration.
abstract final class Demo {
  /// A router of your own to use instead of Stream's hosted one, from
  /// `--dart-define=ROUTER_URL=...`, or null for the hosted router.
  static final Uri? routerUrl =
      const String.fromEnvironment('ROUTER_URL').isEmpty
      ? null
      : Uri.parse(const String.fromEnvironment('ROUTER_URL'));

  /// The base URL of this app's backend, `go run ./backend`, from `--dart-define=BACKEND_URL`.
  ///
  /// It signs the Stream token this device connects with, since a device holds no secret to
  /// sign one with. It defaults to port 8099 on the Mac running the simulator or emulator: the
  /// iOS simulator reaches the Mac as localhost and the Android emulator as 10.0.2.2. On a
  /// device, pass the Mac's address on the network, such as `http://192.168.1.20:8099`.
  static final backendUrl = Uri.parse(
    const String.fromEnvironment('BACKEND_URL').isNotEmpty
        ? const String.fromEnvironment('BACKEND_URL')
        : 'http://$_localhost:8099',
  );

  static String get _localhost => Platform.isAndroid ? '10.0.2.2' : 'localhost';

  /// The customer a router of your own stored the agent under, from
  /// `--dart-define=CUSTOMER_ID=...`. Empty for Stream's hosted router, which knows the customer
  /// from the key and the token.
  static const customerId = String.fromEnvironment('CUSTOMER_ID');

  /// The `STREAM_API_KEY` of the Stream app `go run ./configure` stored the agent in, passed as
  /// `--dart-define=STREAM_API_KEY=...`: the chat channel and the call are in that app too.
  static const streamApiKey = String.fromEnvironment('STREAM_API_KEY');

  /// The agent `go run ./configure` stored, by the name in `agent.yaml`.
  static const agentName = 'flutter_demo';

  /// The user this device talks as, to whom a call waiting for approval is addressed.
  static const userId = 'demo-caller';

  static final agents = StreamAgents(
    url: routerUrl,
    customerId: customerId,
    apiKey: streamApiKey,
    user: const StreamUser(id: userId, name: 'Demo caller'),
    token: _streamToken,
  );

  // Asks the backend for a Stream user token, which the chat and the call connect with.
  static Future<String> _streamToken() async {
    final url = backendUrl.resolve('/stream-token');
    final http.Response response;
    try {
      response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'user_id': userId}),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw http.ClientException(
        'the backend did not answer in time: is `go run ./backend` in examples/flutter_demo '
        'running?',
        url,
      );
    }
    if (response.statusCode != 200) {
      throw http.ClientException(
        'the backend would not mint a Stream token (${response.statusCode}): is '
        '`go run ./backend` in examples/flutter_demo running?',
        url,
      );
    }
    Object? answer;
    try {
      answer = jsonDecode(response.body);
    } on FormatException {
      // Not JSON at all, which is no token either.
    }
    if (answer case {'token': final String token}) return token;
    throw http.ClientException(
      'the backend answered without a Stream token',
      url,
    );
  }

  /// The tools the agent may call, which run on this phone.
  static final tools = [_lookupOrder, _issueRefund];

  // Orders the agent can look up. Their data never leaves the phone: the agent asks, and
  // only sees the answer.
  static const _orders = {
    'A-1042':
        '2 Larkspur wool throws, 78.00, paid by card ending 4242, delivered on 14 August, unopened',
    'A-1043':
        '1 linen apron, 24.00, paid by card ending 4242, delivered on 2 September, worn',
  };

  static final _lookupOrder = AgentTool(
    name: 'lookup_order',
    description:
        "Look up one of the caller's orders by its order number, such as A-1042.",
    parameters: const {
      'order_id': ToolParam.string('the order number, such as A-1042'),
    },
    displayTitle: 'Looking up your order',
    run: (args) {
      final id = args.string('order_id').toUpperCase();
      final order = _orders[id];
      return order == null
          ? 'There is no order $id on this account.'
          : 'Order $id: $order.';
    },
  );

  // Refunds an order, once the person says it may. The call waits in the session's
  // `approvals` until they answer: on the reply's step in Chat, or on the card in Voice.
  static final _issueRefund = AgentTool(
    name: 'issue_refund',
    description:
        "Refund one of the caller's orders to the card it was paid with, once the refund skill "
        'has said they are owed it.',
    parameters: const {
      'order_id': ToolParam.string('the order number, such as A-1042'),
      'amount': ToolParam.string('how much to refund, such as 78.00'),
      'reason': ToolParam.string(
        'why the caller is owed it, in a few words they would recognize',
      ),
    },
    displayTitle: 'Refunding your order',
    approval: const ToolApproval(
      'Refund this order?',
      message: 'The money goes back to the card the order was paid with.',
      reasonArgument: 'reason',
      allowTitle: 'Refund',
      declineTitle: 'Not now',
    ),
    run: (args) {
      final id = args.string('order_id').toUpperCase();
      if (!_orders.containsKey(id)) {
        return 'There is no order $id on this account.';
      }
      return 'Refunded ${args.string('amount')} for order $id to the card ending 4242. It shows within five '
          'working days.';
    },
  );
}
