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

/// The build hook of `fiber_opaldb_dart`, which hands the native library of the
/// engine of opaldb to the Dart build.
///
/// The library is the cdylib `opaldb` of the crate `opaldb-ffi`, the C
/// interface of the cargo workspace of `fiber_opaldb_core`, and the code
/// asset `package:fiber_opaldb_dart/native`, which every binding of the
/// library names. A project that depends on `fiber_opaldb_dart`
/// needs neither Rust nor a C compiler: the package holds the library
/// already compiled for every desktop target, for iOS, its simulators and
/// Android, in `native/prebuilt/<target>/`, delivered by the pull requests
/// of `fiber_opaldb_core`, and the hook hands over the one of the target of
/// the build once its bytes match the SHA-256 of its manifest. A library
/// that does not match is refused, never loaded, and so is a target with
/// no library or an app that supports an older iOS or Android than the
/// libraries do (iOS 15, Android API 24, the oldest a Flutter app
/// supports).
///
/// The hook never compiles, except for the developers of the engine, who
/// ask for it in the `pubspec.yaml` of the root package of the build:
///
/// ```yaml
/// hooks:
///   user_defines:
///     fiber_opaldb_dart:
///       source_build: true
///       core_path: ../core
/// ```
///
/// `core_path` is the clone of `fiber_opaldb_core`, from the folder of that
/// `pubspec.yaml`. When it is left out, the hook takes `../core`, as
/// `tool/dev_setup.sh` lays the two repositories side by side in `dart` and
/// `core`, or `../fiber_opaldb_core` for a clone named like its
/// repository (see [besideCore]). Cargo then
/// compiles in release into the shared output directory of the hook, where
/// it keeps its work from one build to the next, and the hook names every
/// source of the workspace, so that Dart runs it again only when one of
/// them changes. When cargo is missing or fails, the build stops with a
/// message that says what to install.
///
/// Dart runs this hook before `dart run`, `dart test` and `dart build`, so a
/// package that depends on `fiber_opaldb_dart` gets the library of its own target
/// without a step of its own.
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:fiber_opaldb_dart/src/hook/cargo.dart';
import 'package:fiber_opaldb_dart/src/hook/engine.dart';
import 'package:hooks/hooks.dart';

/// The user-define that asks for a build of the engine from its sources.
const String _sourceBuild = 'source_build';

/// The user-define that names the clone of `fiber_opaldb_core`.
const String _corePath = 'core_path';

/// Adds the library of the target of the build as the code asset
/// `package:fiber_opaldb_dart/native`, which every binding of the library names.
Future<void> main(List<String> arguments) => build(arguments, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final code = input.config.code;
  final target = EngineTarget.of(code);
  final isSourceBuild = input.userDefines[_sourceBuild] == true;
  final File library;
  if (isSourceBuild) {
    final workspace = Directory.fromUri(
      input.userDefines.path(_corePath) ?? besideCore(input.packageRoot),
    ).uri;
    library = await buildFromSource(
      workspace: workspace,
      targetDirectory: input.outputDirectoryShared.resolve('cargo/'),
      target: target,
      variables: _variables(code: code, target: target),
      reason:
          'fiber_opaldb_dart builds its engine from the sources of ${workspace.toFilePath()} because '
          'hooks.user_defines.fiber_opaldb_dart.$_sourceBuild is true',
    );
    output.dependencies.addAll(engineSources(workspace).map((source) => source.uri).toList());
  } else {
    final refusal = prebuiltRefusal(code);
    if (refusal != null) throw EngineBuildError('fiber_opaldb_dart cannot run here: $refusal.');
    final prebuilt = verifiedPrebuilt(packageRoot: input.packageRoot, target: target);
    if (prebuilt == null) {
      throw EngineBuildError(
        'fiber_opaldb_dart holds no engine for $target. The engine is delivered for '
        '${EngineTarget.all.join(', ')}.',
      );
    }
    library = prebuilt;
    output.dependencies.addAll([
      target.prebuiltDirectory(input.packageRoot).resolve(PrebuiltManifest.fileName),
      prebuilt.uri,
    ]);
  }
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: 'native',
      linkMode: DynamicLoadingBundled(),
      file: library.uri,
    ),
  );
});

/// The variables of the environment cargo builds [target] with for the
/// build [code] is configured for: the oldest iOS or Android API level the
/// app supports, and the NDK the Dart build names, or else the one of the
/// machine.
Map<String, String> _variables({
  required CodeConfig code,
  required EngineTarget target,
}) {
  final isAndroid = target.os == OS.android;
  final compiler = isAndroid ? code.cCompiler?.compiler : null;
  return targetVariables(
    target: target,
    iOSVersion: target.os == OS.iOS ? code.iOS.deploymentVersion.major : prebuiltIOSVersion,
    androidApi: isAndroid ? code.android.targetNdkApi : prebuiltAndroidApi,
    androidToolchain: !isAndroid
        ? null
        : compiler != null
        ? File.fromUri(compiler).parent.path
        : findAndroidToolchain(Platform.environment),
  );
}
