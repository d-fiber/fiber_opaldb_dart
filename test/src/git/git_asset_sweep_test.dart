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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

final _random = Random(7);

/// A file of [name] whose bytes no other test file holds, and that does
/// not compress, so that it stays in `.assets` in its plain form.
OdbAsset fileOf(String name) => OdbAsset.bytes(
  bytes: Uint8List.fromList([for (var index = 0; index < 4096; index++) _random.nextInt(256)]),
  name: '$name.bin',
);

/// Whether the tree in [folder] holds the file [asset] in `.assets`.
bool holds({required String folder, required OdbAsset asset}) =>
    File(p.join(folder, '.assets', asset.sha256)).existsSync();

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

  Future<Museum> open({required GitClone clone, required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final museum = await Museum.initialize(path: clone.tree, writer: writer);
    addTearDown(museum.dispose);
    return museum;
  }

  Future<void> cover({required Museum museum, required OdbAsset asset}) async {
    await museum.gallery.save(Gallery()..cover.set(asset));
    await museum.flush();
  }

  test('removes a file once no branch names it, and leaves the removal to commit', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    final first = fileOf('first');
    final second = fileOf('second');
    await cover(museum: museum, asset: first);
    a
      ..record('first')
      ..git(arguments: ['branch', 'kept']);
    await cover(museum: museum, asset: second);
    a.record('second');

    // Act
    final named = await OdbAssets.sweep(a.tree);
    a.git(arguments: ['branch', '-D', 'kept']);
    final dry = await OdbAssets.sweep(a.tree, isDryRun: true);
    final isHeldAfterDry = holds(folder: a.tree, asset: first);
    final swept = await OdbAssets.sweep(a.tree);

    // Assert
    expect(named.removed, isEmpty);
    expect(dry.removed, [first.sha256]);
    expect(isHeldAfterDry, isTrue);
    expect(swept.removed, [first.sha256]);
    expect(holds(folder: a.tree, asset: first), isFalse);
    expect(holds(folder: a.tree, asset: second), isTrue);
    expect(a.git(arguments: ['status', '--porcelain']), ' D library/.assets/${first.sha256}\n');
  });

  test('keeps a file a remote ref, a tag, a stash or another worktree still names', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    final pushed = fileOf('pushed');
    final tagged = fileOf('tagged');
    final stashed = fileOf('stashed');
    final detached = fileOf('detached');
    final current = fileOf('current');
    await cover(museum: museum, asset: pushed);
    a.sync(message: 'pushed');
    await cover(museum: museum, asset: tagged);
    a
      ..record('tagged')
      ..git(arguments: ['tag', 'v1']);
    await cover(museum: museum, asset: detached);
    a
      ..record('detached')
      ..git(arguments: ['worktree', 'add', '--quiet', '--detach', p.join(sandbox.root.path, 'side'), 'HEAD']);
    await cover(museum: museum, asset: stashed);
    a
      ..git(arguments: ['add', 'library/.assets'])
      ..git(arguments: ['commit', '--quiet', '-m', 'the file alone'])
      ..git(arguments: ['stash', '--quiet']);
    await cover(museum: museum, asset: current);
    a.record('current');

    // Act
    final kept = await OdbAssets.sweep(a.tree);
    a
      ..git(arguments: ['push', '--quiet', 'origin', 'HEAD:main'])
      ..git(arguments: ['tag', '-d', 'v1'])
      ..git(arguments: ['stash', 'drop', '--quiet'])
      ..git(arguments: ['worktree', 'remove', '--force', p.join(sandbox.root.path, 'side')]);
    final swept = await OdbAssets.sweep(a.tree);

    // Assert
    expect(kept.removed, isEmpty);
    expect(swept.removed, unorderedEquals([pushed.sha256, tagged.sha256, stashed.sha256, detached.sha256]));
    expect(holds(folder: a.tree, asset: current), isTrue);
  });

  test('keeps a file the last commit does not hold yet, as a save under way writes it', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    final first = fileOf('first');
    await cover(museum: museum, asset: fileOf('committed'));
    a.record('committed');
    first.writeTo(p.join(a.tree, '.assets'));

    // Act
    final sweep = await OdbAssets.sweep(a.tree);

    // Assert
    expect(sweep.removed, isEmpty);
    expect(sweep.kept, [first.sha256]);
    expect(holds(folder: a.tree, asset: first), isTrue);
  });

  test('refuses to sweep while git has a revert under way', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final museum = await open(clone: a, writer: ana);
    await cover(museum: museum, asset: fileOf('first'));
    a.record('first');
    await cover(museum: museum, asset: fileOf('second'));
    a
      ..record('second')
      ..git(arguments: ['revert', '--no-commit', 'HEAD']);

    // Act
    final sweeping = OdbAssets.sweep(a.tree);

    // Assert
    await expectLater(
      sweeping,
      throwsA(isA<OdbSweepRefused>().having((refused) => refused.reason, 'reason', contains('REVERT_HEAD'))),
    );
  });

  test('a file swept while a clone had not pushed comes back from git, by a read or by restore', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = fileOf('first');
    final ours = await open(clone: a, writer: ana);
    await cover(museum: ours, asset: first);
    a.sync(message: 'first');
    b.pull();
    final theirs = await open(clone: b, writer: ray);
    await cover(museum: ours, asset: fileOf('second'));
    a.sync(message: 'second');
    await OdbAssets.sweep(a.tree);
    a.sync(message: 'sweep');
    await cover(museum: theirs, asset: first);
    await theirs.dispose();
    b
      ..record('first again')
      ..pull()
      ..git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
    final c = sandbox.clone(name: 'c');
    final isMissing = !holds(folder: c.tree, asset: first);
    final late = await open(clone: c, writer: ana);

    // Act
    final bytes = await late.gallery.getSync().cover.value!.read().timeout(const Duration(seconds: 30));
    File(p.join(c.tree, '.assets', first.sha256)).deleteSync();
    final restored = await OdbAssets.restore(c.tree);

    // Assert
    expect(isMissing, isTrue);
    expect(bytes, first.readBytes());
    expect(restored, [first.sha256]);
    expect(holds(folder: c.tree, asset: first), isTrue);
  });

  test('outside of git, removes a file no document names once it is old enough', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('opaldb_sweep');
    addTearDown(() => folder.deleteSync(recursive: true));
    final tree = p.join(folder.path, 'library');
    Directory(tree).createSync();
    final museum = await Museum.initialize(path: tree, writer: ana);
    addTearDown(museum.dispose);
    final old = fileOf('old');
    final recent = fileOf('recent');
    await museum.gallery.save(Gallery()..cover.set(old));
    await museum.gallery.save(Gallery()..cover.set(fileOf('named')));
    await museum.flush();
    recent.writeTo(p.join(tree, '.assets'));
    File(p.join(tree, '.assets', old.sha256)).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 1)));

    // Act
    final sweep = await OdbAssets.sweep(tree);

    // Assert
    expect(sweep.removed, [old.sha256]);
    expect(sweep.kept, [recent.sha256]);
  });
}
