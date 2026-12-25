import 'package:http/http.dart' as http;
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

/// What a call needs from the SDK it is part of: the user joining it, how to reach Stream, and what
/// the device says of its network.
abstract interface class CallHost {
  /// What the call's requests go through.
  http.Client get httpClient;

  /// The Stream Video host that says which media server a call is joined on.
  Uri get videoUrl;

  /// The host whose answer names the CDN edge near this device.
  Uri get videoHintUrl;

  /// The app's key, the user joining and their token.
  Future<StreamCredentials> credentials();

  /// The credentials in place of [expired], for the same user. Throws when that is no longer the
  /// user.
  Future<StreamCredentials> renewed(StreamCredentials expired);

  /// What the device says of its network and of the app, for one call to listen to.
  DeviceSignals deviceSignals();
}
