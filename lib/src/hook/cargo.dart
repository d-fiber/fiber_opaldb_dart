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

/// The build of the engine of `opaldb` from its Rust sources by cargo, for
/// the contributors of opaldb and for a target the package holds no
/// prebuilt library for.
///
/// A library of Apple names itself `@rpath/libopaldb.dylib`, the name an app
/// bundle finds it by. A library of iOS is built against the oldest iOS the
/// app supports. A library of Android is linked by the clang of the Android
/// NDK for the oldest API level the app supports, with its segments aligned
/// on 16 KB pages, which Google Play requires since Android 15, and named by
/// its file name, the `DT_SONAME` the loader of Android expects; it needs the
/// C library of Android alone, no C++ runtime.
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:path/path.dart' as p;

import 'engine.dart';

/// What a machine needs to build the engine from its sources.
const String sourceBuildRequirements =
    'Building the engine from its sources needs Rust, installed with rustup '
    '(https://rustup.rs), which picks the version of '
    'the rust-toolchain.toml of fiber_opaldb_core by itself, and a C compiler: the Xcode '
    'Command Line Tools on macOS (xcode-select --install), gcc or clang on '
    'Linux, the Visual Studio Build Tools with "Desktop development with C++" '
    'on Windows. An Android target also needs the Android NDK, installed with '
    'the SDK Manager of Android Studio, and an iOS target Xcode.';

/// The page size the segments of a library of Android are aligned on.
const int androidPageSize = 16384;

/// The command of cargo in [environment], or `null` when it has none.
///
/// Cargo is `$CARGO`, then `cargo` in `$CARGO_HOME/bin`, then in
/// `~/.cargo/bin`, where rustup installs it, then on the path, since a build
/// hook does not run in a login shell.
String? findCargo(Map<String, String> environment) {
  final isWindows = Platform.isWindows;
  if (environment['CARGO'] case final cargo? when cargo.isNotEmpty) return cargo;
  final name = isWindows ? 'cargo.exe' : 'cargo';
  final separator = isWindows ? ';' : ':';
  final directories = [
    if (environment['CARGO_HOME'] case final home? when home.isNotEmpty) p.join(home, 'bin'),
    if (environment['HOME'] ?? environment['USERPROFILE'] case final home? when home.isNotEmpty)
      p.join(home, '.cargo', 'bin'),
    ...?environment['PATH']?.split(separator),
  ];
  for (final directory in directories) {
    if (directory.isEmpty) continue;
    final candidate = File(p.join(directory, name));
    if (candidate.existsSync()) return candidate.path;
  }
  return null;
}

/// The folder of the clang, the linker and the archiver of the Android NDK
/// in [environment], or `null` when the machine has no NDK.
///
/// The NDK is the one of `$ANDROID_NDK_HOME`, `$ANDROID_NDK_ROOT` or
/// `$ANDROID_NDK`, or else the newest one in the `ndk` folder of the Android
/// SDK: `$ANDROID_HOME`, `$ANDROID_SDK_ROOT`, or where Android Studio
/// installs it.
String? findAndroidToolchain(Map<String, String> environment) {
  final home = environment['HOME'] ?? environment['USERPROFILE'] ?? '';
  final ndks = [
    for (final name in ['ANDROID_NDK_HOME', 'ANDROID_NDK_ROOT', 'ANDROID_NDK'])
      if (environment[name] case final ndk? when ndk.isNotEmpty) ndk,
  ];
  final sdks = [
    for (final name in ['ANDROID_HOME', 'ANDROID_SDK_ROOT'])
      if (environment[name] case final sdk? when sdk.isNotEmpty) sdk,
    if (home.isNotEmpty) ...[p.join(home, 'Library', 'Android', 'sdk'), p.join(home, 'Android', 'Sdk')],
    if (environment['LOCALAPPDATA'] case final local? when local.isNotEmpty) p.join(local, 'Android', 'Sdk'),
  ];
  for (final sdk in sdks) {
    final folder = Directory(p.join(sdk, 'ndk'));
    if (!folder.existsSync()) continue;
    final versions = [
      for (final entity in folder.listSync())
        if (entity is Directory) entity.path,
    ]..sort(_compareVersions);
    ndks.addAll(versions.reversed);
  }
  for (final ndk in ndks) {
    final prebuilt = Directory(p.join(ndk, 'toolchains', 'llvm', 'prebuilt'));
    if (!prebuilt.existsSync()) continue;
    for (final host in prebuilt.listSync()) {
      final bin = p.join(host.path, 'bin');
      if (host is Directory && Directory(bin).existsSync()) return bin;
    }
  }
  return null;
}

