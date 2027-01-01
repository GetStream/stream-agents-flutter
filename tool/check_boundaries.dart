// Static architecture & dependency boundary checker for the Dart SDK workspace.
//
// Replaces per-package runtime regex tests (`pure_dart_test.dart` and `area_boundaries_test.dart`)
// alongside `analysis_options.yaml` error-level `implementation_imports` and
// `depend_on_referenced_packages` rules.
//
// Run from the repository root:
//   dart run tool/check_boundaries.dart
import 'dart:io';

import 'package:yaml/yaml.dart';

final _directive = RegExp(r'^\s*(?:import|export|part)\b[^;]*;', multiLine: true);
final _quoted = RegExp(r'''['"]([^'"]+)['"]''');
final _packageUri = RegExp(r'^package:([^/]+)/');

void main() {
  final workspaceRoot = File.fromUri(Platform.script).parent.parent.absolute.uri;
  final violations = <String>[
    ..._checkCore(workspaceRoot.resolve('packages/stream_agents_core/')),
    ..._checkLayeredPackage(
      root: workspaceRoot.resolve('packages/stream_agents_ui/'),
      packageName: 'stream_agents_ui',
      areas: const ['chat', 'flutter', 'state', 'ui'],
      reaches: const {
        'chat': <String>[],
        'flutter': <String>[],
        'state': ['chat', 'flutter'],
        'ui': ['chat', 'flutter', 'state'],
      },
      owned: const {
        'chat': ['stream_core', 'image'],
        'flutter': ['connectivity_plus', 'speech_to_text'],
        'ui': [
          'device_info_plus',
          'flutter_markdown_plus',
          'image_picker',
          'markdown',
          'stream_core_flutter',
          'theme_extensions_builder_annotation',
          'url_launcher',
        ],
      },
      expectedTopLevelExports: const {
        'lib/stream_agents_ui.dart': [
          'package:stream_agents_core/stream_agents_core.dart',
          'package:stream_core_flutter/core.dart',
          'src/chat/chat.dart',
          'src/flutter/flutter.dart',
          'src/state/state.dart',
          'src/ui/ui.dart',
        ],
        'lib/internal.dart': [
          'package:stream_core_flutter/core.dart',
          'src/chat/ai_message_parts.dart',
          'src/flutter/voice_activity.dart',
          'src/state/agent_session_controller.dart',
          'src/ui/ai_tool_call_view.dart',
          'src/ui/contrast.dart',
          'src/ui/generative_ui/openable_link.dart',
          'src/ui/tool_approval_card.dart',
          'src/ui/translations_for_locale.dart',
        ],
      },
      forbiddenCrossPackageSrcPrefixes: const ['package:stream_agents_core/src/'],
      forbiddenDirectLibPackages: const {},
      forbiddenPackages: const {
        'stream_video_flutter',
        'stream_video',
        'stream_webrtc_flutter',
        'flutter_webrtc',
        'stream_agents_piccolo',
        'stream_agents_voice',
        'stream_chat',
        'stream_chat_flutter_ai',
      },
    ),
    ..._checkLayeredPackage(
      root: workspaceRoot.resolve('packages/stream_agents_voice_internal/'),
      packageName: 'stream_agents_voice_internal',
      areas: const ['rtc', 'state', 'ui'],
      reaches: const {
        'rtc': <String>[],
        'state': ['rtc'],
        'ui': ['rtc', 'state'],
      },
      owned: const {
        'rtc': ['http'],
        'ui': ['theme_extensions_builder_annotation'],
      },
      expectedTopLevelExports: const {
        'lib/stream_agents_voice_internal.dart': [
          'package:stream_agents_ui/stream_agents_ui.dart',
          'src/rtc/rtc.dart',
          'src/state/state.dart',
          'src/ui/ui.dart',
        ],
        'lib/engine.dart': [
          'src/rtc/call/call_coordinator.dart',
          'src/rtc/call/call_host.dart',
          'src/rtc/call/call_service.dart',
          'src/rtc/call/retry.dart',
          'src/rtc/call/voice_call_joining.dart',
          'src/rtc/call/voice_calls.dart',
        ],
      },
      forbiddenCrossPackageSrcPrefixes: const [
        'package:stream_agents_ui/src/',
        'package:stream_agents_core/src/',
      ],
      forbiddenDirectLibPackages: const {'stream_core', 'connectivity_plus'},
      // It carries no call's audio: that is a call engine's, which depends on this package.
      forbiddenPackages: const {
        'flutter_webrtc',
        'protobuf',
        'stream_agents_piccolo',
        'stream_agents_voice',
        'stream_chat',
        'stream_chat_flutter_ai',
        'stream_core_flutter',
        'stream_dart_webrtc',
        'stream_piccolo_flutter',
        'stream_video',
        'stream_video_flutter',
        'stream_webrtc_flutter',
        'stream_webrtc_flutter_audio_only',
        'stream_webrtc_interface',
      },
    ),
    ..._checkLayeredPackage(
      root: workspaceRoot.resolve('packages/stream_agents_voice/'),
      packageName: 'stream_agents_voice',
      areas: const ['rtc'],
      reaches: const {'rtc': <String>[]},
      owned: const {},
      expectedTopLevelExports: const {
        'lib/stream_agents_voice.dart': [
          'package:stream_agents_voice_internal/stream_agents_voice_internal.dart',
        ],
        'lib/register.dart': [
          'package:stream_agents_voice_internal/engine.dart',
          'src/rtc/call/make_sfu_call.dart',
        ],
      },
      forbiddenCrossPackageSrcPrefixes: const [
        'package:stream_agents_ui/src/',
        'package:stream_agents_core/src/',
      ],
      forbiddenDirectLibPackages: const {'stream_core', 'connectivity_plus'},
      // The app picks the WebRTC plugin, so an app with Stream Video in it has only one. And an
      // app with WebRTC calls alone gets nothing of PiccoloRTC.
      forbiddenPackages: const {
        'flutter_webrtc',
        'stream_agents_piccolo',
        'stream_chat',
        'stream_chat_flutter_ai',
        'stream_core_flutter',
        'stream_piccolo_flutter',
        'stream_video',
        'stream_video_flutter',
        'stream_webrtc_flutter',
        'stream_webrtc_flutter_audio_only',
      },
      sharedTestSupport: const ['../stream_agents_voice_internal/test/support/'],
      testableLibraries: const ['register.dart'],
    ),
    ..._checkLayeredPackage(
      root: workspaceRoot.resolve('packages/stream_agents_piccolo/'),
      packageName: 'stream_agents_piccolo',
      areas: const ['rtc'],
      reaches: const {'rtc': <String>[]},
      owned: const {},
      expectedTopLevelExports: const {
        'lib/stream_agents_piccolo.dart': [
          'package:stream_agents_voice_internal/stream_agents_voice_internal.dart',
        ],
        'lib/register.dart': [
          'package:stream_agents_voice_internal/engine.dart',
          'src/rtc/call/make_piccolo_voice_call.dart',
        ],
      },
      forbiddenCrossPackageSrcPrefixes: const [
        'package:stream_agents_ui/src/',
        'package:stream_agents_core/src/',
      ],
      forbiddenDirectLibPackages: const {'stream_core', 'connectivity_plus'},
      // An app with PiccoloRTC calls alone gets nothing of WebRTC.
      forbiddenPackages: const {
        'flutter_webrtc',
        'protobuf',
        'stream_agents_voice',
        'stream_chat',
        'stream_chat_flutter_ai',
        'stream_core_flutter',
        'stream_dart_webrtc',
        'stream_video',
        'stream_video_flutter',
        'stream_webrtc_flutter',
        'stream_webrtc_flutter_audio_only',
        'stream_webrtc_interface',
      },
      sharedTestSupport: const ['../stream_agents_voice_internal/test/support/'],
      testableLibraries: const ['register.dart'],
    ),
    ..._checkSoleImporter(
      workspaceRoot.resolve('packages/stream_agents_piccolo/'),
      'stream_agents_piccolo',
      of: 'stream_piccolo_flutter',
      importer: 'lib/src/rtc/call/piccolo_link.dart',
    ),
    ..._checkVoiceInternalUse(
      workspaceRoot,
      engines: const ['stream_agents_piccolo', 'stream_agents_voice'],
    ),
    ..._checkStartUpRegistration(
      workspaceRoot.resolve('packages/stream_agents_piccolo/'),
      'stream_agents_piccolo',
      platforms: const ['android', 'ios'],
    ),
    ..._checkStartUpRegistration(
      workspaceRoot.resolve('packages/stream_agents_voice/'),
      'stream_agents_voice',
      platforms: const ['android', 'ios', 'linux', 'macos', 'web', 'windows'],
    ),
    ..._checkRenderer(
      root: workspaceRoot.resolve('packages/stream_agents_a2ui/'),
      packageName: 'stream_agents_a2ui',
      otherRenderer: 'stream_agents_openui',
      owned: const {
        'core': ['a2ui_core', 'json_schema_builder'],
      },
      publicTests: true,
    ),
    ..._checkRenderer(
      root: workspaceRoot.resolve('packages/stream_agents_openui/'),
      packageName: 'stream_agents_openui',
      otherRenderer: 'stream_agents_a2ui',
      owned: const {
        'chart': ['fl_chart'],
      },
      isolatedArea: 'chart',
      publicTests: true,
    ),
    ..._checkRenderer(
      root: workspaceRoot.resolve('packages/stream_agents_a2ui_conformance/'),
      packageName: 'stream_agents_a2ui_conformance',
      otherRenderer: 'stream_agents_openui',
      owned: const {},
    ),
    ..._checkRenderer(
      root: workspaceRoot.resolve('packages/stream_agents_openui_conformance/'),
      packageName: 'stream_agents_openui_conformance',
      otherRenderer: 'stream_agents_a2ui',
      owned: const {},
    ),
  ];

  if (violations.isNotEmpty) {
    stderr.writeln('Boundary violations found (${violations.length}):');
    for (final violation in violations) {
      stderr.writeln('  - $violation');
    }
    exitCode = 1;
    return;
  }

  stdout.writeln('All Dart SDK architecture and dependency boundaries passed.');
}

