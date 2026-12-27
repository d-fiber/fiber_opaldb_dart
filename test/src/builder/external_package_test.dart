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

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/test_engine.dart';

/// Copies every file of [source] into [target], keeping their places.
void copyFolder({required Directory source, required Directory target}) {
  for (final entity in source.listSync(recursive: true)) {
    if (entity is! File) continue;
    final copy = File(p.join(target.path, p.relative(entity.path, from: source.path)));
    copy.parent.createSync(recursive: true);
    entity.copySync(copy.path);
  }
}

void main() {
  useTestEngine();
  test(
    'the generated code of a package that depends on opaldb analyzes without an issue',
    () {
      // Arrange
      final packageRoot = Directory.current.path;
      final root = Directory.systemTemp.createTempSync('opaldb_external');
      addTearDown(() => root.deleteSync(recursive: true));
      copyFolder(
        source: Directory(p.join(packageRoot, 'example')),
        target: Directory(p.join(root.path, 'lib', 'example')),
      );
      copyFolder(
        source: Directory(p.join(packageRoot, 'test', 'src', 'builder', 'models')),
        target: Directory(p.join(root.path, 'lib', 'models')),
      );
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        [
          'name: opaldb_external',
          'publish_to: none',
          'environment:',
          '  sdk: ^3.11.0',
          'dependencies:',
          '  fiber_opaldb_dart:',
          "    path: '$packageRoot'",
          '  path: any',
          '',
        ].join('\n'),
      );
      final dart = Platform.resolvedExecutable;
      final get = Process.runSync(dart, ['pub', 'get', '--offline'], workingDirectory: root.path);
      expect(get.exitCode, 0, reason: '${get.stdout}${get.stderr}');

      // Act
      final analyze = Process.runSync(dart, ['analyze', '--fatal-infos'], workingDirectory: root.path);

      // Assert
      expect(analyze.exitCode, 0, reason: '${analyze.stdout}${analyze.stderr}');
      expect('${analyze.stdout}', contains('No issues found!'));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