/// The variables of the environment cargo builds [target] with: the
/// install name of a library of Apple, the oldest iOS [iOSVersion] of a
/// library of iOS, and for Android the tools of the NDK in
/// [androidToolchain] (see [findAndroidToolchain]) for the API level
/// [androidApi] and the alignment of the segments on [androidPageSize].
///
/// Throws an [EngineBuildError] for a target of Android without
/// [androidToolchain].
Map<String, String> targetVariables({
  required EngineTarget target,
  int iOSVersion = prebuiltIOSVersion,
  int androidApi = prebuiltAndroidApi,
  String? androidToolchain,
}) {
  final triple = target.rustTriple;
  final cargoTarget = 'CARGO_TARGET_${triple.toUpperCase().replaceAll('-', '_')}';
  final ccTarget = triple.replaceAll('-', '_');
  if (target.os == OS.macOS || target.os == OS.iOS) {
    return {
      '${cargoTarget}_RUSTFLAGS': '-C link-arg=-Wl,-install_name,@rpath/${target.libraryFileName}',
      if (target.os == OS.iOS) 'IPHONEOS_DEPLOYMENT_TARGET': '$iOSVersion.0',
    };
  }
  if (target.os != OS.android) return {};
  if (androidToolchain == null) {
    throw EngineBuildError(
      'The Android NDK was not found, which builds the engine for $target. '
      '$sourceBuildRequirements',
    );
  }
  final isWindows = Platform.isWindows;
  final clangTriple = triple.replaceFirst('armv7-', 'armv7a-');
  final clang = p.join(androidToolchain, '$clangTriple$androidApi-clang${isWindows ? '.cmd' : ''}');
  final archiver = p.join(androidToolchain, 'llvm-ar${isWindows ? '.exe' : ''}');
  return {
    '${cargoTarget}_LINKER': clang,
    '${cargoTarget}_RUSTFLAGS':
        '-C link-arg=-Wl,-z,max-page-size=$androidPageSize '
        '-C link-arg=-Wl,-soname,${target.libraryFileName}',
    'CC_$ccTarget': clang,
    'AR_$ccTarget': archiver,
  };
}

/// Compares the paths of two folders named by versions, such as
/// `28.2.13676358`, by the numbers of their versions.
int _compareVersions(String first, String second) {
  List<int> numbers(String path) =>
      path.split(RegExp(r'[/\\]')).last.split('.').map((part) => int.tryParse(part) ?? 0).toList();
  final firstNumbers = numbers(first);
  final secondNumbers = numbers(second);
  for (var index = 0; index < firstNumbers.length; index++) {
    if (index >= secondNumbers.length) return 1;
    final order = firstNumbers[index].compareTo(secondNumbers[index]);
    if (order != 0) return order;
  }
  return firstNumbers.length.compareTo(secondNumbers.length);
}

/// Builds the library of [target] from the cargo workspace at [workspace]
/// in release, with its work kept in [targetDirectory], and returns it.
///
/// [reason] says why the engine is built from its sources; it begins the
/// message of the [EngineBuildError] thrown when cargo is missing or fails,
/// which says what the machine needs. [variables] are added to the
/// environment of cargo, as [targetVariables] gives them.
Future<File> buildFromSource({
  required Uri workspace,
  required Uri targetDirectory,
  required EngineTarget target,
  required String reason,
  Map<String, String> variables = const {},
  Map<String, String>? environment,
}) async {
  final triple = target.rustTriple;
  final cargo = findCargo(environment ?? Platform.environment);
  if (cargo == null) {
    throw EngineBuildError(
      '$reason, but cargo was not found. $sourceBuildRequirements',
    );
  }
  final ProcessResult result;
  try {
    result = await Process.run(
      cargo,
      [
        'build',
        '--release',
        '--locked',
        '--manifest-path',
        workspace.resolve('Cargo.toml').toFilePath(),
        '--package',
        'opaldb-ffi',
        '--target-dir',
        targetDirectory.toFilePath(),
        '--target',
        triple,
      ],
      workingDirectory: workspace.toFilePath(),
      environment: variables,
    );
  } on ProcessException catch (error) {
    throw EngineBuildError(
      '$reason, but cargo ($cargo) could not be started: ${error.message}. '
      '$sourceBuildRequirements',
    );
  }
  if (result.exitCode != 0) {
    throw EngineBuildError(
      '$reason, but cargo failed. $sourceBuildRequirements\n'
      'cargo wrote:\n${result.stderr}',
    );
  }
  return File.fromUri(
    targetDirectory.resolve('$triple/release/${target.libraryFileName}'),
  );
}
