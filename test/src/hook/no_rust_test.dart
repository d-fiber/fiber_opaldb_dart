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

@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:fiber_opaldb_dart/src/hook/cargo.dart';
import 'package:fiber_opaldb_dart/src/hook/engine.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Runs the example of the library in a project of its own that depends on
/// fiber_opaldb_dart by path, on a machine without Rust: cargo is on no
/// path of the environment, so the engine can only come prebuilt.
void main() {
  final packageRoot = Directory.current.uri;
  final host = EngineTarget(os: OS.current, architecture: Architecture.current);
  final isPrebuilt = PrebuiltManifest.read(host.prebuiltDirectory(packageRoot)) != null;

  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('fiber_opaldb_no_rust'));
  tearDown(() => project.deleteSync(recursive: true));

  test(
    'a project runs fiber_opaldb_dart without Rust',
    skip: isPrebuilt ? false : 'no prebuilt engine for $host',
    () async {
      final home = Directory(p.join(project.path, 'home'))..createSync();
      final temporary = Directory(p.join(project.path, 'tmp'))..createSync();
      final app = Directory(p.join(project.path, 'app'))..createSync();
      File(p.join(app.path, 'pubspec.yaml')).writeAsStringSync(
        'name: no_rust\n'
        'publish_to: none\n'
        'environment:\n'
        '  sdk: ^3.11.0\n'
        'dependencies:\n'
        '  fiber_opaldb_dart:\n'
        '    path: ${p.current}\n'
        '  path: any\n',
      );
      _copy(from: Directory('example'), to: Directory(p.join(app.path, 'bin')));

      final environment = _withoutRust(home: home, temporary: temporary);
      expect(findCargo(environment), isNull);
      if (!Platform.isWindows) {
        final which = Process.runSync(
          '/bin/sh',
          ['-c', 'command -v cargo rustc cc'],
          environment: environment,
          includeParentEnvironment: false,
        );
        expect(which.stdout, isNot(contains('cargo')));
        expect(which.stdout, isNot(contains('rustc')));
      }

      final dart = Platform.resolvedExecutable;
      final get = await Process.run(
        dart,
        ['pub', 'get', '--offline'],
        workingDirectory: app.path,
        environment: environment,
        includeParentEnvironment: false,
      );
      expect(get.exitCode, 0, reason: '${get.stdout}${get.stderr}');

      final run = await Process.run(
        dart,
        ['run', 'bin/main.dart'],
        workingDirectory: app.path,
        environment: environment,
        includeParentEnvironment: false,
      );
      expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
      expect(run.stdout, contains('--- .nodes${p.separator}'));
      expect(run.stdout, contains('the loan runs until 2026-12-15'));
    },
  );
}

/// The environment of a machine without Rust: the path holds the folder of
/// `dart` and the folders of the system, the home is [home], empty, and the
/// temporary folder is [temporary]; the pub cache stays the one of this
/// machine, so that `pub get` needs no network.
Map<String, String> _withoutRust({
  required Directory home,
  required Directory temporary,
}) {
  final parent = Platform.environment;
  final pubCache =
      parent['PUB_CACHE'] ??
      (Platform.isWindows ? p.join(parent['LOCALAPPDATA']!, 'Pub', 'Cache') : p.join(parent['HOME']!, '.pub-cache'));
  final dartFolder = p.dirname(Platform.resolvedExecutable);
  return {
    'PUB_CACHE': pubCache,
    'HOME': home.path,
    'TMPDIR': temporary.path,
    if (Platform.isWindows) ...{
      'PATH': '$dartFolder;${parent['SYSTEMROOT']}\\System32',
      'SYSTEMROOT': parent['SYSTEMROOT']!,
      'USERPROFILE': home.path,
      'LOCALAPPDATA': parent['LOCALAPPDATA']!,
      'TEMP': temporary.path,
      'TMP': temporary.path,
    } else
      'PATH': '$dartFolder:/usr/bin:/bin',
  };
}

/// Copies the Dart files of [from] to [to], keeping their folders.
void _copy({required Directory from, required Directory to}) {
  for (final entity in from.listSync(recursive: true)) {
    if (entity is! File || p.extension(entity.path) != '.dart') continue;
    final target = File(
      p.join(to.path, p.relative(entity.path, from: from.path)),
    );
    target.parent.createSync(recursive: true);
    entity.copySync(target.path);
  }
}
