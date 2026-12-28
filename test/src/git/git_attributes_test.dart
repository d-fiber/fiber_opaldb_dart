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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file_place.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late GitClone clone;

  setUp(() {
    sandbox = GitSandbox();
    clone = sandbox.clone(name: 'a');
  });

  tearDown(() {
    OdbTreeFile.stateRoot = null;
    sandbox.delete();
  });

  File attributesIn(String folder) => File(p.join(folder, '.gitattributes'));

  Future<Library> openFile(String path) async {
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final library = await Library.initialize(path: path, storage: const OdbStorage.file());
    addTearDown(library.dispose);
    return library;
  }

  Future<void> save({required Library library, required String name}) async {
    if (library.bookstore.isExisting) {
      await library.bookstore.update((bookstore) => bookstore.name.set(name));
    } else {
      await library.bookstore.save(Bookstore()..name.set(name));
    }
    await library.flush();
  }

  group('the line of a tree file', () {
    test('comes back at the next write of the same session once removed from .gitattributes', () async {
      // Arrange
      final attributes = attributesIn(clone.path);
      final library = await openFile(p.join(clone.path, 'shop.library'));
      await save(library: library, name: 'one');
      attributes.writeAsStringSync('*.png binary\n');

      // Act
      await save(library: library, name: 'two');

      // Assert
      expect(attributes.readAsStringSync(), '*.png binary\n/shop.library merge=union text eol=lf\n');
    });

    test('comes back at the next write once the whole .gitattributes is removed', () async {
      // Arrange
      final attributes = attributesIn(clone.path);
      final library = await openFile(p.join(clone.path, 'shop.library'));
      await save(library: library, name: 'one');
      attributes.deleteSync();

      // Act
      await save(library: library, name: 'two');

      // Assert
      expect(attributes.readAsStringSync(), '/shop.library merge=union text eol=lf\n');
    });

    test('keeps every other line of .gitattributes, in its order, when it comes back', () async {
      // Arrange
      final attributes = attributesIn(clone.path);
      final library = await openFile(p.join(clone.path, 'shop.library'));
      await save(library: library, name: 'one');
      attributes.writeAsStringSync('# assets\n*.png binary\n\n/other.forge merge=union text eol=lf\n*.svg text');

      // Act
      await save(library: library, name: 'two');

      // Assert
      expect(
        attributes.readAsStringSync(),
        '# assets\n*.png binary\n\n/other.forge merge=union text eol=lf\n*.svg text\n'
        '/shop.library merge=union text eol=lf\n',
      );
    });

    test('leaves .gitattributes untouched by the writes that find the line in place', () async {
      // Arrange
      final attributes = attributesIn(clone.path);
      final library = await openFile(p.join(clone.path, 'shop.library'));
      await save(library: library, name: 'zero');
      final before = attributes.statSync();

      // Act
      for (var index = 0; index < 20; index++) {
        await save(library: library, name: 'save $index');
      }

      // Assert
      final after = attributes.statSync();
      expect(after.modified, before.modified);
      expect(after.changed, before.changed);
      expect(attributes.readAsStringSync(), '/shop.library merge=union text eol=lf\n');
    });

    test('is written once for a name git reads quoted, whatever the number of sessions', () async {
      // Arrange
      final path = p.join(clone.path, 'my shop.library');
      final first = await openFile(path);
      await save(library: first, name: 'one');
      await first.dispose();
      final second = await openFile(path);

      // Act
      await save(library: second, name: 'two');
      attributesIn(clone.path).writeAsStringSync('*.png binary\n');
      await save(library: second, name: 'three');
      await save(library: second, name: 'four');

      // Assert
      expect(attributesIn(clone.path).readAsStringSync(), '*.png binary\n"/my shop.library" merge=union text eol=lf\n');
      expect(clone.git(arguments: ['check-attr', 'merge', '--', 'my shop.library']), contains('merge: union'));
    });

    test('costs a stat, not a read, at each write that finds it in place', tags: 'performance', () {
      // Arrange
      final place = TreeFilePlace.of(p.join(clone.path, 'shop.library'))..ensureGitAttributes();
      final clock = Stopwatch()..start();

      // Act
      for (var index = 0; index < 100000; index++) {
        place.ensureGitAttributes();
      }

      // Assert
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
      expect(attributesIn(clone.path).readAsStringSync(), '/shop.library merge=union text eol=lf\n');
    });

    test('is never written outside of a git work tree', () async {
      // Arrange
      final outside = Directory.systemTemp.createTempSync('opaldb_attributes');
      addTearDown(() => removeFolder(outside));
      OdbTreeFile.stateRoot = p.join(outside.path, 'cache');
      final library = await openFile(p.join(outside.path, 'project', 'shop.library'));

      // Act
      await save(library: library, name: 'one');
      await save(library: library, name: 'two');

      // Assert
      expect(attributesIn(p.join(outside.path, 'project')).existsSync(), isFalse);
    });
  });

  group('the git files of a folder tree', () {
    test('come back at the next write of the same session once removed', () async {
      // Arrange
      final folder = p.join(clone.path, 'shop.library');
      final library = await Library.initialize(path: folder);
      addTearDown(library.dispose);
      await library.create(
        bookstore: const BookstoreOf(name: 'one'),
        shelves: const ShelvesOf(main: ShelfOf(label: 'main')),
      );
      await library.flush();
      for (final path in NodeStore.gitFiles.keys) {
        File(p.join(folder, path)).deleteSync();
      }

      // Act
      await save(library: library, name: 'two');

      // Assert
      for (final path in NodeStore.gitFiles.keys) {
        expect(File(p.join(folder, path)).existsSync(), isTrue, reason: path);
      }
    });
  });

  group('OdbTreeFile.delete', () {
    test('removes the file, its line, an empty .gitattributes and the state of the clone', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();
      final state = TreeFilePlace.of(path).folder;

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(Directory(state).existsSync(), isFalse);
      expect(File(path).existsSync(), isFalse);
      expect(attributesIn(clone.path).existsSync(), isFalse);
      expect(Directory(p.join(clone.path, '.git', 'opaldb')).listSync(), isEmpty);
    });

    test('takes out the line of the file alone, every other line kept in its order', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();
      final attributes = attributesIn(clone.path)
        ..writeAsStringSync(
          '# merged\n/other.forge merge=union text eol=lf\n/shop.library merge=union text eol=lf\n\n*.png binary\n'
          'shop.library -diff\n',
        );

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(attributes.readAsStringSync(), '# merged\n/other.forge merge=union text eol=lf\n\n*.png binary\n');
    });

    test('takes out the quoted line of a name with a space', () async {
      // Arrange
      final path = p.join(clone.path, 'my "shop".library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();
      final attributes = attributesIn(clone.path);
      attributes.writeAsStringSync('*.png binary\n${attributes.readAsStringSync()}');

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(File(path).existsSync(), isFalse);
      expect(attributes.readAsStringSync(), '*.png binary\n');
    });

    test('refuses while a tree on the file is open, and removes nothing', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');

      // Act
      final deleting = OdbTreeFile.delete(path);

      // Assert
      await expectLater(deleting, throwsA(isA<OdbDeleteRefused>()));
      expect(File(path).existsSync(), isTrue);
      expect(attributesIn(clone.path).existsSync(), isTrue);
      expect(Directory(TreeFilePlace.of(path).folder).existsSync(), isTrue);
    });

    test('refuses while a tree on another section of the file is open', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      File(path).createSync();
      final theme = await Library.initialize(
        path: path,
        storage: const OdbStorage.file(section: 'theme'),
      );
      addTearDown(theme.dispose);

      // Act
      final deleting = OdbTreeFile.delete(path);

      // Assert
      await expectLater(deleting, throwsA(isA<OdbDeleteRefused>()));
      expect(File(path).existsSync(), isTrue);
    });

    test('removes the file once every tree on it is disposed', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final first = await openFile(path);
      final second = await openFile(path);
      await save(library: first, name: 'one');
      await first.dispose();
      await expectLater(OdbTreeFile.delete(path), throwsA(isA<OdbDeleteRefused>()));
      await second.dispose();

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(File(path).existsSync(), isFalse);
    });

    test('removes the state under the state root of a file outside of git', () async {
      // Arrange
      final outside = Directory.systemTemp.createTempSync('opaldb_delete');
      addTearDown(() => removeFolder(outside));
      final root = p.join(outside.path, 'cache');
      OdbTreeFile.stateRoot = root;
      final path = p.join(outside.path, 'project', 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(File(path).existsSync(), isFalse);
      expect(Directory(root).listSync(), isEmpty);
      expect(Directory(p.join(outside.path, 'project')).listSync(), isEmpty);
    });

    test('removes the line and the state of a file already removed by hand', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();
      File(path).deleteSync();

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      expect(attributesIn(clone.path).existsSync(), isFalse);
      expect(Directory(TreeFilePlace.of(path).folder).existsSync(), isFalse);
    });

    test('waits for the write of another program that holds the lock', tags: 'engine', () async {
      // Arrange
      final path = p.join(clone.path, 'shop.library');
      final library = await openFile(path);
      await save(library: library, name: 'one');
      await library.dispose();
      final script = (await Isolate.resolvePackageUri(
        Uri.parse('package:fiber_opaldb_dart/fiber_opaldb_dart.dart'),
      ))!.resolve('../test/src/support/hold_lock.dart');
      final other = await Process.start(Platform.resolvedExecutable, [
        'run',
        script.toFilePath(),
        TreeFilePlace.of(path).lockPath,
        '1500',
      ]);
      final held = Completer<void>();
      final listening = other.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
        if (line == 'held' && !held.isCompleted) held.complete();
      });
      await held.future.timeout(const Duration(minutes: 2));
      final asked = DateTime.now();

      // Act
      await OdbTreeFile.delete(path);

      // Assert
      final waited = DateTime.now().difference(asked);
      expect(await other.exitCode, 0);
      await listening.cancel();
      expect(waited, greaterThan(const Duration(milliseconds: 500)));
      expect(File(path).existsSync(), isFalse);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
