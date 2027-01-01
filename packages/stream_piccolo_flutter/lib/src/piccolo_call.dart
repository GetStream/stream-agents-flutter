import 'dart:convert';
import 'dart:typed_data';

import 'piccolo_audio_controller.dart';
import 'piccolo_config.dart';
import 'piccolo_types.dart';
import 'platform/piccolo_platform.dart';

/// A voice call on a PiccoloRTC SFU, run by the platform's own PiccoloRTC SDK.
///
/// A call is joined once. Call [leave] when done with it, also after it closed by itself, to
/// release it. What the platform refuses or fails is thrown as a [PiccoloException].
class PiccoloCall {
  /// Creates a call that has not joined yet.
  PiccoloCall(this.config) : _call = PiccoloPlatform.instance.createCall(config);

  /// What the call joins and how.
  final PiccoloCallConfig config;

  final PiccoloPlatformCall _call;

  /// The audio controls.
  late final PiccoloAudioController audio = PiccoloAudioController(_call);

  /// Asks the user for the microphone and returns whether they allow it.
  ///
  /// Without it a call on Android only listens. On iOS joining asks by itself.
  static Future<bool> requestMicrophonePermission() =>
      PiccoloPlatform.instance.requestMicrophonePermission();

  /// Everything the call knows about itself now.
  PiccoloCallState get state => _call.state;

  /// Every new [state].
  Stream<PiccoloCallState> get states => _call.states;

  /// What happens in the call.
  Stream<CallEvent> get events => _call.events;

  /// Where the connection stands.
  ConnectionState get connection => state.connection;

  /// Everyone in the call, this participant included.
  List<Participant> get participants => state.participants;

  /// This participant's session id, empty until attached.
  String get sessionId => state.sessionId;

  /// This participant's id, 0 until attached.
  int get selfParticipantId => state.selfParticipantId;

  /// How many times the call has attached, counting handovers and reconnects.
  int get generation => state.generation;

  /// The connection at a glance.
  CallStats get stats => state.stats;

  /// Joins the call and completes once it is attached.
  Future<void> join() => _call.join();

  /// Leaves the call, releases it and closes its streams.
  Future<void> leave() => _call.leave();

  /// Tells the call that the device's network changed, for a call that does not watch it.
  Future<void> networkChanged() => _call.networkChanged();

  /// Sends the custom event [name] to the call and returns whether the SDK took it.
  ///
  /// A [reliable] event arrives or the call fails. One that is not may be dropped.
  Future<bool> send(String name, {Uint8List? data, bool reliable = true}) =>
      _call.send(name, data ?? Uint8List(0), reliable: reliable);

  /// Sends the custom event [name] with [json] as its payload.
  Future<bool> sendJson(String name, Object? json, {bool reliable = true}) =>
      send(name, data: utf8.encode(jsonEncode(json)), reliable: reliable);

  /// The payloads of the custom events called [name].
  Stream<Uint8List> onEvent(String name) => events
      .where((event) => event is CustomEvent && event.name == name)
      .map((event) => (event as CustomEvent).data);
}
