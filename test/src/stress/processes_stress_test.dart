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

@Timeout(Duration(minutes: 3))
@Tags(['engine'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// The path of the program the processes of these tests run.
final _child = p.join('test', 'src', 'stress', 'library_child.dart');

/// The program of [_child] compiled with the native engine beside it, once
/// for every test: two `dart run` started at once both bundle the engine
/// into the same folder of the package, and one of them may read the
/// library the other is still copying.
late final String _program;

/// Runs [_program] with [arguments] in a process of its own, and completes
/// once it ended, failing the test when it did not end well.
Future<void> runChild(List<String> arguments) async {
  final result = await Process.run(_program, arguments);
  expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
}

/// The titles of the books of the library in [folder], read by a writer of
/// its own, or by the one writer of a tree that does not merge.
Future<List<String>> titlesIn(String folder, {OdbWriter? writer}) async {
  final library = Library();
  addTearDown(library.dispose);
  expect(await library.initialize(path: folder, writer: writer), isTrue);
  return [
    for (final book in library.bookstore.getSync().books) book.title.value.text.value,
  ];
}

void main() {
  useTestEngine();
  late Directory folder;
  late Directory build;

  setUpAll(() async {
    build = Directory.systemTemp.createTempSync('opaldb_child');
    final result = await Process.run(Platform.resolvedExecutable, [
      'build',
      'cli',
      '-t',
      _child,
      '-o',
      build.path,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    _program = p.join(build.path, 'bundle', 'bin', 'library_child');
  });
  tearDownAll(() => removeFolder(build));

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_processes');
  });
  tearDown(() => removeFolder(folder));

  test(
    'two processes of two writers adding to one folder at once keep every '
    'book',
    () async {
      // Arrange
      final ray = await OdbWriter.generate();
      final ana = await OdbWriter.generate();
      final first = Library();
      addTearDown(first.dispose);
      await first.initialize(path: folder.path, writer: ray);
      await first.bookstore.save(first.bookstore.getSync()..name.set('shop'));

      // Act
      await Future.wait([
        runChild([folder.path, 'add', 'ray', '40', ray.privateKey]),
        runChild([folder.path, 'add', 'ana', '40', ana.privateKey]),
      ]);

      // Assert
      final titles = await titlesIn(
        folder.path,
        writer: await OdbWriter.generate(),
      );
      expect(titles.where((title) => title.startsWith('ray-')), [
        for (var index = 0; index < 40; index++) 'ray-$index',
      ]);
      expect(titles.where((title) => title.startsWith('ana-')), [
        for (var index = 0; index < 40; index++) 'ana-$index',
      ]);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'two processes of one writer adding to one folder at once keep every '
    'book',
    () async {
      // Arrange
      final ray = await OdbWriter.generate();

      // Act
      await Future.wait([
        runChild([folder.path, 'add', 'one', '40', ray.privateKey]),
        runChild([folder.path, 'add', 'two', '40', ray.privateKey]),
      ]);

      // Assert
      final titles = await titlesIn(folder.path, writer: ray);
      expect(titles, hasLength(80));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'two processes of a tree that does not merge, counting by update at '
    'once, lose no count',
    () async {
      // Act
      await Future.wait([
        runChild([folder.path, 'count', 'one', '40']),
        runChild([folder.path, 'count', 'two', '40']),
      ]);

      // Assert
      final library = Library();
      addTearDown(library.dispose);
      expect(await library.initialize(path: folder.path), isTrue);
      expect(library.bookstore.getSync().name.value, '80');
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'a process killed while it saves leaves a journal that reads, holding '
    'every save it finished',
    () async {
      for (var round = 0; round < 6; round++) {
        // Arrange
        final before = Directory(folder.path).existsSync() ? await titlesIn(folder.path) : <String>[];
        final process = await Process.start(_program, [
          folder.path,
          'forever',
          'r$round',
          '0',
        ]);
        final ready = Completer<void>();
        process.stdout.transform(utf8.decoder).listen((text) => ready.isCompleted ? null : ready.complete());
        unawaited(process.stderr.drain<void>());
        await ready.future;
        await Future<void>.delayed(Duration(milliseconds: 20 + 37 * round));

        // Act
        process.kill(ProcessSignal.sigkill);
        await process.exitCode;

        // Assert
        final after = await titlesIn(folder.path);
        expect(after.take(before.length), before, reason: 'round $round');
        final added = after.skip(before.length).toList();
        expect(added, [
          for (var index = 0; index < added.length; index++) 'r$round-$index',
        ]);
        expect(added, isNotEmpty);
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
