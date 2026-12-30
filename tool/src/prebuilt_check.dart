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

/// The check of the prebuilt libraries of the engine of `opaldb` against
/// the sources of the engine and against what their systems ask of them.
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';

import 'package:fiber_opaldb_dart/src/hook/cargo.dart';
import 'package:fiber_opaldb_dart/src/hook/engine.dart';

import 'library_format.dart';

/// The prebuilt library of one target, as the check finds it.
final class PrebuiltState {
  /// The target of the library.
  final EngineTarget target;

  /// The manifest of the library.
  final PrebuiltManifest manifest;

  /// Whether the library is there with the size and the SHA-256 of its
  /// manifest.
  final bool isIntact;

  /// Whether the library was built from the current sources of the engine,
  /// or the check compared no sources, without a clone of
  /// `fiber_opaldb_core`.
  final bool isFresh;

  /// How the library breaks what its system asks of it, as [libraryFlaws]
  /// finds it; empty for a library without a flaw.
  final List<String> flaws;

  /// The state of the library of [target], described by [manifest], whose
  /// bytes match it when [isIntact], whose sources are the current ones
  /// when [isFresh], and that breaks the rules of its system in [flaws].
  const PrebuiltState({
    required this.target,
    required this.manifest,
    required this.isIntact,
    required this.isFresh,
    required this.flaws,
  });
}

/// The prebuilt libraries of the package at [packageRoot], one for each
/// folder of `native/prebuilt/` that holds a manifest, sorted by target,
/// compared with the sources of the clone of `fiber_opaldb_core` at [core]
/// when it is given.
List<PrebuiltState> prebuiltStates({required Uri packageRoot, Uri? core}) {
  final current = core == null ? null : sourcesDigest(core);
  final prebuilt = Directory.fromUri(packageRoot.resolve('native/prebuilt/'));
  if (!prebuilt.existsSync()) return [];
  final names = [
    for (final entity in prebuilt.listSync())
      if (entity is Directory) entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
  ]..sort();
  return [
    for (final name in names)
      if (_state(
            packageRoot: packageRoot,
            target: EngineTarget.parse(name),
            sources: current,
          )
          case final state?)
        state,
  ];
}

/// The targets the package at [packageRoot] holds no prebuilt library for.
List<EngineTarget> missingTargets(Uri packageRoot) => [
  for (final target in EngineTarget.all)
    if (PrebuiltManifest.read(target.prebuiltDirectory(packageRoot)) == null) target,
];

/// The state of the library of [target] in the package at [packageRoot]
/// against the digest [sources] of the current sources, or `null` when the
/// package holds no manifest for [target].
PrebuiltState? _state({
  required Uri packageRoot,
  required EngineTarget target,
  required String? sources,
}) {
  final directory = target.prebuiltDirectory(packageRoot);
  final manifest = PrebuiltManifest.read(directory);
  if (manifest == null) return null;
  final library = File.fromUri(directory.resolve(manifest.file));
  final isIntact =
      library.existsSync() && library.lengthSync() == manifest.bytes && fileDigest(library) == manifest.sha256;
  return PrebuiltState(
    target: target,
    manifest: manifest,
    isIntact: isIntact,
    isFresh: sources == null || manifest.sources == sources,
    flaws: isIntact ? libraryFlaws(target: target, library: library) : [],
  );
}

/// How [library], built for [target], breaks what its system asks of it.
///
/// A library of Android must align each of its segments on 16 KB pages, as
/// Google Play requires since Android 15, and need no C++ runtime of its
/// own, `libc++_shared.so`, which an app would have to ship. A library of
/// Apple must be named `@rpath/<file>`, so that an app bundle finds it, and
/// built for its platform: an iPhone, the simulator or macOS; a library of
/// iOS must run on iOS [prebuiltIOSVersion].
List<String> libraryFlaws({
  required EngineTarget target,
  required File library,
}) {
  try {
    if (target.os == OS.android) {
      final elf = ElfLibrary.read(library);
      return [
        for (final alignment in elf.loadAlignments)
          if (alignment < androidPageSize) 'a segment is aligned on $alignment bytes, not $androidPageSize',
        for (final name in elf.needed)
          if (name.startsWith('libc++')) 'it needs $name',
      ];
    }
    if (target.os == OS.iOS || target.os == OS.macOS) {
      final machO = MachOLibrary.read(library);
      final platform = target.os == OS.macOS
          ? MachOLibrary.macOS
          : target.isSimulator
          ? MachOLibrary.iOSSimulator
          : MachOLibrary.iOS;
      final installName = '@rpath/${target.libraryFileName}';
      return [
        if (machO.installName != installName) 'it is named ${machO.installName}, not $installName',
        if (machO.platform != platform) 'it is built for the platform ${machO.platform}, not $platform',
        if (target.os == OS.iOS && machO.minimumVersion > prebuiltIOSVersion)
          'it needs iOS ${machO.minimumVersion}, not $prebuiltIOSVersion',
      ];
    }
  } on FormatException catch (error) {
    return ['it cannot be read: ${error.message}'];
  }
  return [];
}
