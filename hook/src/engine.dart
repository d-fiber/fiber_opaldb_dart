// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

/// What the build hook of `fiber_opaldb_dart` and `tool/prebuilt_check.dart`
/// share about the native engine: the targets it is built for, the
/// prebuilt library of a target and its manifest, and the sources a library
/// is built from.
///
/// A prebuilt library lies in `native/prebuilt/<target>/` of the package,
/// next to a `manifest.json` that names it and records its SHA-256, its size,
/// the Rust triple it was compiled for, the digest of the sources it was
/// compiled from (see [sourcesDigest]) and the commit of
/// `fiber_opaldb_core` they were taken from. `tool/deliver.dart` of
/// `fiber_opaldb_core` writes them, in the same format. The hook hands over a prebuilt library
/// only when its bytes match the SHA-256 of its manifest, so that a library
/// changed or cut short on its way is refused rather than loaded.
library;

import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';

/// A failure of the build of the engine, whose message the Dart build
/// prints as it is: it says what went wrong and what to do.
final class EngineBuildError implements Exception {
  /// What went wrong and how to fix it.
  final String message;

  /// A failure saying [message].
  const EngineBuildError(this.message);

  @override
  String toString() => message;
}

/// The oldest iOS a prebuilt library of iOS runs on, the oldest a Flutter
/// app supports.
const int prebuiltIOSVersion = 15;

/// The oldest Android API level a prebuilt library of Android runs on, the
/// `minSdk` of a Flutter app.
const int prebuiltAndroidApi = 24;

/// An operating system and an architecture the engine is built for, named
/// as `native/prebuilt/` names its folders: `macos-arm64`, `linux-x64`,
/// `android-arm`, and for the iOS simulator `ios-arm64-simulator`.
final class EngineTarget {
  /// The end of the name of a target of the iOS simulator.
  static const String _simulator = '-simulator';

  /// The targets of a desktop the engine is prebuilt for, the machines a
  /// developer runs a tool or a local server on.
  static const List<EngineTarget> desktop = [
    EngineTarget(os: OS.macOS, architecture: Architecture.arm64),
    EngineTarget(os: OS.macOS, architecture: Architecture.x64),
    EngineTarget(os: OS.linux, architecture: Architecture.x64),
    EngineTarget(os: OS.linux, architecture: Architecture.arm64),
    EngineTarget(os: OS.windows, architecture: Architecture.x64),
    EngineTarget(os: OS.windows, architecture: Architecture.arm64),
  ];

  /// The targets of a phone the engine is prebuilt for: an iPhone, the iOS
  /// simulator on a Mac of either architecture, and the three ABIs a
  /// Flutter app ships on Android, `arm64-v8a`, `armeabi-v7a` and `x86_64`.
  static const List<EngineTarget> mobile = [
    EngineTarget(os: OS.iOS, architecture: Architecture.arm64),
    EngineTarget(
      os: OS.iOS,
      architecture: Architecture.arm64,
      isSimulator: true,
    ),
    EngineTarget(os: OS.iOS, architecture: Architecture.x64, isSimulator: true),
    EngineTarget(os: OS.android, architecture: Architecture.arm64),
    EngineTarget(os: OS.android, architecture: Architecture.arm),
    EngineTarget(os: OS.android, architecture: Architecture.x64),
  ];

  /// Every target the engine is prebuilt for.
  static const List<EngineTarget> all = [...desktop, ...mobile];

  /// The operating system of the target.
  final OS os;

  /// The architecture of the target.
  final Architecture architecture;

  /// Whether the target is the iOS simulator rather than an iPhone.
  final bool isSimulator;

  /// The target of [os] on [architecture], for the iOS simulator rather
  /// than an iPhone when [isSimulator].
  const EngineTarget({
    required this.os,
    required this.architecture,
    this.isSimulator = false,
  });

  /// The target of the build [code] is configured for.
  factory EngineTarget.of(CodeConfig code) {
    final os = code.targetOS;
    return EngineTarget(
      os: os,
      architecture: code.targetArchitecture,
      isSimulator: os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator,
    );
  }