/// Checks that `stream_agents_core` remains strictly pure Dart (portable across VM, CLI, server,
/// and web targets) with zero Flutter or UI/voice package dependencies.
List<String> _checkCore(Uri root) {
  const portable = [
    'dart:async',
    'dart:collection',
    'dart:convert',
    'dart:math',
    'dart:typed_data',
    'package:http/',
    'package:meta/',
    'package:stream_core/',
    'package:web_socket/',
  ];
  const forbiddenInTests = [
    'package:flutter/',
    'package:flutter_test/',
    'package:stream_agents_ui/',
    'package:stream_agents_voice/',
    'package:stream_agents_piccolo/',
  ];
  const forbiddenPubspecDeps = {
    'flutter',
    'flutter_test',
    'stream_agents_ui',
    'stream_agents_voice',
    'stream_agents_piccolo',
  };

  final violations = <String>[..._checkPubspec(root, 'stream_agents_core', forbiddenPubspecDeps)];

  for (final MapEntry(key: path, value: uris) in _directives(root, 'lib/').entries) {
    for (final uri in uris) {
      if (uri.contains(':') && !portable.any(uri.startsWith)) {
        violations.add('[stream_agents_core non-portable lib import] $path: $uri');
      }
    }
  }

  for (final MapEntry(key: path, value: uris) in _directives(root, 'test/').entries) {
    for (final uri in uris) {
      if (forbiddenInTests.any(uri.startsWith)) {
        violations.add('[stream_agents_core forbidden test import] $path: $uri');
      }
    }
  }

  return violations;
}

