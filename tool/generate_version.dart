// ignore_for_file: avoid_print

import 'dart:io' show Directory, File, exitCode;

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Updates the version constant in stream_agents_core/lib/src/version.dart,
/// based on the version in stream_agents_core's pubspec.yaml.
Future<void> main() async {
  // Target the stream_agents_core package
  const packageName = 'stream_agents_core';
  final rootDir = Directory.current.path;
  final packageDir = p.join(rootDir, 'packages', packageName);
  final pubspecPath = p.join(packageDir, 'pubspec.yaml');
  final versionFilePath = p.join(packageDir, 'lib', 'src', 'version.dart');

  print('Reading version from $pubspecPath');

  // Read version from pubspec.yaml
  final yamlMap = loadYaml(File(pubspecPath).readAsStringSync()) as YamlMap;
  final version = yamlMap['version'] as String;

  print('Found version: $version');

  // Read the existing version file
  final versionFile = File(versionFilePath);
  if (!versionFile.existsSync()) {
    print('Error: Version file not found at $versionFilePath');
    exitCode = 1;
    return;
  }

  final fileContent = versionFile.readAsStringSync();
  final constant = RegExp('const String packageVersion = .+;');
  if (!constant.hasMatch(fileContent)) {
    print('Error: No packageVersion constant in $versionFilePath');
    exitCode = 1;
    return;
  }

  // Update the version constant
  final updatedContent = fileContent.replaceFirst(
    constant,
    "const String packageVersion = '$version';",
  );

  // Write the changes back to the file
  await versionFile.writeAsString(updatedContent);

  print('✓ Successfully updated version to $version in $versionFilePath');
}