  /// The target named [name], as [EngineTarget.name] writes it.
  ///
  /// Throws a [FormatException] for a name that is not
  /// `<operating system>-<architecture>`, followed by `-simulator` for the
  /// iOS simulator.
  factory EngineTarget.parse(String name) {
    final dash = name.indexOf('-');
    final osName = dash < 0 ? name : name.substring(0, dash);
    final rest = dash < 0 ? '' : name.substring(dash + 1);
    final isSimulator = osName == OS.iOS.name && rest.endsWith(_simulator);
    final architectureName = isSimulator ? rest.substring(0, rest.length - _simulator.length) : rest;
    for (final os in OS.values) {
      for (final architecture in Architecture.values) {
        if (os.name == osName && architecture.name == architectureName) {
          return EngineTarget(
            os: os,
            architecture: architecture,
            isSimulator: isSimulator,
          );
        }
      }
    }
    throw FormatException('Not a target', name);
  }

  /// The name of the target, `<operating system>-<architecture>`, followed
  /// by `-simulator` for the iOS simulator.
  String get name => '${os.name}-${architecture.name}${isSimulator ? _simulator : ''}';

  /// The file name of the library on the target: `libopaldb.dylib`,
  /// `libopaldb.so` or `opaldb.dll`.
  String get libraryFileName => os.dylibFileName('opaldb');

  /// The Rust triple cargo builds the target with on a machine of its own
  /// operating system, or on a Mac for iOS and on any machine for Android.
  ///
  /// Throws an [EngineBuildError] for a target the engine is not built for.
  String get rustTriple {
    final cpu = switch (architecture) {
      Architecture.arm64 => 'aarch64',
      Architecture.x64 => 'x86_64',
      Architecture.arm when os == OS.android => 'armv7',
      _ => throw EngineBuildError('opaldb has no engine for $name.'),
    };
    if (isSimulator && os != OS.iOS) {
      throw EngineBuildError('opaldb has no engine for $name.');
    }
    return switch (os) {
      OS.macOS => '$cpu-apple-darwin',
      OS.linux => '$cpu-unknown-linux-gnu',
      OS.windows => '$cpu-pc-windows-msvc',
      OS.iOS when isSimulator && architecture == Architecture.arm64 => '$cpu-apple-ios-sim',
      OS.iOS when isSimulator || architecture == Architecture.arm64 => '$cpu-apple-ios',
      OS.android when architecture == Architecture.arm => '$cpu-linux-androideabi',
      OS.android => '$cpu-linux-android',
      _ => throw EngineBuildError('opaldb has no engine for $name.'),
    };
  }

  /// The folder of the prebuilt library of the target in the package at
  /// [packageRoot].
  Uri prebuiltDirectory(Uri packageRoot) => packageRoot.resolve('native/prebuilt/$name/');

  @override
  String toString() => name;
}

/// Why a prebuilt library cannot serve the build [code] is configured for,
/// or `null` when it can: an app that supports an older iOS or Android than
/// the prebuilt libraries do needs a library built for it.
String? prebuiltRefusal(CodeConfig code) {
  if (code.targetOS == OS.iOS) {
    final version = code.iOS.deploymentVersion;
    if (version.major < prebuiltIOSVersion) {
      return 'the app supports iOS ${version.major}, but the prebuilt engine of '
          'opaldb runs on iOS $prebuiltIOSVersion and later';
    }
  }
  if (code.targetOS == OS.android) {
    final api = code.android.targetNdkApi;
    if (api < prebuiltAndroidApi) {
      return 'the app supports Android API $api, but the prebuilt engine of '
          'opaldb runs on API $prebuiltAndroidApi and later';
    }
  }
  return null;
}

/// The manifest of a prebuilt library, `manifest.json` in the folder of its
/// target.
final class PrebuiltManifest {
  /// The name of the manifest in the folder of a target.
  static const String fileName = 'manifest.json';