List<String> _checkLayeredPackage({
  required Uri root,
  required String packageName,
  required List<String> areas,
  required Map<String, List<String>> reaches,
  required Map<String, List<String>> owned,
  required Map<String, List<String>> expectedTopLevelExports,
  required List<String> forbiddenCrossPackageSrcPrefixes,
  required Set<String> forbiddenDirectLibPackages,
  required Set<String> forbiddenPackages,
  List<String> sharedTestSupport = const [],
  List<String> testableLibraries = const [],
}) {
  final areaUri = RegExp('^package:$packageName/src/(\\w+)/');
  String? areaOf(String uri) => areaUri.firstMatch(uri)?[1];
  Set<String> ownersOf(String uri) {
    final pkg = _packageOf(uri);
    return {
      for (final MapEntry(key: area, value: packages) in owned.entries)
        if (packages.contains(pkg)) area,
    };
  }

  final violations = <String>[
    ..._checkPubspec(root, packageName, forbiddenPackages),
    for (final path in _directives(root, 'lib/src/').keys)
      if (!areas.any((area) => path.startsWith('lib/src/$area/')))
        '[$packageName stray lib/src file] $path',
  ];

  final topLevel = _directives(root, 'lib/');
  for (final MapEntry(key: file, value: expected) in expectedTopLevelExports.entries) {
    final actual = topLevel[file] ?? const <String>[];
    if (!_listEquals(actual, expected)) {
      violations.add(
        '[$packageName top-level exports mismatch] $file: expected $expected, got $actual',
      );
    }
  }

  for (final area in areas) {
    for (final MapEntry(key: path, value: uris) in _directives(root, 'lib/src/$area/').entries) {
      for (final uri in uris) {
        if (areaOf(uri) case final other? when other != area) {
          if (!reaches[area]!.contains(other) ||
              uri != 'package:$packageName/src/$other/$other.dart') {
            violations.add('[$packageName lib/$area forbidden cross-area import] $path: $uri');
          }
        }
        if (areaOf(uri) == area ||
            uri.startsWith('package:$packageName/$packageName.dart') ||
            uri.startsWith('package:$packageName/internal.dart') ||
            _leavesDir(path, uri, ['lib/src/$area/'])) {
          violations.add(
            '[$packageName lib/$area non-relative, public, or escaping import] $path: $uri',
          );
        }
        if (ownersOf(uri) case final owners when owners.isNotEmpty && !owners.contains(area)) {
          violations.add('[$packageName lib/$area foreign third-party package] $path: $uri');
        }
        if (_packageOf(uri) case final pkg? when forbiddenDirectLibPackages.contains(pkg)) {
          violations.add('[$packageName lib/$area forbidden direct dependency] $path: $uri');
        }
      }
    }
  }

  for (final path in _directives(root, 'test/').keys) {
    if (!path.startsWith('test/support/') && !areas.any((area) => path.startsWith('test/$area/'))) {
      violations.add('[$packageName stray test file] $path');
    }
  }

  for (final area in areas) {
    for (final MapEntry(key: path, value: uris) in _directives(root, 'test/$area/').entries) {
      for (final uri in uris) {
        if ((_packageOf(uri) == packageName &&
                uri != 'package:$packageName/$packageName.dart' &&
                !testableLibraries.any((library) => uri == 'package:$packageName/$library') &&
                areaOf(uri) != area &&
                !reaches[area]!.any(
                  (other) => uri == 'package:$packageName/src/$other/$other.dart',
                )) ||
            _leavesDir(path, uri, ['test/$area/', 'test/support/', ...sharedTestSupport])) {
          violations.add('[$packageName test/$area forbidden import] $path: $uri');
        }
        if (ownersOf(uri) case final owners when owners.isNotEmpty && !owners.contains(area)) {
          violations.add('[$packageName test/$area foreign third-party package] $path: $uri');
        }
      }
    }
  }

  for (final directory in const ['lib/', 'test/', 'example/']) {
    for (final MapEntry(key: path, value: uris) in _directives(root, directory).entries) {
      for (final uri in uris) {
        if (forbiddenCrossPackageSrcPrefixes.any(uri.startsWith)) {
          violations.add('[$packageName forbidden cross-package src import] $path: $uri');
        }
        final pkg = _packageOf(uri);
        if (pkg != null && forbiddenPackages.contains(pkg)) {
          violations.add('[$packageName forbidden package import] $path: $uri');
        }
      }
    }
  }

  return violations;
}

