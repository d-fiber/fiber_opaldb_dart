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

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/disk/write_lock.dart';
import 'package:fiber_opaldb_dart/src/engine/odb_engine.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

final class Holding {
  final int from;
  final int to;

  const Holding({required this.from, required this.to});

  bool overlaps(Holding other) => from < other.to && other.from < to;
}

Future<Holding> holdInAnIsolate(String path) => Isolate.run(() async {
  late int from;
  await WriteLock(path).hold(() async {
    from = DateTime.now().microsecondsSinceEpoch;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  return Holding(from: from, to: DateTime.now().microsecondsSinceEpoch);
});

/// Takes the lock of [path] as another program would, at once, and gives
/// the number that names it, or `null` when a holder has it.
int? takeAsAnother(String path) {
  final held = Uint64List(1);
  return OdbEngine.current.takeLock(path: path, held: held) == 1 ? held[0] : null;
}

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_lock'));
  tearDown(() => removeFolder(folder));

  test('two isolates of one program never hold one lock at once', tags: 'engine', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    final [first, second] = await Future.wait([
      holdInAnIsolate(path),
      holdInAnIsolate(path),
    ]);
    expect(first.overlaps(second), isFalse);
  });

  test('two isolates never hold one tree under two spellings', tags: 'engine', () async {
    // Arrange
    final tree = Directory(p.join(folder.path, 'Caf\u00e9-Tree'))..createSync();
    final spellings = [
      p.join(folder.path, 'Cafe\u0301-Tree'),
      p.join(folder.path, 'caf\u00e9-tree'),
      p.join(folder.path, 'CAF\u00c9-TREE'),
    ].where((path) => Directory(path).existsSync()).toList();

    // Act
    final holdings = await Future.wait([
      holdInAnIsolate(p.join(tree.path, 'bookstore.xml')),
      for (final spelling in spellings) holdInAnIsolate(p.join(spelling, 'bookstore.xml')),
    ]);

    // Assert
    if (Platform.isMacOS) expect(spellings, hasLength(3));
    for (var first = 0; first < holdings.length; first++) {
      for (var second = first + 1; second < holdings.length; second++) {
        expect(holdings[first].overlaps(holdings[second]), isFalse);
      }
    }
  });

  test('gives one lock to every spelling of one file in an isolate', () {
    // Arrange
    final tree = Directory(p.join(folder.path, 'Caf\u00e9'))..createSync();
    final link = Link(p.join(folder.path, 'link'))..createSync(tree.path);

    // Act
    final composed = WriteLock(p.join(tree.path, 'a.xml'));
    final linked = WriteLock(p.join(link.path, 'a.xml'));

    // Assert
    expect(identical(composed, linked), isTrue);
    if (Platform.isMacOS) {
      final decomposed = WriteLock(p.join(folder.path, 'cafe\u0301', 'a.xml'));
      expect(identical(composed, decomposed), isTrue);
    }
  });

  test('two holders of one isolate take turns', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    final order = <String>[];
    await Future.wait([
      WriteLock(path).hold(() async {
        order.add('first in');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        order.add('first out');
      }),
      WriteLock(path).hold(() => order.add('second')),
    ]);
    expect(order, ['first in', 'first out', 'second']);
  });

  test('lets the code its holder awaits take it again, and no code after it', () async {
    // Arrange
    final lock = WriteLock(p.join(folder.path, 'bookstore.xml'));
    final order = <String>[];
    late void Function() later;
    final outside = Completer<Future<void>>();

    // Act
    await lock.hold(() async {
      await lock.hold(() => order.add('inner'));
      later = () => outside.complete(lock.hold<void>(() => order.add('later')));
      final waiting = Zone.root.run(() => lock.hold(() => order.add('outside')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      order.add('outer out');
      unawaited(waiting);
    });
    later();
    await (await outside.future);

    // Assert
    expect(order, ['inner', 'outer out', 'outside', 'later']);
  });

  test('gives the lock back when the action fails', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    await expectLater(
      WriteLock(path).hold(() => throw StateError('failed')),
      throwsStateError,
    );
    expect(await WriteLock(path).hold(() => 'held again'), 'held again');
  });

  test(
    'keeps the lock files of a tree in its local folder, which git ignores',
    () async {
      // Arrange
      final tree = p.join(folder.path, 'my.library');
      await Process.run('git', ['init', '--quiet', tree]);

      // Act
      await WriteLock(WriteLock.fileOf(tree, name: 'journal.a')).hold(() {});
      final status = await Process.run('git', [
        'status',
        '--porcelain',
        '--untracked-files=all',
      ], workingDirectory: tree);

      // Assert
      expect(
        File(
          p.join(tree, '.opaldb', 'local', 'locks', 'journal.a.lock'),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(p.join(tree, '.opaldb', 'local', '.gitignore')).readAsStringSync(),
        '*\n',
      );
      expect(status.stdout, isEmpty);
    },
  );

  test('another program waits for the lock this one holds', tags: 'engine', () async {
    // Arrange
    final path = WriteLock.fileOf(folder.path, name: 'journal.a');
    final script = (await Isolate.resolvePackageUri(
      Uri.parse('package:fiber_opaldb_dart/fiber_opaldb_dart.dart'),
    ))!.resolve('../test/src/support/hold_lock.dart');
    final other = await Process.start(Platform.resolvedExecutable, [
      'run',
      script.toFilePath(),
      path,
      '1500',
    ]);
    final lines = other.stdout.transform(utf8.decoder).transform(const LineSplitter());
    final held = Completer<void>();
    final listening = lines.listen((line) {
      if (line == 'held' && !held.isCompleted) held.complete();
    });

    // Act
    await held.future.timeout(const Duration(minutes: 2));
    final asked = DateTime.now();
    await WriteLock(path).hold(() {});
    final waited = DateTime.now().difference(asked);

    // Assert
    expect(await other.exitCode, 0);
    await listening.cancel();
    expect(waited, greaterThan(const Duration(milliseconds: 500)));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('locks again, before a write, a lock file git clean removed while it was held', () async {
    // Arrange
    final tree = p.join(folder.path, 'my.library');
    final path = WriteLock.fileOf(tree, name: 'journal.a');
    int? other;

    // Act
    await WriteLock(path).hold(() {
      Directory(p.join(tree, '.opaldb', 'local')).deleteSync(recursive: true);
      WriteLock.keepHeld();
      other = takeAsAnother(path);
    });

    // Assert
    expect(other, isNull);
    expect(File(path).existsSync(), isTrue);
    expect(File(p.join(tree, '.opaldb', 'local', '.gitignore')).readAsStringSync(), '*\n');
    final after = takeAsAnother(path);
    expect(after, isNotNull);
    OdbEngine.current.giveBackLock(after!);
  });

  test('refuses a write once git clean removed the lock held and another program took it', () async {
    // Arrange
    final tree = p.join(folder.path, 'my.library');
    final path = WriteLock.fileOf(tree, name: 'journal.a');
    int? other;

    // Act
    final holding = WriteLock(path).hold(() {
      Directory(p.join(tree, '.opaldb', 'local')).deleteSync(recursive: true);
      other = takeAsAnother(path);
      WriteLock.keepHeld();
    });

    // Assert
    await expectLater(
      holding,
      throwsA(isA<FileSystemException>().having((error) => error.message, 'message', contains('nothing was written'))),
    );
    expect(other, isNotNull);
    OdbEngine.current.giveBackLock(other!);
  });

  test(
    'a save in a transaction writes nothing once git clean removed the lock and another program took it',
    () async {
      // Arrange
      final tree = p.join(folder.path, 'my.library');
      Directory(tree).createSync();
      final library = await Library.initialize(path: tree, writer: await OdbWriter.generate());
      addTearDown(library.dispose);
      await library.bookstore.save(Bookstore()..name.set('Before'));
      await library.flush();
      String journals() => [
        for (final entity in Directory(p.join(tree, '.nodes')).listSync()..sort((a, b) => a.path.compareTo(b.path)))
          if (entity is File) '${p.basename(entity.path)}:${entity.lengthSync()}',
      ].join(',');
      final before = journals();
      int? other;

      // Act
      final saving = library.transaction((tx) async {
        final locks = Directory(p.join(tree, '.opaldb', 'local', 'locks'));
        final path = locks.listSync().whereType<File>().single.path;
        Directory(p.join(tree, '.opaldb', 'local')).deleteSync(recursive: true);
        other = takeAsAnother(path);
        await tx.bookstore.save(Bookstore()..name.set('After'));
      });

      // Assert
      await expectLater(saving, throwsA(isA<FileSystemException>()));
      expect(journals(), before);
      OdbEngine.current.giveBackLock(other!);
      await library.bookstore.save(Bookstore()..name.set('Again'));
      expect(library.bookstore.getSync().name.value, 'Again');
      expect(File(p.join(tree, '.opaldb', 'local', '.gitignore')).readAsStringSync(), '*\n');
    },
  );
}