  /// The file name of the library, in the folder of the manifest.
  final String file;

  /// The SHA-256 of the library, in lower-case hexadecimal.
  final String sha256;

  /// The size of the library, in bytes.
  final int bytes;

  /// The Rust triple the library was compiled for.
  final String triple;

  /// The digest of the sources the library was compiled from, as
  /// [sourcesDigest] computes it.
  final String sources;

  /// The commit of `fiber_opaldb_core` the library was built from, or
  /// `null` for a library delivered before the commit was recorded.
  final String? commit;

  /// The manifest of the library [file], of [bytes] bytes whose SHA-256 is
  /// [sha256], compiled for [triple] from the sources whose digest is
  /// [sources].
  const PrebuiltManifest({
    required this.file,
    required this.sha256,
    required this.bytes,
    required this.triple,
    required this.sources,
    this.commit,
  });

  /// The manifest [json] writes, as [toJson] writes it.
  ///
  /// Throws a [FormatException] when a field is missing or of another type.
  factory PrebuiltManifest.fromJson(Map<String, Object?> json) {
    T field<T>(String key) => switch (json[key]) {
      final T value => value,
      _ => throw FormatException('The field "$key" is missing', json),
    };
    return PrebuiltManifest(
      file: field<String>('file'),
      sha256: field<String>('sha256'),
      bytes: field<int>('bytes'),
      triple: field<String>('triple'),
      sources: field<String>('sources'),
      commit: switch (json['commit']) {
        final String commit => commit,
        _ => null,
      },
    );
  }

  /// The manifest in [directory], or `null` when it holds none.
  ///
  /// Throws an [EngineBuildError] when the manifest cannot be read.
  static PrebuiltManifest? read(Uri directory) {
    final file = File.fromUri(directory.resolve(fileName));
    if (!file.existsSync()) return null;
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map<String, Object?>) {
        throw FormatException('Not an object', json);
      }
      return PrebuiltManifest.fromJson(json);
    } on FormatException catch (error) {
      throw EngineBuildError(
        'The manifest ${file.path} of the prebuilt engine of opaldb cannot be '
        'read: ${error.message}.',
      );
    }
  }

  /// The JSON of the manifest, which [PrebuiltManifest.fromJson] reads.
  Map<String, Object?> toJson() => {
    'file': file,
    'sha256': sha256,
    'bytes': bytes,
    'triple': triple,
    'sources': sources,
    if (commit != null) 'commit': commit,
  };

  /// Writes the manifest in [directory], with its fields in a fixed order
  /// and a final line break, so that the same library writes the same file.
  void write(Uri directory) {
    final json = const JsonEncoder.withIndent('  ').convert(toJson());
    File.fromUri(directory.resolve(fileName)).writeAsStringSync('$json\n');
  }
}

/// The prebuilt library of [target] in the package at [packageRoot], once
/// its bytes match the SHA-256 of its manifest, or `null` when the package
/// holds no prebuilt library for [target].
///
/// Throws an [EngineBuildError] when the library is missing, of another size
/// or of another SHA-256 than its manifest says: a library that does not
/// match is never loaded.
File? verifiedPrebuilt({
  required Uri packageRoot,
  required EngineTarget target,
}) {
  final directory = target.prebuiltDirectory(packageRoot);
  final manifest = PrebuiltManifest.read(directory);
  if (manifest == null) return null;
  final library = File.fromUri(directory.resolve(manifest.file));
  if (!library.existsSync()) {
    throw EngineBuildError(
      'The prebuilt engine of opaldb for $target is missing: '
      '${library.path} is named by its manifest but is not there. Fetch '
      'fiber_opaldb_dart again (dart pub get), or deliver the engine again from '
      'fiber_opaldb_core.',
    );
  }
  final digest = fileDigest(library);
  if (library.lengthSync() != manifest.bytes || digest != manifest.sha256) {
    throw EngineBuildError(
      'The prebuilt engine of opaldb for $target does not match its '
      'manifest: ${library.path} has the SHA-256 $digest, but '
      '${PrebuiltManifest.fileName} records ${manifest.sha256}. The file was '
      'changed or damaged; fiber_opaldb_dart refuses to load it. Fetch '
      'fiber_opaldb_dart again (dart pub get), or deliver the engine again from '
      'fiber_opaldb_core.',
    );
  }
  return library;
}