/// Checks that in the `lib/` of the package at [root], only [importer] imports the package [of],
/// by `package:` or by relative path.
List<String> _checkSoleImporter(
  Uri root,
  String packageName, {
  required String of,
  required String importer,
}) => [
  for (final MapEntry(key: path, value: uris) in _directives(root, 'lib/').entries)
    if (path != importer)
      for (final uri in uris)
        if (_packageOf(uri) == of || (!uri.contains(':') && uri.contains('$of/')))
          '[$packageName reaches $of outside $importer] $path: $uri',
];

/// Checks that only the call engines reach `stream_agents_voice_internal`.
///
/// - An engine in [engines] exports the package's public library from its own and imports
///   `engine.dart`, and the engine's tests import the fakes in the package's `test/support/` by
///   relative path.
/// - Nothing else under `packages/` or `examples/` imports it or lists it as a dependency: an app
///   gets it through an engine. The examples override its path, since it is not released.
List<String> _checkVoiceInternalUse(Uri workspaceRoot, {required List<String> engines}) {
  const internal = 'stream_agents_voice_internal';
  const public = 'package:$internal/$internal.dart';
  const engine = 'package:$internal/engine.dart';
  final violations = <String>[];

  for (final parent in const ['packages/', 'examples/']) {
    final parentDirectory = Directory.fromUri(workspaceRoot.resolve(parent));
    for (final directory in parentDirectory.listSync().whereType<Directory>()) {
      final root = directory.absolute.uri;
      final name = root.pathSegments.lastWhere((it) => it.isNotEmpty);
      if (name == internal || !File.fromUri(root.resolve('pubspec.yaml')).existsSync()) continue;
      final isEngine = parent == 'packages/' && engines.contains(name);
      if (!isEngine) {
        violations.addAll(_checkPubspec(root, name, const {internal}));
        if (File.fromUri(root.resolve('example/pubspec.yaml')).existsSync()) {
          violations.addAll(
            _checkPubspec(root.resolve('example/'), '$name/example', const {internal}),
          );
        }
      }

      for (final sources in const ['lib/', 'test/', 'example/', 'integration_test/']) {
        for (final MapEntry(key: path, value: uris) in _directives(root, sources).entries) {
          for (final uri in uris) {
            final bool allowed;
            if (_packageOf(uri) == internal) {
              allowed = isEngine && (uri == engine || (uri == public && path == 'lib/$name.dart'));
            } else if (!uri.contains(':') && uri.contains('$internal/')) {
              allowed =
                  isEngine && path.startsWith('test/') && uri.contains('/$internal/test/support/');
            } else {
              continue;
            }
            if (!allowed) violations.add('[$name reaches $internal] $path: $uri');
          }
        }
      }
    }
  }

  return violations;
}

