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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file_place.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

final _random = Random(11);

OdbAsset assetOf({required String name, int size = 100 * 1024}) => OdbAsset.bytes(
  bytes: Uint8List.fromList([for (var index = 0; index < size; index++) _random.nextInt(256)]),
  name: '$name.bin',
);

List<String> assetLines({required String path, required OdbAsset asset}) =>
    File(path).readAsLinesSync().where((line) => line.startsWith('a1 ${asset.sha256} ')).toList();

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() => sandbox = GitSandbox());
  tearDown(() => sandbox.delete());

  String fileOf(GitClone clone) => p.join(clone.path, 'museum.forge');

  Future<Museum> open({required GitClone clone, required OdbWriter writer}) async {
    final path = fileOf(clone);
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final museum = await Museum.initialize(path: path, writer: writer, storage: const OdbStorage.file());
    addTearDown(museum.dispose);
    return museum;
  }

  Future<void> cover({required Museum museum, required OdbAsset asset}) async {
    await museum.gallery.save(Gallery()..cover.set(asset));
    await museum.flush();
  }

  Future<Uint8List> coverOf(Museum museum) => museum.gallery.getSync().cover.value!.read();

  test('keeps an asset in the file as lines another clone reads after a pull', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    final asset = assetOf(name: 'cover');

    // Act
    await cover(museum: museum, asset: asset);
    a.sync(message: 'cover');
    final b = sandbox.clone(name: 'b');
    final other = await open(clone: b, writer: ray);

    // Assert
    expect(assetLines(path: fileOf(a), asset: asset), hasLength(3));
    expect(a.git(arguments: ['ls-files']).trim().split('\n')..sort(), ['.gitattributes', 'museum.forge']);
    expect(await coverOf(other), await asset.read());
    expect(
      File(p.join(TreeFilePlace.of(fileOf(b)).assetsFolder, asset.sha256)).existsSync(),
      isTrue,
    );
  });

  test('merges the same asset saved on two clones, and keeps it through a compaction', () async {
    // Arrange
    final compactAt = NodeStore.compactAt;
    addTearDown(() => NodeStore.compactAt = compactAt);
    NodeStore.compactAt = 4 * 1024;
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    final second = await open(clone: b, writer: ray);
    final asset = assetOf(name: 'shared');

    // Act
    await cover(museum: first, asset: asset);
    await cover(museum: second, asset: asset);
    a.sync(message: 'a');
    b.sync(message: 'b');
    a.pull();
    for (var index = 0; index < 100; index++) {
      await first.gallery.update((gallery) => gallery.title.set('title $index'));
    }
    await first.flush();

    // Assert
    expect(assetLines(path: fileOf(a), asset: asset), hasLength(3));
    expect(await coverOf(first), await asset.read());
    expect(await coverOf(second), await asset.read());
  });

  test('refuses an asset larger than a tree file keeps, and writes nothing', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    final large = OdbAsset.bytes(bytes: Uint8List(TreeFile.assetLimit + 1), name: 'large.bin');
    final before = File(fileOf(a)).readAsStringSync();

    // Act
    final saving = museum.gallery.save(Gallery()..cover.set(large));

    // Assert
    await expectLater(saving, throwsArgumentError);
    expect(File(fileOf(a)).readAsStringSync(), before);
  });

  test(
    'sweeps the lines of an asset nothing names, and a read brings them back from git once a clone names it again',
    () async {
      // Arrange
      final a = sandbox.clone(name: 'a');
      final museum = await open(clone: a, writer: ana);
      final first = assetOf(name: 'first');
      final second = assetOf(name: 'second');
      await cover(museum: museum, asset: first);
      a.sync(message: 'first');
      final b = sandbox.clone(name: 'b');
      final other = await open(clone: b, writer: ray);
      await cover(museum: museum, asset: second);
      a.record('second');

      // Act
      final dry = await OdbAssets.sweep(fileOf(a), isDryRun: true);
      final kept = await OdbAssets.sweep(fileOf(a));
      a.git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
      b.pull();
      final swept = await OdbAssets.sweep(fileOf(a));
      a.sync(message: 'sweep');
      await other.gallery.update((gallery) => gallery.cover.set(first));
      await other.flush();
      b.sync(message: 'again');
      final c = sandbox.clone(name: 'c');
      final third = await open(clone: c, writer: ana);
      final read = await coverOf(third).timeout(const Duration(seconds: 30));
      a.pull();
      final back = await OdbAssets.restore(fileOf(a));

      // Assert
      expect(dry.removed, isEmpty);
      expect(kept.removed, isEmpty);
      expect(swept.removed, [first.sha256]);
      expect(read, await first.read());
      expect(assetLines(path: fileOf(c), asset: first), hasLength(3));
      expect(back, [first.sha256]);
      expect(assetLines(path: fileOf(a), asset: first), hasLength(3));
    },
  );
}