/// The SHA-256 of the bytes of [file], in lower-case hexadecimal.
String fileDigest(File file) => sha256.convert(file.readAsBytesSync()).toString();

/// The clone of `fiber_opaldb_core` beside the package at [packageRoot]:
/// `../core/`, the folder the team clones it in, else
/// `../fiber_opaldb_core/`, named like its repository, as a clone made
/// before; `../core/` when neither is there.
///
/// ```dart
/// besideCore(Uri.directory('/dev/opaldb/dart/')); // file:///dev/opaldb/core/
/// ```
Uri besideCore(Uri packageRoot) {
  for (final folder in ['../core/', '../fiber_opaldb_core/']) {
    final candidate = packageRoot.resolve(folder);
    if (Directory.fromUri(candidate).existsSync()) return candidate;
  }
  return packageRoot.resolve('../core/');
}

/// Every file of the cargo workspace at [workspace] whose change changes
/// the engine: its manifest, its lock file, its toolchain, and the manifest,
/// the build script and the sources of each of its crates; the tests of a
/// crate, its benchmarks and the prebuilt libraries are left out. The files
/// come sorted by path.
List<File> engineSources(Uri workspace) {
  final root = Directory.fromUri(workspace);
  final crates = [
    for (final entity in root.listSync())
      if (entity is Directory && File('${entity.path}/Cargo.toml').existsSync()) entity,
  ];
  final files = [
    for (final name in ['Cargo.toml', 'Cargo.lock', 'rust-toolchain.toml']) File.fromUri(workspace.resolve(name)),
    for (final crate in crates) ...[
      File('${crate.path}/Cargo.toml'),
      if (File('${crate.path}/build.rs').existsSync()) File('${crate.path}/build.rs'),
      if (Directory('${crate.path}/src').existsSync())
        for (final entity in Directory(
          '${crate.path}/src',
        ).listSync(recursive: true))
          if (entity is File) entity,
    ],
  ];
  final paths = files.map((file) => _relative(file: file, root: root)).toList();
  final order = List<int>.generate(files.length, (index) => index)
    ..sort((first, second) => paths[first].compareTo(paths[second]));
  return order.map((index) => files[index]).toList();
}

/// The digest of the sources of the cargo workspace at [workspace], the
/// SHA-256 of the path and the bytes of each file [engineSources] names.
///
/// A carriage return before a line break is left out of the bytes, so that
/// a checkout that writes Windows line breaks gives the same digest.
String sourcesDigest(Uri workspace) {
  final root = Directory.fromUri(workspace);
  final output = _DigestSink();
  final input = sha256.startChunkedConversion(output);
  for (final file in engineSources(workspace)) {
    final content = _withoutCarriageReturns(file.readAsBytesSync());
    input
      ..add(utf8.encode('${_relative(file: file, root: root)}\n${content.length}\n'))
      ..add(content);
  }
  input.close();
  return output.digest.toString();
}

/// The path of [file] under [root], with forward slashes.
String _relative({required File file, required Directory root}) {
  final rootPath = root.uri.toFilePath();
  return file.path.substring(rootPath.length).replaceAll(r'\', '/');
}

/// [bytes] without the carriage return of each `\r\n`.
List<int> _withoutCarriageReturns(List<int> bytes) {
  const carriageReturn = 13;
  const lineFeed = 10;
  return [
    for (var index = 0; index < bytes.length; index++)
      if (bytes[index] != carriageReturn || index + 1 == bytes.length || bytes[index + 1] != lineFeed) bytes[index],
  ];
}

/// The sink a chunked SHA-256 writes its digest to.
final class _DigestSink implements Sink<Digest> {
  /// The digest, once the conversion is closed.
  late Digest digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}
