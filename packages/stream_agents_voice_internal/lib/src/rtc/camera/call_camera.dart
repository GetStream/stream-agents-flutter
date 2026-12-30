// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import '../camera_facing.dart';

/// How the camera's picture is drawn.
@immutable
final class CameraPreview {
  /// Creates what a preview is drawn by.
  const CameraPreview({this.texture, this.size = Size.zero, this.turns = 0, this.mirrored = false});

  /// The texture the camera draws into, or null where a platform view draws it, as on iOS.
  final int? texture;

  /// The size of [texture], before it is turned.
  final Size size;

  /// How many quarter turns clockwise stand [texture] upright.
  final int turns;

  /// Whether [texture] is to be mirrored, as a person expects of the front camera.
  final bool mirrored;

  /// The kind of platform view that draws it where there is no [texture].
  String get viewType => 'io.getstream.agents.voice/camera_preview';
}

/// This device's camera beside a call, for the agent to look through. Nothing of it is sent on the
/// call.
///
/// While it is on, a picture is kept twice a second, on the platform's side. The agent asks about a
/// moment a little ago, so it is shown those from then, not one taken once it asked. A device has
/// one camera: turned on for one call, it goes off for another.
final class CallCamera {
  /// What the platform's part is asked through.
  @visibleForTesting
  static const channel = MethodChannel('io.getstream.agents.voice/camera');

  static const _every = Duration(milliseconds: 500);
  static const _longestSide = 1024;
  static const _quality = 70;
  static const _kept = 8;

  /// Kept beyond [_kept], so one picked is still there when it is asked for a moment later.
  static const _spare = 4;

  /// How old the newest picture may be when the question was asked.
  static const _freshFor = Duration(seconds: 5);

  /// How far this device's clock may be ahead of the router's, which says when that was.
  static const _skew = Duration(seconds: 2);

  static CallCamera? _using;
  static var _turns = 0;

  final _preview = ValueNotifier<CameraPreview?>(null);
  final _pictures = <({int id, DateTime at})>[];
  AppLifecycleListener? _app;

  /// Which start the camera is on, or coming on, for. Null while it is off.
  int? _turn;

  /// Told when the camera went off by itself: with why, or with null when it was only the app going
  /// to the background, or another call that took it.
  void Function(AgentsException? failure)? onEnded;

  /// What the camera shows, or null while it is not on.
  ValueListenable<CameraPreview?> get preview => _preview;

  /// Turns the camera on, asking the person to allow it, or changes to its [facing] lens.
  ///
  /// Gives the lens it got, which is the other one on a device without [facing]'s, or null when it
  /// was stopped or started again meanwhile, or the app is in the background.
  /// Throws an [AgentsException] when it could not be had.
  Future<CameraFacing?> start(CameraFacing facing) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) {
      throw const ConfigurationException('the camera of a call is on Android and iOS only');
    }
    if (!_isAppShown) {
      stop();
      return null;
    }
    if (_using case final other? when !identical(other, this)) {
      other._end(null);
    }
    _using = this;
    final turn = _turn = ++_turns;
    _preview.value = null;
    _pictures.clear();
    channel.setMethodCallHandler(_onCall);
    _app ??= AppLifecycleListener(onHide: () => _end(null));
    try {
      final on = await channel.invokeMapMethod<String, Object?>('start', {
        'turn': turn,
        'facing': facing.name,
        'every': _every.inMilliseconds,
        'longestSide': _longestSide,
        'quality': _quality,
        'keep': _kept + _spare,
      });
      if (_turn != turn || on == null) {
        return null;
      }
      _preview.value = _previewOf(on);
      return CameraFacing.values.byName(on['facing']! as String);
    } on PlatformException catch (error) {
      if (_turn != turn) {
        return null;
      }
      stop();
      throw _failureOf(error.code, error);
    } on MissingPluginException catch (error) {
      stop();
      throw AgentsException.reporting(error);
    }
  }

  static bool get _isAppShown => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => false,
    _ => true,
  };

  /// Turns the camera off and forgets what it showed.
  void stop() {
    if (_turn == null) {
      return;
    }
    _turn = null;
    _app?.dispose();
    _app = null;
    _preview.value = null;
    _pictures.clear();
    if (identical(_using, this)) {
      _using = null;
      channel.invokeMethod<void>('stop').ignore();
    }
  }

  /// The newest [limit] pictures from [at] or before, give or take [_skew], or none when the camera
  /// showed nothing then: never a newer one in place of what the question was about.
  Future<List<CameraPicture>> look(DateTime at, int limit) async {
    final turn = _turn;
    final before = [
      for (final picture in _pictures)
        if (!picture.at.isAfter(at.add(_skew))) picture,
    ];
    if (before.isEmpty || at.difference(before.last.at) > _freshFor) {
      return const [];
    }
    final pictures = <CameraPicture>[];
    for (final picture in before.skip(before.length - limit.clamp(1, before.length))) {
      final jpeg = await channel.invokeMethod<Uint8List>('jpeg', picture.id);
      if (jpeg != null) {
        pictures.add((jpeg: jpeg, capturedAt: picture.at));
      }
    }
    // What a camera turned off showed is not for the agent.
    return turn == _turn ? pictures : const [];
  }

  void _end(AgentsException? failure) {
    stop();
    onEnded?.call(failure);
  }

  static Future<void> _onCall(MethodCall call) async {
    final said = (call.arguments as Map).cast<String, Object?>();
    final camera = _using;
    if (camera == null || said['turn'] != camera._turn) {
      return;
    }
    switch (call.method) {
      case 'picture':
        camera._pictures.add((
          id: said['id']! as int,
          at: DateTime.fromMillisecondsSinceEpoch(said['at']! as int),
        ));
        if (camera._pictures.length > _kept) {
          camera._pictures.removeAt(0);
        }
      case 'preview':
        camera._preview.value = _previewOf(said);
      case 'ended':
        // The system takes the camera from an app in the background, which is no failure.
        final reason = said['reason']! as String;
        camera._end(_isAppShown && reason != 'background' ? _failureOf(reason) : null);
    }
  }

  static CameraPreview _previewOf(Map<String, Object?> said) => CameraPreview(
    texture: said['texture'] as int?,
    size: Size((said['width'] as int? ?? 0).toDouble(), (said['height'] as int? ?? 0).toDouble()),
    turns: said['turns'] as int? ?? 0,
    mirrored: said['mirrored'] as bool? ?? false,
  );

  static AgentsException _failureOf(String code, [Object? error]) => switch (code) {
    'undeclared' => const ConfigurationException(
      'the app does not declare the camera: add NSCameraUsageDescription to its Info.plist, and '
      'the CAMERA permission to its AndroidManifest.xml',
    ),
    'no-permission' => const CallFailedException('the camera is not allowed'),
    'no-camera' => const CallFailedException('this device has no camera to look through'),
    'in-use' => const CallFailedException('another app has the camera'),
    'shared-screen' => const CallFailedException(
      'the camera is not available while the app shares the screen with another one',
    ),
    'disabled' => const CallFailedException('a policy of this device turned the camera off'),
    'disconnected' => const CallFailedException('the camera went away'),
    _ =>
      error == null
          ? const CallFailedException('the camera failed')
          : TransportException(error, description: 'the camera failed: $error'),
  };
}