/// Checks that a call engine's `pubspec.yaml` names, for each of [platforms] and for no other, a
/// class in `lib/` for Flutter to call when an app starts, which is how the engine registers its
/// calls.
///
/// A test run does not make that call, so nothing else notices a platform left out or added, or a
/// class or file renamed.
List<String> _checkStartUpRegistration(
  Uri root,
  String packageName, {
  required List<String> platforms,
}) {
  final pubspec =
      loadYaml(File.fromUri(root.resolve('pubspec.yaml')).readAsStringSync()) as YamlMap;
  final plugin = (pubspec['flutter'] as YamlMap?)?['plugin'] as YamlMap?;
  final declared = plugin?['platforms'] as YamlMap?;
  final violations = <String>[
    for (final platform in declared?.keys ?? const <Object?>[])
      if (!platforms.contains(platform))
        '[$packageName pubspec.yaml] registers its calls on $platform, where it has none',
  ];
  for (final platform in platforms) {
    final entry = declared?[platform] as YamlMap?;
    final className = entry?[platform == 'web' ? 'pluginClass' : 'dartPluginClass'] as String?;
    final fileName = entry?[platform == 'web' ? 'fileName' : 'dartFileName'] as String?;
    if (className == null || fileName == null) {
      violations.add('[$packageName pubspec.yaml] no class registers its calls on $platform');
      continue;
    }
    final file = File.fromUri(root.resolve('lib/$fileName'));
    if (!file.existsSync() || !RegExp('class $className\\b').hasMatch(file.readAsStringSync())) {
      violations.add(
        '[$packageName pubspec.yaml] $platform names $className in lib/$fileName, which is not '
        'there',
      );
    }
  }
  return violations;
}

