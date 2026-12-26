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

import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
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
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_place'));

  tearDown(() async {
    OdbTreeFile.stateRoot = null;
    await removeFolder(folder);
  });

  test('keeps the state of a file outside of git under the state root, and nothing beside the file', () async {
    // Arrange
    final root = p.join(folder.path, 'cache');
    final path = p.join(folder.path, 'project', 'shop.library');
    File(path).createSync(recursive: true);
    OdbTreeFile.stateRoot = root;
    final library = Library();
    addTearDown(library.dispose);

    // Act
    await library.initialize(path: path, storage: const OdbStorage.file());
    await library.bookstore.save(Bookstore()..name.set('Uptown'));
    await library.flush();

    // Assert
    expect(TreeFilePlace.of(path).folder, startsWith(root));
    expect(Directory(root).listSync(), hasLength(1));
    expect(Directory(p.dirname(path)).listSync().map((entity) => p.basename(entity.path)), ['shop.library']);
  });

  test('keeps the state of a file in a git work tree in its git folder, whatever the state root says', () {
    // Arrange
    final sandbox = GitSandbox();
    addTearDown(sandbox.delete);
    final clone = sandbox.clone('a');
    OdbTreeFile.stateRoot = p.join(folder.path, 'cache');

    // Act
    final place = TreeFilePlace.of(p.join(clone.path, 'design.forge'));

    // Assert
    expect(place.folder, startsWith(p.join(TreeFilePlace.canonicalOf(clone.path), '.git', 'opaldb')));
    expect(place.gitFolder, isNotNull);
  });

  test('finds the cache folder of the Android app whose private folder holds the file', () {
    // Arrange
    const files = [
      '/data/user/0/com.shop/app_flutter/design.forge',
      '/data/data/com.shop/files/design.forge',
      '/data/user_de/10/com.shop/design.forge',
      '/storage/emulated/0/Android/data/com.shop/files/design.forge',
      '/home/me/design.forge',
    ];

    // Act
    final folders = [for (final file in files) TreeFilePlace.androidFolderOf(file)];

    // Assert
    expect(folders, [
      '/data/user/0/com.shop/cache/opaldb',
      '/data/data/com.shop/cache/opaldb',
      '/data/user_de/10/com.shop/cache/opaldb',
      '/storage/emulated/0/Android/data/com.shop/cache/opaldb',
      null,
    ]);
  });
}
