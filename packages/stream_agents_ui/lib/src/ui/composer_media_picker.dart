import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

/// Where the composer's attach menu gets its photos: the camera and the system photo picker.
///
/// Tests replace [instance] with a fake, since both open native screens.
@internal
class ComposerMediaPicker {
  /// Creates the picker backed by `image_picker`.
  ComposerMediaPicker();

  /// The picker the composer uses, which a test sets to a fake.
  static ComposerMediaPicker instance = ComposerMediaPicker();

  final _picker = ImagePicker();
  bool? _hasCamera;

  /// Whether the device has a camera to take a photo with.
  ///
  /// `image_picker` reports one on every phone, a simulator too, so this asks the device. A check
  /// that fails answers `false` and is tried again next time.
  Future<bool> hasCamera() async {
    if (_hasCamera case final known?) return known;
    final checked = _hasCamera = await _checkCamera();
    return checked ?? false;
  }

  Future<bool?> _checkCamera() async {
    if (kIsWeb) return false;
    try {
      if (!_picker.supportsImageSource(ImageSource.camera)) return false;
      return switch (defaultTargetPlatform) {
        TargetPlatform.iOS => (await DeviceInfoPlugin().iosInfo).isPhysicalDevice,
        TargetPlatform.android => (await DeviceInfoPlugin().androidInfo).systemFeatures.contains(
          'android.hardware.camera.any',
        ),
        _ => false,
      };
    } on PlatformException catch (error) {
      if (kDebugMode) debugPrint('Could not tell whether the device has a camera: $error');
      return null;
    } on MissingPluginException catch (error) {
      if (kDebugMode) debugPrint('Could not tell whether the device has a camera: $error');
      return null;
    }
  }

  /// Opens the camera and returns the photo taken, or `null` if none was.
  ///
  /// A camera that can't be opened, such as one the person denied access to, takes none.
  Future<ComposerAttachment?> takePhoto() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.camera, requestFullMetadata: false);
      return file == null ? null : _attachment(file);
    } on PlatformException catch (error) {
      if (kDebugMode) debugPrint('Could not take a photo: ${error.code} ${error.message}');
      return null;
    }
  }

  /// Opens the system photo picker for up to [limit] photos and returns them in the order it hands
  /// them over.
  ///
  /// The system photo picker needs no library permission.
  Future<List<ComposerAttachment>> pickPhotos({required int limit}) async {
    if (limit <= 0) return const [];
    try {
      final files = limit == 1
          ? [?await _picker.pickImage(source: ImageSource.gallery, requestFullMetadata: false)]
          : await _picker.pickMultiImage(limit: limit, requestFullMetadata: false);
      return [for (final file in files) _attachment(file)];
    } on PlatformException catch (error) {
      if (kDebugMode) debugPrint('Could not pick photos: ${error.code} ${error.message}');
      return const [];
    }
  }

  // Each photo is read only when it is shown or sent, so picking many large ones stays quick.
  static ComposerAttachment _attachment(XFile file) => ComposerAttachment.fromLoader(
    name: file.name,
    path: file.path,
    mimeType: file.mimeType,
    readBytes: file.readAsBytes,
  );
}