/// Checks a generative-UI renderer package (or its conformance suite).
///
/// - It depends on no Stream package but the SDK's (`stream_agents_ui`, `stream_agents_core`) and
///   Stream's design system (`stream_core_flutter`, `stream_core`), and neither on a voice
///   package (`stream_agents_voice`, `stream_agents_piccolo`) nor on the other renderer.
/// - It reaches the SDK only through its public barrels and `internal.dart`.
/// - A third-party package in [owned] is imported only by that area of `lib/src/`.
/// - [isolatedArea] imports nothing else of its package, the rest of the package reaches it only
///   through its barrel (`lib/src/<area>/<area>.dart`), and the package's barrel exports none of it.
/// - With [publicTests], its tests reach every package only through its public libraries: no
///   `src/`, no `internal.dart`, no `file:` URI and no relative path out of `test/`.
List<String> _checkRenderer({
  required Uri root,
  required String packageName,
  required String otherRenderer,
  required Map<String, List<String>> owned,
  String? isolatedArea,
  bool publicTests = false,
}) {
  final forbidden = {
    'stream_chat_flutter_ai',
    'stream_chat_flutter_ai_a2ui',
    'stream_chat_flutter_ai_openui',
    'stream_chat',
    'stream_chat_flutter',
    'stream_video',
    'stream_video_flutter',
    'stream_agents_voice',
    'stream_agents_piccolo',
    otherRenderer,
  };
  const forbiddenSrc = ['package:stream_agents_ui/src/', 'package:stream_agents_core/src/'];
  final areaUri = RegExp('^package:$packageName/src/(\\w+)/');
  String? areaOfPath(String path) => RegExp(r'^lib/src/(\w+)/').firstMatch(path)?[1];

  final violations = <String>[..._checkPubspec(root, packageName, forbidden)];

  if (publicTests) {
    final nonPublic = RegExp(r'^package:[^/]+/(src/|internal\.dart$)');
    for (final MapEntry(key: path, value: uris) in _directives(root, 'test/').entries) {
      for (final uri in uris) {
        if (nonPublic.hasMatch(uri) ||
            uri.startsWith('file:') ||
            _leavesDir(path, uri, ['test/'])) {
          violations.add('[$packageName test reaches past the public API] $path: $uri');
        }
      }
    }
  }

  for (final directory in const ['lib/', 'test/', 'example/']) {
    for (final MapEntry(key: path, value: uris) in _directives(root, directory).entries) {
      for (final uri in uris) {
        if (forbiddenSrc.any(uri.startsWith)) {
          violations.add('[$packageName forbidden cross-package src import] $path: $uri');
        }
        if (_packageOf(uri) case final pkg? when forbidden.contains(pkg)) {
          violations.add('[$packageName forbidden package import] $path: $uri');
        }
      }
    }
  }

  for (final MapEntry(key: path, value: uris) in _directives(root, 'lib/').entries) {
    final area = areaOfPath(path);
    for (final uri in uris) {
      final pkg = _packageOf(uri);
      for (final MapEntry(key: owner, value: packages) in owned.entries) {
        if (packages.contains(pkg) && area != owner) {
          violations.add('[$packageName lib/$area foreign third-party package] $path: $uri');
        }
      }
      if (isolatedArea == null) continue;
      final targetsPackage = pkg == packageName || !uri.contains(':');
      final String? target;
      if (pkg == packageName) {
        target = areaUri.firstMatch(uri)?[1];
      } else if (targetsPackage) {
        target = areaOfPath(Uri.parse(path).resolve(uri).path);
      } else {
        target = null;
      }
      if (area == isolatedArea) {
        if (targetsPackage && target != isolatedArea) {
          violations.add('[$packageName lib/$isolatedArea imports its package] $path: $uri');
        }
      } else if (target == isolatedArea) {
        final barrel = 'package:$packageName/src/$isolatedArea/$isolatedArea.dart';
        final resolved = pkg == packageName
            ? uri
            : 'package:$packageName/${Uri.parse(path).resolve(uri).path.substring('lib/'.length)}';
        if (resolved != barrel || path == 'lib/$packageName.dart') {
          violations.add(
            '[$packageName lib/$isolatedArea reached other than through its barrel] $path: $uri',
          );
        }
      }
    }
  }

  return violations;
}

List<String> _checkPubspec(Uri root, String packageName, Set<String> forbidden) {
  final pubspec =
      loadYaml(File.fromUri(root.resolve('pubspec.yaml')).readAsStringSync()) as YamlMap;
  final violations = <String>[];
  for (final section in const ['dependencies', 'dev_dependencies']) {
    final deps = pubspec[section] as YamlMap?;
    if (deps == null) continue;
    for (final dep in deps.keys.cast<String>()) {
      if (forbidden.contains(dep)) {
        violations.add('[$packageName pubspec.yaml $section] forbidden dependency: $dep');
      }
    }
  }
  return violations;
}

Map<String, List<String>> _directives(Uri root, String directory) {
  final dir = Directory.fromUri(root.resolve(directory));
  if (!dir.existsSync()) return const {};
  return {
    for (final entity in dir.listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart'))
        entity.absolute.uri.path.substring(root.path.length): [
          for (final directive in _directive.allMatches(entity.readAsStringSync()))
            for (final uri in _quoted.allMatches(directive[0]!)) uri[1]!,
        ],
  };
}

String? _packageOf(String uri) => _packageUri.firstMatch(uri)?[1];

bool _leavesDir(String path, String uri, List<String> allowedPrefixes) {
  if (uri.contains(':')) return false;
  final resolved = Uri.parse(path).resolve(uri).path;
  return !allowedPrefixes.any(resolved.startsWith);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
